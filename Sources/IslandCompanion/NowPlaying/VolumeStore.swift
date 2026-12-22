import AudioToolbox
import Observation
import os

/// The volume of whichever output the Mac is using. macOS reports changes, so the volume keys move the slider too.
@MainActor @Observable
final class VolumeStore {
    private static let logger = Logger(subsystem: "io.github.island-companion", category: "volume")
    private static var volume: AudioObjectPropertyAddress { address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioObjectPropertyScopeOutput) }
    private static var mute: AudioObjectPropertyAddress { address(kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput) }
    private static var output: AudioObjectPropertyAddress { address(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal) }

    /// 0 to 1, or nil when the output has no volume of its own, such as many HDMI displays.
    private(set) var level: Double?

    @ObservationIgnored private var device = AudioObjectID(kAudioObjectUnknown)
    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private lazy var levelChanged: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
        MainActor.assumeIsolated { self?.read() }
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        var output = Self.output
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &output, .main) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.followOutput() }
        }
        followOutput()
    }

    func set(_ newLevel: Double) {
        guard level != nil else { return }
        let clamped = min(max(newLevel, 0), 1)
        level = clamped
        if clamped > 0, Self.get(Self.mute, of: device, UInt32(0)) == 1 { Self.set(Self.mute, of: device, UInt32(0)) }
        let status = Self.set(Self.volume, of: device, Float32(clamped))
        if status != noErr { Self.logger.error("Could not set the volume: \(status)") }
    }

    private func followOutput() {
        for var address in [Self.volume, Self.mute] where device != kAudioObjectUnknown {
            AudioObjectRemovePropertyListenerBlock(device, &address, .main, levelChanged)
        }
        device = Self.get(Self.output, of: AudioObjectID(kAudioObjectSystemObject), AudioObjectID(kAudioObjectUnknown)) ?? AudioObjectID(kAudioObjectUnknown)
        for var address in [Self.volume, Self.mute] where device != kAudioObjectUnknown {
            AudioObjectAddPropertyListenerBlock(device, &address, .main, levelChanged)
        }
        read()
    }

    private func read() {
        let isMuted = Self.get(Self.mute, of: device, UInt32(0)) == 1
        level = Self.get(Self.volume, of: device, Float32(0)).map { isMuted ? 0 : Double($0) }
    }

    private static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func get<Value: BitwiseCopyable>(_ address: AudioObjectPropertyAddress, of object: AudioObjectID, _ empty: Value) -> Value? {
        var address = address, value = empty, size = UInt32(MemoryLayout<Value>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    @discardableResult
    private static func set<Value: BitwiseCopyable>(_ address: AudioObjectPropertyAddress, of object: AudioObjectID, _ value: Value) -> OSStatus {
        var address = address, value = value
        return AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(MemoryLayout<Value>.size), &value)
    }
}
