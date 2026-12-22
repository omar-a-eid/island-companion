import Foundation

/// macOS has no public temperature reading, only a coarse thermal state. These IOKit calls are the ones
/// monitoring tools use; they are looked up at run time so a macOS without them simply shows no degrees.
struct Thermometer {
    private typealias Create = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
    private typealias SetMatching = @convention(c) (CFTypeRef, CFDictionary) -> Int32
    private typealias CopyServices = @convention(c) (CFTypeRef) -> Unmanaged<CFArray>?
    private typealias CopyProperty = @convention(c) (CFTypeRef, CFString) -> Unmanaged<CFTypeRef>?
    private typealias CopyEvent = @convention(c) (CFTypeRef, Int64, Int32, Int64) -> Unmanaged<CFTypeRef>?
    private typealias GetValue = @convention(c) (CFTypeRef, Int32) -> Double

    private static let temperatureEvent: Int64 = 15
    private let services: [CFTypeRef]
    private let client: CFTypeRef?
    private let copyEvent: CopyEvent?
    private let value: GetValue?

    init() {
        let library = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY)
        func function<F>(_ name: String, _: F.Type) -> F? { dlsym(library, name).map { unsafeBitCast($0, to: F.self) } }
        copyEvent = function("IOHIDServiceClientCopyEvent", CopyEvent.self)
        value = function("IOHIDEventGetFloatValue", GetValue.self)
        guard let create = function("IOHIDEventSystemClientCreate", Create.self),
              let setMatching = function("IOHIDEventSystemClientSetMatching", SetMatching.self),
              let copyServices = function("IOHIDEventSystemClientCopyServices", CopyServices.self),
              let property = function("IOHIDServiceClientCopyProperty", CopyProperty.self),
              let client = create(nil)?.takeRetainedValue() else {
            (client, services) = (nil, [])
            return
        }
        _ = setMatching(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        let all = copyServices(client)?.takeRetainedValue() as? [CFTypeRef] ?? []
        self.client = client
        services = all.filter { service in
            (property(service, "Product" as CFString)?.takeRetainedValue() as? String)?.contains("tdie") == true
        }
    }

    /// The average across the chip's own sensors.
    func celsius() -> Double? {
        guard let copyEvent, let value else { return nil }
        return Self.average(services.compactMap { service in
            copyEvent(service, Self.temperatureEvent, 0, 0).map { value($0.takeRetainedValue(), Int32(Self.temperatureEvent << 16)) }
        })
    }

    /// Sleeping sensors report zero or nonsense.
    static func average(_ values: [Double]) -> Double? {
        let valid = values.filter { $0 > 5 && $0 < 130 }
        return valid.isEmpty ? nil : valid.reduce(0, +) / Double(valid.count)
    }
}
