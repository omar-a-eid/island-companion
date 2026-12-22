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
    let timers: TimerStore
    let shelf: ShelfStore
    let clipboard: ClipboardStore
    let weather: WeatherStore
    let brief: BriefStore

    init(defaults: UserDefaults = .standard, folder: URL = AppFolder.url) {
        cards = FlashcardStore(folder: folder)
        shelf = ShelfStore(folder: folder)
        clipboard = ClipboardStore(defaults: defaults)
        weather = WeatherStore(defaults: defaults)
        brief = BriefStore(defaults: defaults)
        appearance = AppearanceStore(defaults: defaults)
        notes = NotesStore(defaults: defaults)
        tasbeeh = TasbeehStore(defaults: defaults)
        prayer = PrayerStore(defaults: defaults)
        timers = TimerStore(defaults: defaults)
        live = LiveCenter(defaults: defaults, player: player, agenda: agenda, prayer: prayer, timers: timers)
    }

    func morningNotice(at now: Date) -> Notice? {
        brief.notice(at: now, tasks: agenda.tasksForToday(at: now).count, events: agenda.eventsForToday(at: now).count, cards: cards.due(at: now).count)
    }

    func refresh() {
        Task { await agenda.refresh() }
        Task { await notes.refresh() }
    }
}
