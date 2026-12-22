import Foundation

/// A connected Bluetooth device, such as headphones or a mouse.
struct Accessory: Equatable, Identifiable, Sendable {
    let id: String
    let name: String
    let kind: String
    /// The lowest of its batteries: earbuds report one each. The case is left out.
    let charge: Double?

    var symbol: String {
        switch kind {
        case "Headphones", "Headset": "headphones"
        case "Mouse": "computermouse"
        case "Keyboard": "keyboard"
        case "Trackpad", "Magic Trackpad": "rectangle.and.hand.point.up.left"
        case "Gamepad", "Game Controller": "gamecontroller"
        case "Phone", "Smartphone": "iphone"
        case "Speaker", "Loudspeaker": "hifispeaker"
        default: "dot.radiowaves.left.and.right"
        }
    }

    var level: Level { charge.map { $0 < 0.1 ? .critical : $0 < 0.2 ? .raised : .normal } ?? .normal }

    /// Reads the answer of macOS's own system report, which needs no Bluetooth permission.
    static func list(from report: Data) throws -> [Accessory] {
        struct Report: Decodable {
            struct Section: Decodable { let device_connected: [[String: [String: JSONValue]]]? }
            let SPBluetoothDataType: [Section]
        }
        return try JSONDecoder().decode(Report.self, from: report).SPBluetoothDataType.flatMap { $0.device_connected ?? [] }.flatMap { $0 }.map { name, details in
            let batteries = ["Main", "Left", "Right"].compactMap { details["device_batteryLevel" + $0]?.text }.compactMap { Double($0.filter(\.isNumber)) }
            return Accessory(id: details["device_address"]?.text ?? name, name: name, kind: details["device_minorType"]?.text ?? "", charge: batteries.min().map { min($0 / 100, 1) })
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    @concurrent
    static func connected() async throws -> [Accessory] {
        let process = Process(), output = Pipe()
        process.executableURL = URL(filePath: "/usr/sbin/system_profiler")
        process.arguments = ["SPBluetoothDataType", "-json", "-detailLevel", "basic", "-timeout", "10"]
        (process.standardOutput, process.standardError) = (output, FileHandle.nullDevice)
        try process.run()
        let report = try output.fileHandleForReading.readToEnd() ?? Data()
        process.waitUntilExit()
        return try list(from: report)
    }
}
