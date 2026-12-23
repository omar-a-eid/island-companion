import Foundation

@MainActor
struct Stores {
    let agenda = AgendaStore()
    let appearance: AppearanceStore
    let device = DeviceStore()
    let player = PlayerStore()
    let volume = VolumeStore()
    let music: MusicBrowser
    let prayer: PrayerStore
    let live: LiveCenter
    let pins: PinStore
    let notes: NotesStore
    let tasbeeh: TasbeehStore
    let cards: FlashcardStore
    let timers: TimerStore
    let shelf: ShelfStore
    let clipboard: ClipboardStore
    let weather: WeatherStore
    let brief: BriefStore
    let greeter: Greeter
    let learn: LearnStore
    let sessions = SessionStore()
    let connector: ConnectorStore
    let ask: AskStore

    init(defaults: UserDefaults = .standard, folder: URL = AppFolder.url, ask: AskStore = AskStore()) {
        self.ask = ask
        connector = ConnectorStore(defaults: defaults, folder: folder)
        cards = FlashcardStore(folder: folder)
        shelf = ShelfStore(folder: folder)
        clipboard = ClipboardStore(defaults: defaults)
        weather = WeatherStore(defaults: defaults)
        music = MusicBrowser(defaults: defaults)
        music.willPlay = { [player] in await player.makeWay() }
        brief = BriefStore(defaults: defaults)
        learn = LearnStore(folder: folder)
        greeter = Greeter(defaults: defaults)
        appearance = AppearanceStore(defaults: defaults)
        notes = NotesStore(defaults: defaults)
        tasbeeh = TasbeehStore(defaults: defaults)
        prayer = PrayerStore(defaults: defaults)
        timers = TimerStore(defaults: defaults)
        pins = PinStore(defaults: defaults)
        live = LiveCenter(defaults: defaults, player: player, agenda: agenda, prayer: prayer, timers: timers, sessions: sessions, pins: pins, notes: notes)
    }

    func morningNotice(at now: Date) -> Notice? {
        brief.notice(at: now, tasks: agenda.tasksForToday(at: now).count, events: agenda.eventsForToday(at: now).count, cards: cards.due(at: now).count)
    }

    func refresh() {
        Task { await agenda.refresh() }
        Task { await notes.refresh() }
    }
}
