import SwiftUI

struct DeviceView: View {
    let store: DeviceStore

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { proxy in
                if let reading = store.reading { tiles(reading).environment(\.isShortTile, proxy.size.height < 150) }
            }
            if !store.accessories.isEmpty { accessories }
        }
        .task { await store.watch() }
        .task { await store.watchAccessories() }
    }

    private var accessories: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(store.accessories) { accessory in
                    HStack(spacing: 5) {
                        Image(systemName: accessory.symbol)
                        Text(verbatim: accessory.name)
                        if let charge = accessory.charge { Text(verbatim: percent(charge)).monospacedDigit().foregroundStyle(accessory.level.color ?? .white) }
                    }
                    .font(.system(size: 10.5, weight: .medium)).foregroundStyle(Theme.secondaryText)
                    .padding(.horizontal, 9).frame(height: 20).pane(radius: 10)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .scrollIndicators(.never).frame(height: 20)
    }

    private func tiles(_ reading: DeviceReading) -> some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            GridRow {
                Tile(title: "Processor", symbol: "cpu", value: reading.cpu.map(percent), level: reading.cpuLevel,
                     detail: reading.busiest.map { Text(verbatim: "\($0.name) \(percent($0.cores))") }, history: store.cpuHistory)
                Tile(title: "Memory", symbol: "memorychip", value: percent(reading.memory), level: reading.memoryPressure,
                     detail: Text("\(bytes(Int64(reading.memoryUsed), .memory)) of \(bytes(Int64(reading.memoryTotal), .memory))"), history: store.memoryHistory)
                Tile(title: "Heat", symbol: "thermometer.medium", value: reading.celsius.map(DeviceFormat.temperature), level: reading.heat, detail: heat(reading))
            }
            GridRow {
                Tile(title: "Storage", symbol: "internaldrive", value: percent(reading.disk), level: reading.diskLevel,
                     detail: Text("\(bytes(reading.diskFree, .file)) free"), fraction: reading.disk)
                if let battery = reading.battery {
                    Tile(title: "Battery", symbol: battery.isPluggedIn ? "battery.100percent.bolt" : "battery.75percent", value: percent(battery.charge),
                         level: !battery.isPluggedIn && battery.charge < 0.1 ? .critical : !battery.isPluggedIn && battery.charge < 0.2 ? .raised : .normal,
                         detail: battery.isCharging ? Text("Charging") : battery.isPluggedIn ? Text("Plugged in") : Text("On battery"), fraction: battery.charge)
                }
                Tile(title: "Network", symbol: "network", value: reading.download.map { "↓ " + rate($0) },
                     detail: reading.upload.map { Text(verbatim: "↑ " + rate($0)) })
            }
        }
    }

    private func percent(_ value: Double) -> String { DeviceFormat.percent(value) }
    private func bytes(_ value: Int64, _ style: ByteCountFormatStyle.Style) -> String { value.formatted(.byteCount(style: style)) }
    private func rate(_ value: Double) -> String {
        String(localized: "\(Int64(value).formatted(.byteCount(style: .file, spellsOutZero: false)))/s")
    }

    private func heat(_ reading: DeviceReading) -> Text {
        if reading.isSlowedByHeat { return Text("Hot, running slower") }
        return switch reading.heat {
        case .normal: Text("Normal")
        case .raised: Text("Warm")
        case .critical: Text("Hot")
        }
    }
}

/// Fits beside the notch: processor, memory and heat at a glance.
struct DeviceSummary: View {
    let store: DeviceStore

    var body: some View {
        HStack(spacing: 9) {
            if let reading = store.reading {
                item("cpu", reading.cpu.map(DeviceFormat.percent), reading.cpuLevel, "Processor")
                item("memorychip", DeviceFormat.percent(reading.memory), reading.memoryPressure, "Memory")
                item("thermometer.medium", reading.celsius.map(DeviceFormat.temperature), reading.heat, "Heat")
            }
        }
        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
        .task { await store.watch() }
    }

    @ViewBuilder private func item(_ symbol: String, _ value: String?, _ level: Level, _ title: LocalizedStringKey) -> some View {
        if let value {
            HStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 9.5, weight: .semibold))
                Text(verbatim: value).monospacedDigit()
            }
            .foregroundStyle(level.color ?? Theme.secondaryText)
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue(Text(verbatim: value))
        }
    }
}

enum DeviceFormat {
    static func percent(_ value: Double) -> String { value.formatted(.percent.precision(.fractionLength(0))) }
    static func temperature(_ celsius: Double) -> String {
        Measurement(value: celsius, unit: UnitTemperature.celsius).formatted(.measurement(width: .narrow, numberFormatStyle: .number.precision(.fractionLength(0))))
    }
}

extension Level {
    var color: Color? {
        switch self {
        case .normal: nil
        case .raised: .orange
        case .critical: Color(red: 1, green: 0.45, blue: 0.42)
        }
    }
}

private extension EnvironmentValues {
    @Entry var isShortTile = false
}

private struct Tile: View {
    let title: LocalizedStringKey
    let symbol: String
    let value: String?
    var level = Level.normal
    var detail: Text?
    var history: [Double] = []
    var fraction: Double?
    @Environment(\.accent) private var accent
    @Environment(\.isShortTile) private var isShort

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(title, systemImage: symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.secondaryText)
            Spacer(minLength: 0)
            Text(verbatim: value ?? "–")
                .font(.system(size: 20, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(level.color ?? .white)
                .lineLimit(1).minimumScaleFactor(0.7)
            if !isShort, let detail { detail.font(.system(size: 10, weight: .medium)).foregroundStyle(Theme.secondaryText).lineLimit(1) }
            if !isShort, let fraction {
                Capsule().fill(.white.opacity(0.12)).frame(height: 4)
                    .overlay(alignment: .leading) {
                        GeometryReader { Capsule().fill(tint).frame(width: $0.size.width * min(max(fraction, 0), 1)) }
                    }
                    .padding(.top, 3)
                    .accessibilityHidden(true)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(alignment: .bottom) {
            if history.count > 1 {
                Sparkline(values: history).fill(LinearGradient(colors: [tint.opacity(0.4), tint.opacity(0.03)], startPoint: .top, endPoint: .bottom))
                    .frame(height: 44)
                    .accessibilityHidden(true)
            }
        }
        .clipShape(.rect(cornerRadius: Theme.innerCorner, style: .continuous))
        .pane(radius: Theme.innerCorner)
        .accessibilityElement(children: .combine)
    }

    private var tint: Color { level.color ?? accent }
}

/// Newest value at the trailing edge, on a fixed 0 to 100% scale.
private struct Sparkline: Shape {
    let values: [Double]

    func path(in rect: CGRect) -> Path {
        let step = rect.width / CGFloat(DeviceStore.historyLength - 1)
        let start = rect.maxX - step * CGFloat(values.count - 1)
        return Path { path in
            path.move(to: CGPoint(x: start, y: rect.maxY))
            for (index, value) in values.enumerated() {
                path.addLine(to: CGPoint(x: start + step * CGFloat(index), y: rect.maxY - rect.height * min(max(value, 0), 1)))
            }
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
