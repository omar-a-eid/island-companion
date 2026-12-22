import Foundation

@MainActor
struct Stores {
    let agenda = AgendaStore()
    let appearance: AppearanceStore
    let device = DeviceStore()
    let player = PlayerStore()
    let volume = VolumeStore()
    let prayer: PrayerStore
    let live: LiveCenter
    let notes: NotesStore
    let tasbeeh: TasbeehStore
    let cards: FlashcardStore

    init(defaults: UserDefaults = .standard, folder: URL = AppFolder.url) {
        cards = FlashcardStore(folder: folder)
        appearance = AppearanceStore(defaults: defaults)
        notes = NotesStore(defaults: defaults)
        tasbeeh = TasbeehStore(defaults: defaults)
        prayer = PrayerStore(defaults: defaults)
        live = LiveCenter(defaults: defaults, player: player, agenda: agenda, prayer: prayer)
    }

    func refresh() {
        Task { await agenda.refresh() }
        Task { await notes.refresh() }
    }
}
