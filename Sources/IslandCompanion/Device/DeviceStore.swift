import Observation
import SwiftUI

@MainActor @Observable
final class DeviceStore {
    nonisolated static let historyLength = 40
    private static let interval = Duration.seconds(2)
    private static let firstInterval = Duration.milliseconds(400)

    private(set) var reading: DeviceReading?
    private(set) var cpuHistory: [Double] = []
    private(set) var memoryHistory: [Double] = []
    @ObservationIgnored private let sampler = DeviceSampler()

    /// Runs only while a view showing the numbers is on screen. Processor use needs two readings, so the second comes early.
    func watch() async {
        while !Task.isCancelled {
            let reading = await sampler.read()
            guard !Task.isCancelled else { return }
            record(reading)
            try? await Task.sleep(for: reading.cpu == nil ? Self.firstInterval : Self.interval)
        }
    }

    private func record(_ reading: DeviceReading) {
        self.reading = reading
        if let cpu = reading.cpu { cpuHistory = (cpuHistory + [cpu]).suffix(Self.historyLength) }
        memoryHistory = (memoryHistory + [reading.memory]).suffix(Self.historyLength)
    }
}

#if DEBUG
extension DeviceStore {
    func loadSample() {
        cpuHistory = (0..<Self.historyLength).map { 0.3 + 0.2 * sin(Double($0) / 3) }
        memoryHistory = (0..<Self.historyLength).map { 0.6 + 0.04 * cos(Double($0) / 5) }
    }
}
#endif
