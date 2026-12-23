import KeyboardShortcuts
import SwiftUI

struct EverydaySettings: View {
    @Bindable var brief: BriefStore
    @Bindable var learn: LearnStore
    @Bindable var weather: WeatherStore
    @Bindable var music: MusicBrowser
    let hasPlace: Bool

    var body: some View {
        Form {
            Section {
                KeyboardShortcuts.Recorder("Quick add shortcut", name: .quickAdd)
            } footer: {
                note("Works in every app. Type a task, “note …”, “timer 10 tea” or “question = answer”, in English or Arabic.")
            }
            Section {
                Toggle("Find and play songs in the island", isOn: $music.isOn)
            } header: {
                Text("Music")
            } footer: {
                note("Goes online: opens YouTube or YouTube Music inside the island, where Google sees what it would in a browser. If YouTube is playing in Safari, it carries on here; macOS asks you first. Turning it off signs you out and removes what the sites saved.")
            }
            Section("Your day") {
                Toggle("Show it every morning", isOn: $brief.settings.isOn)
                if brief.settings.isOn { DatePicker("At", selection: time, displayedComponents: .hourAndMinute) }
            }
            Section {
                Toggle("Show something to learn once a day", isOn: $learn.reminds)
            } header: {
                Text("Learn")
            } footer: {
                note("Around midday, about the topics you chose on the Learn page.")
            }
            Section {
                Toggle("Show the weather", isOn: $weather.isOn).disabled(!hasPlace)
            } header: {
                Text("Weather")
            } footer: {
                note(hasPlace
                    ? "Goes online: sends the rough position of your prayer city, to about 11 km, to Open-Meteo every half hour while you look at it, or sooner after a failed try. Nothing else is sent."
                    : "Choose a city under Prayer times first.")
            }
        }
        .formStyle(.grouped)
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
    }

    private var time: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: brief.settings.minuteOfDay / 60, minute: brief.settings.minuteOfDay % 60, second: 0, of: .now) ?? .now
        } set: {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
            brief.settings.minuteOfDay = (parts.hour ?? 8) * 60 + (parts.minute ?? 0)
        }
    }
}
