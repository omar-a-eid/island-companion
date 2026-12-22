extension Task where Success == Never, Failure == Never {
    /// Use instead of `Task.sleep(for:)`: in release builds with Swift 6.3.2 its specialized copy aborts in `swift_task_dealloc`.
    /// https://github.com/swiftlang/swift/issues/86204
    /// The clock's own method is not generic, so it is never specialized into the app.
    static func pause(for duration: Duration, tolerance: Duration? = nil) async throws {
        try await ContinuousClock().sleep(until: .now + duration, tolerance: tolerance)
    }
}
