#import "PlayerBridge.h"
#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import <dlfcn.h>

@interface NSObject (MediaRemote)
+ (id)localNowPlayingPlayerPath;
+ (BOOL)localIsPlaying;
- (instancetype)initWithPlayerPath:(id)path;
- (void)requestNowPlayingItemArtworkWithCompletion:(void (^)(id artwork, NSError *error))completion;
- (NSData *)imageData;
- (id)client;
- (NSString *)bundleIdentifier;
- (NSString *)parentApplicationBundleIdentifier;
@end

static const int kCoverPixels = 480;
static const int kCoverTries = 4;
static const int64_t kCoverWait = 2 * NSEC_PER_SEC;
static const int64_t kSettleTime = 120 * NSEC_PER_MSEC;

static void (*getInfo)(dispatch_queue_t, void (^)(CFDictionaryRef));
static Class requestClass;
static NSDictionary *lastState;
static NSData *lastCover;
static BOOL isScheduled;
static NSUInteger coverRequest;

static void emit(NSDictionary *message) {
    NSData *json = [NSJSONSerialization dataWithJSONObject:message options:0 error:nil];
    if (!json) return;
    fwrite(json.bytes, 1, json.length, stdout);
    fputc('\n', stdout);
    fflush(stdout);
}

static id infoValue(NSDictionary *info, NSString *key) {
    return info[[@"kMRMediaRemoteNowPlayingInfo" stringByAppendingString:key]];
}

/// Live streams can report an endless duration, and JSON has no way to write one.
static NSNumber *finiteNumber(id value) {
    return [value isKindOfClass:NSNumber.class] && isfinite([value doubleValue]) ? value : nil;
}

static NSData *thumbnail(NSData *image) {
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)image, NULL);
    if (!source) return nil;
    NSDictionary *options = @{
        (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (id)kCGImageSourceCreateThumbnailWithTransform: @YES,
        (id)kCGImageSourceThumbnailMaxPixelSize: @(kCoverPixels)
    };
    CGImageRef small = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
    CFRelease(source);
    if (!small) return nil;
    NSMutableData *data = [NSMutableData data];
    CGImageDestinationRef destination = CGImageDestinationCreateWithData((__bridge CFMutableDataRef)data, CFSTR("public.jpeg"), 1, NULL);
    if (destination) {
        CGImageDestinationAddImage(destination, small, (__bridge CFDictionaryRef)@{ (id)kCGImageDestinationLossyCompressionQuality: @0.85 });
        if (!CGImageDestinationFinalize(destination)) data = nil;
        CFRelease(destination);
    }
    CGImageRelease(small);
    return data;
}

/// Players often name a track before its cover has loaded, and say nothing when it has.
static void sendCover(NSString *track, int tries) {
    NSUInteger number = ++coverRequest;
    id path = [requestClass localNowPlayingPlayerPath];
    if (!path) return;
    id request = [[requestClass alloc] initWithPlayerPath:path];
    [request requestNowPlayingItemArtworkWithCompletion:^(id artwork, NSError *error) {
        NSData *image = [artwork respondsToSelector:@selector(imageData)] ? [artwork imageData] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            // The answer may arrive after the track has changed again.
            if (![track isEqual:lastState[@"track"]] || [image isEqualToData:lastCover]) return;
            if (!image) {
                if (tries > 1 && !lastCover) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, kCoverWait), dispatch_get_main_queue(), ^{
                    // A newer request does its own waiting.
                    if (number == coverRequest) sendCover(track, tries - 1);
                });
                return;
            }
            NSData *cover = thumbnail(image);
            if (!cover) return;
            lastCover = image;
            emit(@{ @"cover": @{ @"track": track, @"image": [cover base64EncodedStringWithOptions:0] } });
        });
    }];
}

static void refresh(void) {
    getInfo(dispatch_get_main_queue(), ^(CFDictionaryRef dictionary) {
        NSDictionary *info = (__bridge NSDictionary *)dictionary;
        NSString *title = infoValue(info, @"Title");
        NSMutableDictionary *state = [NSMutableDictionary dictionary];
        if (title.length) {
            NSString *artist = infoValue(info, @"Artist");
            id client = [[requestClass localNowPlayingPlayerPath] client];
            state[@"title"] = title;
            state[@"artist"] = artist.length ? artist : nil;
            state[@"track"] = [NSString stringWithFormat:@"%@|%@|%@", title, artist ?: @"", infoValue(info, @"Album") ?: @""];
            state[@"duration"] = finiteNumber(infoValue(info, @"Duration"));
            state[@"elapsed"] = finiteNumber(infoValue(info, @"ElapsedTime"));
            state[@"measuredAt"] = [infoValue(info, @"Timestamp") isKindOfClass:NSDate.class] ? @([infoValue(info, @"Timestamp") timeIntervalSince1970]) : nil;
            state[@"isPlaying"] = @([requestClass localIsPlaying]);
            state[@"bundleID"] = [client parentApplicationBundleIdentifier] ?: [client bundleIdentifier];
        }
        if (![state[@"track"] isEqual:lastState[@"track"]]) lastCover = nil;
        if (![state isEqual:lastState]) {
            lastState = state;
            emit(@{ @"state": title.length ? state : NSNull.null });
        }
        if (title.length) sendCover(state[@"track"], kCoverTries);
    });
}

// One change arrives as a burst of notifications.
static void scheduleRefresh(void) {
    if (isScheduled) return;
    isScheduled = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, kSettleTime), dispatch_get_main_queue(), ^{
        isScheduled = NO;
        refresh();
    });
}

static void listenForCommands(bool (*send)(unsigned int, CFDictionaryRef), void (*seek)(double)) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        char line[48];
        while (fgets(line, sizeof line, stdin)) {
            char kind = line[0];
            double value = strtod(line + 1, NULL);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (kind == 'c' && send) send((unsigned int)value, NULL);
                if (kind == 's' && seek) seek(value);
                scheduleRefresh();
            });
        }
        exit(EXIT_SUCCESS);
    });
}

void player_bridge_run(void) {
    void *library = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW);
    void (*registerForChanges)(dispatch_queue_t) = library ? dlsym(library, "MRMediaRemoteRegisterForNowPlayingNotifications") : NULL;
    getInfo = library ? dlsym(library, "MRMediaRemoteGetNowPlayingInfo") : NULL;
    requestClass = NSClassFromString(@"MRNowPlayingRequest");
    if (!registerForChanges || !getInfo || !requestClass) exit(EXIT_FAILURE);

    [NSNotificationCenter.defaultCenter addObserverForName:nil object:nil queue:nil usingBlock:^(NSNotification *notification) {
        if ([notification.name hasPrefix:@"kMR"]) dispatch_async(dispatch_get_main_queue(), ^{ scheduleRefresh(); });
    }];
    registerForChanges(dispatch_get_main_queue());
    listenForCommands(dlsym(library, "MRMediaRemoteSendCommand"), dlsym(library, "MRMediaRemoteSetElapsedTime"));
    refresh();
    CFRunLoopRun();
    exit(EXIT_SUCCESS);
}
