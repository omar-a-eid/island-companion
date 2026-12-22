import SwiftUI

@main
enum Main {
    static func main() {
        // Writing to a helper that has just quit would otherwise end the app; now the write only fails.
        signal(SIGPIPE, SIG_IGN)
        if let mode = CommandLine.arguments.dropFirst().first, ["mcp", "hook"].contains(mode) { Bridge.run(mode) }
        IslandCompanionApp.main()
    }
}

struct IslandCompanionApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra("Island Companion", systemImage: "rectangle.topthird.inset.filled") {
            Button("Open or close the island") { delegate.island.model.toggle() }
            Button("Quick add") { delegate.island.quickAdd() }
            Button("Settings…") { SettingsWindow.show(delegate.island.stores) }
            Divider()
            Button("Quit Island Companion") { NSApp.terminate(nil) }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let island = IslandController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if let folder = UserDefaults.standard.string(forKey: "icon") { return AppIcon.write(to: URL(filePath: folder)) }
        if let folder = UserDefaults.standard.string(forKey: "snapshots") { return Snapshots.write(to: URL(filePath: folder)) }
        #endif
        island.start()
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "settings") { SettingsWindow.show(island.stores) }
        #endif
    }
}
