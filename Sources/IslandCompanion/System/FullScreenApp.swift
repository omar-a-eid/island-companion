import AppKit

/// Whether the Space showing on a display belongs to an app in full screen.
/// macOS has no public way to ask: window bounds look the same for a maximised window, and the menu bar and
/// wallpaper stay listed. The window server's own Space list says it, so it is read the way MediaRemote is,
/// looked up at run time; without it the answer is no and notices stay beside the notch.
enum FullScreenApp {
    private static let fullScreenSpace = 4
    private typealias Connection = @convention(c) () -> Int32
    private typealias CopySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?

    private static let spaces: (@Sendable () -> [[String: Any]])? = {
        guard let connection = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGSMainConnectionID"),
              let copy = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGSCopyManagedDisplaySpaces")
        else { return nil }
        let main = unsafeBitCast(connection, to: Connection.self), list = unsafeBitCast(copy, to: CopySpaces.self)
        return { list(main())?.takeRetainedValue() as? [[String: Any]] ?? [] }
    }()

    static func covers(_ screen: NSScreen) -> Bool {
        guard let spaces, let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue()
        else { return false }
        return isFullScreen(display: CFUUIDCreateString(nil, uuid) as String, in: spaces())
    }

    /// With "Displays have separate Spaces" off there is one entry, named Main, for every display.
    static func isFullScreen(display: String, in spaces: [[String: Any]]) -> Bool {
        let entry = spaces.first { $0["Display Identifier"] as? String == display } ?? (spaces.count == 1 ? spaces.first : nil)
        return (entry?["Current Space"] as? [String: Any])?["type"] as? Int == fullScreenSpace
    }
}
