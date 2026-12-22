import Foundation
import Testing
@testable import IslandCompanion

@Suite struct DeviceTests {
    @Test func processorUseSurvivesTheCounterWrappingAround() {
        let before = CPUTicks(busy: .max - 9, idle: 100)
        #expect(CPUTicks(busy: 15, idle: 175).usage(since: before) == 0.25)
        #expect(before.usage(since: before) == nil)
    }

    @Test func networkSpeedIgnoresTotalsThatWentBackwards() throws {
        let start = Date(timeIntervalSince1970: 0)
        let first = NetworkBytes(received: 1000, sent: 500, at: start)
        let rates = try #require(NetworkBytes(received: 5000, sent: 700, at: start + 2).rates(since: first))
        #expect(rates.download == 2000 && rates.upload == 100)
        #expect(NetworkBytes(received: 10, sent: 700, at: start + 2).rates(since: first) == nil)
    }

    @Test func sleepingSensorsDoNotLowerTheTemperature() {
        #expect(Thermometer.average([0, 40, 50, -20, 900]) == 45)
        #expect(Thermometer.average([0]) == nil)
    }

    @Test func readsThisMac() async throws {
        let sampler = DeviceSampler()
        _ = await sampler.read()
        try await Task.sleep(for: .milliseconds(300))
        let reading = await sampler.read()
        #expect((0...1).contains(try #require(reading.cpu)))
        #expect(reading.memory > 0.05 && reading.memory < 1)
        #expect(reading.disk > 0 && reading.disk < 1)
        #expect(reading.download != nil)
    }

    @Test func aWarningRepeatsOnlyLaterOrWhenItGetsWorse() {
        var policy = NoticePolicy()
        let start = Date(timeIntervalSince1970: 0)
        let attempts: [(Notice.Kind, Level, TimeInterval)] = [
            (.heat, .raised, 0), (.heat, .raised, 60), (.heat, .critical, 61), (.heat, .raised, 120), (.memory, .raised, 120), (.heat, .raised, 3600)
        ]
        let shown = attempts.map { kind, level, seconds in policy.allows(kind, level, at: start + seconds) }
        #expect(shown == [true, false, true, false, true, true])
    }

    @Test func oneTemperatureAlwaysReadsTheSame() {
        #expect(Level.heat(celsius: 54, system: .nominal) == .normal)
        #expect(Level.heat(celsius: 54, system: .fair) == .normal)
        #expect(Level.heat(celsius: 80, system: .nominal) == .raised)
        #expect(Level.heat(celsius: 80, system: .fair) == .raised)
        #expect(Level.heat(celsius: 96, system: .nominal) == .critical)
        #expect(Level.heat(celsius: 80, system: .serious) == .critical)
        #expect(Level.heat(celsius: nil, system: .fair) == .raised)
    }

    @Test func warningsNameTheRealProblem() {
        let busy = ProcessUse(name: "node", cores: 0.99, memory: 0), idle = ProcessUse(name: "x", cores: 0.1, memory: 0)
        #expect(NoticePolicy.warning(heat: .normal, busiest: busy) == .processor)
        #expect(NoticePolicy.warning(heat: .raised, busiest: busy) == .heat)
        #expect(NoticePolicy.warning(heat: .raised, busiest: idle) == nil)
        #expect(NoticePolicy.warning(heat: .critical, busiest: nil) == .heat)
    }

    @Test func batteryWarnsOncePerStep() {
        #expect(NoticePolicy.crossedBatteryStep(from: 0.21, to: 0.2))
        #expect(!NoticePolicy.crossedBatteryStep(from: 0.2, to: 0.19))
        #expect(!NoticePolicy.crossedBatteryStep(from: 0.1, to: 0.3))
    }

    @Test func helpersAreNamedAfterTheirApp() {
        #expect(ProcessMeter.displayName(path: "/Volumes/X/Video Editor.app/Contents/Resources/node") == "Video Editor")
        #expect(ProcessMeter.displayName(path: "/usr/local/bin/node") == "node")
    }

    @Test func findsTheProgramKeepingACoreBusy() async throws {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/yes")
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        defer { process.terminate() }
        var meter = ProcessMeter()
        _ = meter.measure()
        try await Task.sleep(for: .milliseconds(500))
        let usage = meter.measure()
        let busiest = try #require(usage.busiest)
        #expect(busiest.cores > 0.5 && busiest.cores < 12)
    }
}
