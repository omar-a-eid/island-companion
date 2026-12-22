import Foundation
import IOKit.ps
import notify

/// Listens for macOS's own signals about heat, memory and power. Nothing is polled.
@MainActor
final class DeviceWatcher {
    /// `kIOPSNotifyPercentChange` and `kIOPSNotifyPowerSource`, which Swift cannot import.
    private static let powerSignals = ["com.apple.system.powersources.percent", "com.apple.system.powersources.source"]

    private let show: (Notice) -> Void
    private var policy = NoticePolicy()
    private var memorySource: DispatchSourceMemoryPressure?
    private var powerTokens: [Int32] = []
    private var battery: DeviceReading.Battery?

    init(show: @escaping (Notice) -> Void) { self.show = show }

    func start() {
        NotificationCenter.default.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkHeat() }
        }
        checkHeat()

        let source = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.checkMemory() }
        }
        source.activate()
        memorySource = source

        battery = DeviceSampler.battery()
        for name in Self.powerSignals {
            var token: Int32 = 0
            notify_register_dispatch(name, &token, .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.checkBattery() }
            }
            powerTokens.append(token)
        }
    }

    private func checkHeat() {
        guard ProcessInfo.processInfo.thermalState != .nominal else { return }
        Task {
            let reading = await Self.reading()
            guard let kind = NoticePolicy.warning(heat: reading.heat, busiest: reading.busiest),
                  policy.allows(kind, reading.heat, at: .now) else { return }
            let detail = reading.busiest.map(Self.processorUse)
            if kind == .processor {
                show(Notice(kind: kind, level: .raised, title: String(localized: "Processor is busy"), value: reading.cpu.map(DeviceFormat.percent) ?? "", detail: detail))
            } else {
                show(Notice(
                    kind: kind, level: reading.heat,
                    title: reading.heat == .critical ? String(localized: "Your Mac is hot") : String(localized: "Your Mac is warm"),
                    value: reading.celsius.map(DeviceFormat.temperature) ?? "", detail: detail))
            }
        }
    }

    private func checkMemory() {
        guard let event = memorySource?.data else { return }
        let level: Level = event.contains(.critical) ? .critical : .raised
        guard policy.allows(.memory, level, at: .now) else { return }
        Task {
            let reading = await Self.reading()
            show(Notice(
                kind: .memory, level: level, title: String(localized: "Memory is running low"), value: DeviceFormat.percent(reading.memory),
                detail: reading.largest.map { String(localized: "\($0.name): \(Int64($0.memory).formatted(.byteCount(style: .memory)))") }))
        }
    }

    private func checkBattery() {
        let old = battery
        battery = DeviceSampler.battery()
        guard let old, let new = battery else { return }
        let charge = DeviceFormat.percent(new.charge)
        if new.isPluggedIn, !old.isPluggedIn {
            show(Notice(kind: .charging, level: .normal, title: String(localized: "Plugged in"), value: charge))
        } else if !new.isPluggedIn, NoticePolicy.crossedBatteryStep(from: old.charge, to: new.charge) {
            show(Notice(kind: .battery, level: new.charge <= 0.1 ? .critical : .raised, title: String(localized: "Battery is low"), value: charge))
        }
    }

    private static func processorUse(_ use: ProcessUse) -> String {
        String(localized: "\(use.name): \(DeviceFormat.percent(use.cores)) of a core")
    }

    /// Two readings a second apart, because processor use is a difference.
    private static func reading() async -> DeviceReading {
        let sampler = DeviceSampler()
        _ = await sampler.read()
        try? await Task.pause(for: .seconds(1))
        return await sampler.read()
    }
}
