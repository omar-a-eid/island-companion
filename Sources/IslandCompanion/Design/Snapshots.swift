#if DEBUG
import SwiftUI

/// Writes the island's main states as images: `IslandCompanion -snapshots <folder>`.
@MainActor
enum Snapshots {
    static func write(to folder: URL) {
        let suite = "snapshots-\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else { return NSApp.terminate(nil) }
        let stores = Stores(defaults: defaults, folder: URL.temporaryDirectory.appending(path: suite))
        stores.live.preferences.hidden = [.claude]
        stores.shelf.add([URL(filePath: "/System/Applications/Notes.app"), URL(filePath: "/System/Applications/Calendar.app"), URL(filePath: "/System/Library/CoreServices/DefaultDesktop.heic")])
        for (id, folder, name) in [("1", "website", "UserPromptSubmit"), ("2", "island-companion", "Stop"), ("3", "api", "UserPromptSubmit")] {
            stores.sessions.receive(SessionEvent(session: id, folder: folder, name: name))
        }
        _ = stores.cards.add([Flashcard(front: "What is the capital of Oman?", back: "Muscat", deck: "Geography"), Flashcard(front: "ما أركان الإسلام؟", back: "خمسة", deck: "عام")])
        let island = IslandController(stores: stores)
        let model = island.model
        island.start(watching: false)
        let backdrop = backdrop(below: island.panel)
        model.cover(with: .welcome)
        save("welcome", island.panel, backdrop, folder)
        model.open(.overview)
        save("overview-empty", island.panel, backdrop, folder)
        stores.agenda.loadSample(
            tasks: [
                TaskItem(id: "1", title: "Send the invoice", due: .now - 3600),
                TaskItem(id: "2", title: "Call Ali about the drawings", due: .now + 7200, isImportant: true),
                TaskItem(id: "3", title: "مراجعة العقد مع المهندس", due: .now + 90000),
                TaskItem(id: "4", title: "Buy printer paper, ink and a much longer list of office things"),
                TaskItem(id: "5", title: "Book the car service", isDone: true)
            ],
            events: [
                EventItem(id: "1", title: "Design review", start: .now + 1500, end: .now + 5000, joinURL: URL(string: "https://meet.google.com/x")),
                EventItem(id: "2", title: "Site visit", start: .now + 90000, end: .now + 95000)
            ])
        stores.notes.loadSample([
            NoteItem(id: "1", title: "Ideas for the island", modified: .now, isLocked: false),
            NoteItem(id: "2", title: "قائمة المشتريات", modified: .now - 90000, isLocked: true)
        ])
        stores.device.loadSample()
        if let city = PrayerCity.with(id: "Dubai") {
            stores.prayer.choose(city)
            stores.weather.loadSample(Weather(temperature: 24, feelsLike: 25, high: 27, low: 18, rainChance: 10, code: 1, isDay: true), at: city.place)
        }
        stores.player.receive(.state(NowPlaying(title: "Morning on the Corniche", artist: "Sample Artist", track: "1", isPlaying: true, duration: 235, elapsed: 77, measuredAt: Date.now.timeIntervalSince1970)))
        stores.player.receive(.cover(track: "1", image: sampleCover()))
        model.open(.tasks)
        model.open(.overview)
        for _ in 0..<45 { stores.tasbeeh.count() }
        for tab in IslandTab.allCases {
            model.open(tab)
            save("\(tab)", island.panel, backdrop, folder)
        }
        for _ in 0..<55 { stores.tasbeeh.count() }
        save("tasbeeh-closing", island.panel, backdrop, folder)
        for (name, size) in [("small", IslandGeometry.minimumSize), ("large", CGSize(width: 680, height: 340)), ("wide", CGSize(width: 1000, height: 200))] {
            model.isResizing = true
            model.size = size
            island.panel.setFrame(model.geometry.frame(for: size, in: island.panel.screen?.frame ?? .zero), display: true)
            for tab in IslandTab.allCases where name == "small" || tab == .overview {
                model.open(tab)
                save("\(name)-\(tab)", island.panel, backdrop, folder)
            }
        }
        let standard = stores.appearance.overviewCards
        model.open(.overview)
        stores.appearance.overviewCards = [.weather, .prayer, .tasks, .cards, .device]
        save("overview-arranged", island.panel, backdrop, folder)
        stores.appearance.overviewCards = standard
        model.captured = "Call Ali tomorrow 3pm"
        island.quickAdd()
        save("quick-add", island.panel, backdrop, folder)
        model.open(.notes)
        model.cover(with: .search)
        save("search-empty", island.panel, backdrop, folder)
        model.query = "invoice"
        save("search", island.panel, backdrop, folder)
        model.open(.tasks)
        model.drag(to: 260)
        save("mid-swipe", island.panel, backdrop, folder)
        model.endDrag(velocity: 0)
        model.open(.nowPlaying)
        RunLoop.main.run(until: .now + 0.8)
        model.drag(to: model.isRightToLeft ? 300 : -300)
        save("mid-crossing", island.panel, backdrop, folder)
        model.endDrag(velocity: 0)
        RunLoop.main.run(until: .now + 0.8)
        model.open(.tasks)
        for frame in 1...4 { save("crossing-\(frame)", island.panel, backdrop, folder, after: 0.04) }
        stores.appearance.accent = .custom(hue: 0.93)
        model.open(.overview)
        save("overview-custom", island.panel, backdrop, folder)
        model.open(.appearance)
        save("appearance-custom", island.panel, backdrop, folder)
        model.open(.overview)
        stores.appearance.surface = .black
        save("overview-black", island.panel, backdrop, folder)
        stores.appearance.surface = .glass
        for pin in [Pin(NoteItem(id: "1", title: "Ideas for the island", modified: .now, isLocked: false)), Pin(stores.agenda.tasks[1]), Pin(text: "Gate code 4821")] { stores.pins.toggle(pin) }
        for (name, size) in [("small", IslandGeometry.minimumSize), ("medium", IslandGeometry.defaultSize)] {
            model.size = size
            island.panel.setFrame(model.geometry.frame(for: size, in: island.panel.screen?.frame ?? .zero), display: true)
            for tab in [IslandTab.overview, .tasks, .notes] {
                model.open(tab)
                save("pins-\(name)-\(tab)", island.panel, backdrop, folder)
            }
        }
        for topic in Topic.Included.allCases { stores.learn.setOn(true, Topic(id: topic.rawValue)) }
        for (name, size) in [("small", IslandGeometry.minimumSize), ("medium", IslandGeometry.defaultSize)] {
            model.size = size
            island.panel.setFrame(model.geometry.frame(for: size, in: island.panel.screen?.frame ?? .zero), display: true)
            for tab in [IslandTab.learn, .overview] {
                model.open(tab)
                save("learn-\(name)-\(tab)", island.panel, backdrop, folder)
            }
        }
        for _ in 0..<3 { if let tip = stores.learn.current { stores.learn.answer(tip, .right) } }
        model.open(.learn)
        save("learn-islam", island.panel, backdrop, folder)
        model.size = IslandGeometry.minimumSize
        island.panel.setFrame(model.geometry.frame(for: model.size, in: island.panel.screen?.frame ?? .zero), display: true)
        save("learn-small-islam", island.panel, backdrop, folder)
        while let tip = stores.learn.current { stores.learn.answer(tip, .right) }
        save("learn-finished", island.panel, backdrop, folder)
        for topic in Topic.Included.allCases { stores.learn.setOn(false, Topic(id: topic.rawValue)) }
        _ = stores.learn.add(topicNamed: "Photography")
        save("learn-empty", island.panel, backdrop, folder)
        stores.learn.setOn(false, Topic(id: "Photography"))
        _ = stores.learn.add(topicNamed: "Hadith")
        save("learn-own", island.panel, backdrop, folder)
        model.size = IslandGeometry.defaultSize
        model.isResizing = false
        stores.timers.begin(Countdown(.focus, minutes: 25, title: "Send the invoice", now: .now - 400))
        model.expand(to: .focus)
        save("focus-running", island.panel, backdrop, folder)
        stores.timers.begin(Countdown(.rest, minutes: 5, now: .now))
        save("focus-break", island.panel, backdrop, folder)
        stores.timers.begin(Countdown(.timer, minutes: 12, title: "Tea", now: .now))
        model.collapse()
        RunLoop.main.run(until: .now + 0.7)
        save("rest-timer", island.panel, backdrop, folder)
        stores.timers.stop()
        RunLoop.main.run(until: .now + 0.7)
        print("rest window:", island.panel.frame)
        for style in [LiveRest.icons, .buttons] {
            stores.live.preferences.rest = style
            save("rest-\(style.rawValue)", island.panel, backdrop, folder)
        }
        stores.live.preferences.rest = .notch
        stores.live.preferences.hidden = []
        model.hoverChanged(true)
        RunLoop.main.run(until: .now + 0.9)
        for activity in stores.live.all {
            save("peek-\(stores.live.selected(from: stores.live.all)?.source.rawValue ?? activity.id.rawValue)", island.panel, backdrop, folder)
            stores.live.move(by: 1)
        }
        print("peek window:", island.panel.frame)
        stores.live.preferences.hidden = Set(LiveSource.allCases)
        save("peek-empty", island.panel, backdrop, folder)
        stores.live.preferences.hidden = []
        model.hoverChanged(false)
        RunLoop.main.run(until: .now + 0.9)
        stores.appearance.accent = .preset(.sky)
        model.show(Notice(kind: .prayer, level: .normal, title: Prayer.maghrib.name, value: Date.now.clock(in: .current), detail: String(localized: "It's time to pray"), customSymbol: Prayer.maghrib.symbol))
        RunLoop.main.run(until: .now + 0.4)
        print("notice window:", island.panel.frame)
        save("notice-prayer", island.panel, backdrop, folder)
        model.expand()
        model.collapse()
        model.isScreenFull = { true }
        model.show(Notice(kind: .prayer, level: .normal, title: Prayer.maghrib.name, value: Date.now.clock(in: .current), detail: String(localized: "It's time to pray"), customSymbol: Prayer.maghrib.symbol))
        RunLoop.main.run(until: .now + 0.6)
        save("notice-full-screen", island.panel, backdrop, folder)
        model.expand()
        model.collapse()
        model.isScreenFull = { false }
        model.show(Greeter.notice(at: .now))
        RunLoop.main.run(until: .now + 0.4)
        save("notice-greeting", island.panel, backdrop, folder)
        model.expand()
        model.collapse()
        if let tip = Tip.included().first { model.show(Notice(kind: .learn, level: .normal, title: tip.title, value: "", detail: Topic(id: tip.topic).name)) }
        RunLoop.main.run(until: .now + 0.4)
        save("notice-learn", island.panel, backdrop, folder)
        model.expand()
        model.collapse()
        model.show(Notice(kind: .heat, level: .critical, title: String(localized: "Your Mac is hot"), value: DeviceFormat.temperature(94), detail: String(localized: "\("Video Editor"): \(DeviceFormat.percent(0.99)) of a core")))
        RunLoop.main.run(until: .now + 0.4)
        print("notice window:", island.panel.frame)
        save("notice-heat", island.panel, backdrop, folder)
        model.expand()
        print("opens the explaining page:", model.tab)
        backdrop.close()
        for (name, page) in [("settings-live", SettingsPage.live), ("settings-prayer", .prayer), ("settings-overview", .overview), ("settings-everyday", .everyday), ("settings-assistants", .assistants)] {
            let window = SettingsWindow.window(stores, page: page)
            window.orderFrontRegardless()
            RunLoop.main.run(until: .now + 0.6)
            if let view = window.contentView, let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: bitmap)
                try? bitmap.representation(using: .png, properties: [:])?.write(to: folder.appending(path: "\(name).png"))
            }
            window.close()
        }
        island.panel.close()
        recordMorph()
        defaults.removePersistentDomain(forName: suite)
        NSApp.terminate(nil)
    }

    /// Prints the island's drawn width and height, and its horizontal centre, through one open and close.
    private static func recordMorph() {
        let island = IslandController()
        island.start(watching: false)
        RunLoop.main.run(until: .now + 0.5)
        print("at rest: window", island.panel.frame, "notch", island.model.geometry.notchSize)
        island.model.expand()
        island.panel.makeKey()
        print("takes keyboard:", island.panel.isKeyWindow)
        island.model.collapse()
        RunLoop.main.run(until: .now + 0.7)
        print("keeps keyboard after closing:", island.panel.isKeyWindow, "visible:", island.panel.isVisible)
        for (name, change) in [("open", island.model.expand), ("close", island.model.collapse)] {
            let start = Date.now
            change()
            while start.timeIntervalSinceNow > -0.75 {
                RunLoop.main.run(until: .now + 0.03)
                measure(island.panel, name, -start.timeIntervalSinceNow)
            }
        }
        print("after closing: window", island.panel.frame)
    }

    private static func measure(_ panel: NSPanel, _ name: String, _ elapsed: TimeInterval) {
        guard let view = panel.contentView, let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let scale = Double(bitmap.pixelsWide) / view.bounds.width
        let isDrawn = { (x: Int, y: Int) in (bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.9 }
        let columns = (0..<bitmap.pixelsWide).filter { isDrawn($0, Int(20 * scale)) }
        let rows = (0..<bitmap.pixelsHigh).filter { isDrawn(bitmap.pixelsWide / 2, $0) }
        guard let left = columns.first, let right = columns.last else { return }
        let centre = panel.frame.minX + Double(left + right + 1) / 2 / scale
        print(name, Int(elapsed * 1000), "ms  width", Double(columns.count) / scale, " height", Double(rows.count) / scale, " centre", centre)
    }

    /// A busy, partly bright picture: the hardest case for text on glass.
    private static func backdrop(below panel: NSPanel) -> NSWindow {
        let screen = panel.screen?.frame ?? .zero
        let frame = CGRect(x: screen.midX - 540, y: screen.maxY - 380, width: 1080, height: 380)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.level = NSWindow.Level(panel.level.rawValue - 1)
        window.contentView = NSHostingView(rootView: ZStack {
            LinearGradient(colors: UserDefaults.standard.bool(forKey: "plain") ? [.indigo, .purple, .pink, .orange] : [.orange, .white, .teal, .indigo], startPoint: .leading, endPoint: .trailing)
            if !UserDefaults.standard.bool(forKey: "plain") {
                Text(verbatim: String(repeating: "Lorem ipsum dolor sit amet ", count: 110)).font(.system(size: 15)).foregroundStyle(.black)
            }
            HStack(spacing: 18) { ForEach(["Finder", "File", "Edit", "View", "Go", "Window", "Help"], id: \.self) { Text(verbatim: $0) } }
                .font(.system(size: 13, weight: .medium)).foregroundStyle(.black)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 40).frame(height: 33.5)
                .background(.white.opacity(0.75)).frame(maxHeight: .infinity, alignment: .top)
        })
        window.setFrame(frame, display: true)
        window.orderFrontRegardless()
        return window
    }

    private typealias Capture = @convention(c) (CGRect, CFArray, UInt32) -> Unmanaged<CGImage>?

    // The SDK hides this call, but it still composites a process's own windows without screen recording access.
    private static func save(_ name: String, _ panel: NSPanel, _ backdrop: NSWindow, _ folder: URL, after wait: TimeInterval = 0.8) {
        RunLoop.main.run(until: .now + wait)
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImageFromArray") else { return print("no capture") }
        var ids = [panel, backdrop].map { UnsafeRawPointer(bitPattern: $0.windowNumber) }
        guard let list = CFArrayCreate(nil, &ids, ids.count, nil),
              let image = unsafeBitCast(symbol, to: Capture.self)(.null, list, 0)?.takeRetainedValue() else { return print("capture failed", name) }
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: folder.appending(path: "\(name).png"))
    }

    private static func sampleCover() -> Data {
        let art = ZStack {
            LinearGradient(colors: [.orange, .pink, .purple], startPoint: .top, endPoint: .bottom)
            Circle().fill(.yellow).frame(width: 130).offset(y: 20)
            Rectangle().fill(.indigo).frame(height: 110).offset(y: 100)
        }
        .frame(width: 336, height: 300)
        let image = ImageRenderer(content: art).nsImage
        return image?.tiffRepresentation ?? Data()
    }
}
#endif
