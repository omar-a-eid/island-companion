import AppKit
import os
import ServiceManagement
import SwiftUI

@MainActor
enum SettingsWindow {
    private static var window: NSWindow?
    private static let selection = SettingsSelection()

    static func show(_ stores: Stores, page: SettingsPage = .live) {
        selection.page = page
        let window = window ?? self.window(stores, page: page)
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    static func window(_ stores: Stores, page: SettingsPage) -> NSWindow {
        selection.page = page
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(stores: stores, selection: selection)
            .environment(\.layoutDirection, IslandView.layoutDirection)))
        window.title = String(localized: "Island Companion Settings")
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}

enum SettingsPage { case live, overview, everyday, prayer, assistants }

@MainActor @Observable
final class SettingsSelection { var page = SettingsPage.live }

struct SettingsView: View {
    let stores: Stores
    @Bindable var selection: SettingsSelection

    var body: some View {
        TabView(selection: $selection.page) {
            LiveSettings(live: stores.live).tabItem { Label("Beside the notch", systemImage: "rectangle.topthird.inset.filled") }.tag(SettingsPage.live)
            OverviewSettings(appearance: stores.appearance).tabItem { Label("Now", systemImage: "square.grid.2x2") }.tag(SettingsPage.overview)
            EverydaySettings(brief: stores.brief, learn: stores.learn, weather: stores.weather, hasPlace: stores.prayer.settings.place?.isValid == true)
                .tabItem { Label("Every day", systemImage: "sun.horizon") }.tag(SettingsPage.everyday)
            PrayerSettingsForm(store: stores.prayer).tabItem { Label("Prayer times", systemImage: "moon.stars") }.tag(SettingsPage.prayer)
            AssistantSettings(connector: stores.connector, ask: stores.ask).tabItem { Label("AI assistants", systemImage: "sparkles") }.tag(SettingsPage.assistants)
        }
        .frame(width: 580, height: 520)
    }
}

private struct LiveSettings: View {
    @Bindable var live: LiveCenter
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Toggle("Open at login", isOn: $opensAtLogin)
                .onChange(of: opensAtLogin) { _, isOn in setOpensAtLogin(isOn) }
            Section("Show when I point at the notch") {
                Toggle("Music", isOn: shows(.music))
                Toggle("Next prayer", isOn: shows(.prayer))
                Toggle("Tasks", isOn: shows(.task))
                Toggle("Calendar events", isOn: shows(.event))
                Toggle("Timers", isOn: shows(.timer))
                Toggle("Claude Code", isOn: shows(.claude))
                Toggle("Pinned", isOn: shows(.pin))
            }
            Section {
                Picker("The rest of the time", selection: $live.preferences.rest) {
                    Text("Just the notch").tag(LiveRest.notch)
                    Text("Small icons").tag(LiveRest.icons)
                    Text("Small icons and player buttons").tag(LiveRest.buttons)
                }
            } footer: {
                Text("Icons sit on either side of the notch while music plays or something is near, so they can cover part of the menu bar.")
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            }
            Section("Remind me") {
                Toggle("When a prayer time comes", isOn: reminder(.prayer))
                Toggle("Play a sound at prayer time", isOn: $live.preferences.playsPrayerSound)
                    .disabled(live.preferences.mutedReminders.contains(.prayer))
                Toggle("When a task is due", isOn: reminder(.task))
                Toggle("5 minutes before an event", isOn: reminder(.event))
                Toggle("When Claude Code needs me or finishes", isOn: reminder(.claude))
                Toggle("When this Mac is hot, busy, or low on memory or battery", isOn: $live.preferences.showsDeviceWarnings)
            }
        }
        .formStyle(.grouped)
    }

    private func setOpensAtLogin(_ isOn: Bool) {
        let service = SMAppService.mainApp
        guard isOn != (service.status == .enabled) else { return }
        do {
            try isOn ? service.register() : service.unregister()
            if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch {
            Logger(subsystem: "io.github.island-companion", category: "settings").error("Login item: \(error.localizedDescription)")
            opensAtLogin = service.status == .enabled
        }
    }

    private func shows(_ source: LiveSource) -> Binding<Bool> { membership(source, in: \.hidden) }
    private func reminder(_ source: LiveSource) -> Binding<Bool> { membership(source, in: \.mutedReminders) }

    /// On while the source is absent from a set of exceptions.
    private func membership(_ source: LiveSource, in exceptions: WritableKeyPath<LivePreferences, Set<LiveSource>>) -> Binding<Bool> {
        Binding { !live.preferences[keyPath: exceptions].contains(source) } set: { isOn in
            if isOn { live.preferences[keyPath: exceptions].remove(source) } else { live.preferences[keyPath: exceptions].insert(source) }
        }
    }
}

private struct PrayerSettingsForm: View {
    @Bindable var store: PrayerStore
    private let isArabic = IslandView.layoutDirection == .rightToLeft
    private static let custom = "custom"

    var body: some View {
        let cities = PrayerCity.sorted(for: .current, isArabic: isArabic)
        Form {
            Section {
                Picker("City", selection: city) {
                    if store.settings.place == nil { Text("Choose a city").tag("") }
                    ForEach(cities.near) { Text(verbatim: $0.name(isArabic: isArabic)).tag($0.id) }
                    Divider()
                    ForEach(cities.others) { Text(verbatim: $0.name(isArabic: isArabic)).tag($0.id) }
                    Divider()
                    Text("Other place").tag(Self.custom)
                }
                if let place = store.settings.place, place.cityID == nil {
                    TextField("Latitude", value: coordinate(\.latitude), format: .number.precision(.fractionLength(0...4)))
                    TextField("Longitude", value: coordinate(\.longitude), format: .number.precision(.fractionLength(0...4)))
                    if !place.isValid { Text("These coordinates don't exist.").foregroundStyle(.red) }
                }
                Picker("Method", selection: $store.settings.method) {
                    ForEach(PrayerMethod.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Picker("Asr", selection: $store.settings.isHanafi) {
                    Text("Standard (Shafi, Maliki, Hanbali)").tag(false)
                    Text("Hanafi").tag(true)
                }
            } footer: {
                Text("Times are calculated on this Mac and may differ from your mosque by a few minutes. Prayer times never go online.")
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            }
            if store.settings.place != nil {
                Section("Adjust by minutes") {
                    ForEach(Prayer.allCases, id: \.self) { prayer in
                        Stepper(value: adjustment(prayer), in: -30...30) {
                            HStack {
                                Text(verbatim: prayer.name)
                                Spacer()
                                Text(verbatim: store.today(at: .now).first { $0.prayer == prayer }?.clock ?? "")
                                Text(verbatim: adjustment(prayer).wrappedValue.formatted(.number.sign(strategy: .always(includingZero: false))))
                                    .foregroundStyle(.secondary).frame(width: 34)
                            }
                            .monospacedDigit()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var city: Binding<String> {
        Binding { store.settings.place.map { $0.cityID ?? Self.custom } ?? "" } set: { id in
            if let city = PrayerCity.with(id: id) {
                store.choose(city)
            } else if id == Self.custom {
                store.settings.place = PrayerPlace(latitude: store.settings.place?.latitude ?? 0, longitude: store.settings.place?.longitude ?? 0)
            }
        }
    }

    private func coordinate(_ path: WritableKeyPath<PrayerPlace, Double>) -> Binding<Double> {
        Binding { store.settings.place?[keyPath: path] ?? 0 } set: { store.settings.place?[keyPath: path] = $0 }
    }

    private func adjustment(_ prayer: Prayer) -> Binding<Int> {
        Binding { store.settings.adjustments[prayer] ?? 0 } set: { store.settings.adjustments[prayer] = $0 == 0 ? nil : $0 }
    }
}

private extension PrayerMethod {
    var title: LocalizedStringKey {
        switch self {
        case .dubai: "United Arab Emirates"
        case .ummAlQura: "Umm al-Qura, Makkah"
        case .qatar: "Qatar"
        case .kuwait: "Kuwait"
        case .egyptian: "Egyptian General Authority"
        case .muslimWorldLeague: "Muslim World League"
        case .turkey: "Türkiye (Diyanet)"
        case .karachi: "Karachi"
        case .singapore: "Singapore"
        case .tehran: "Tehran"
        case .northAmerica: "North America (ISNA)"
        case .moonsightingCommittee: "Moonsighting Committee"
        }
    }
}
