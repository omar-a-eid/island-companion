# Island Companion

A dynamic island for the Mac's notch: music, tasks, calendar, notes, flashcards, timers, prayer times, tasbeeh, Claude and the health of your Mac. In English and Arabic.

[العربية](README.ar.md)

![The open island](docs/images/overview.png)

## Install

### Download

For Apple silicon Macs (M1 or later) with macOS 15 or later. Xcode is not needed.

1. Download **[Island-Companion.zip](https://github.com/omar-a-eid/island-companion/releases/latest/download/Island-Companion.zip)** and open it to unzip it.
2. Move **Island Companion** to your Applications folder, then open it.
3. macOS blocks it the first time, because it is not signed with a paid Apple certificate. Close the message, go to **System Settings > Privacy & Security**, scroll down and click **Open Anyway**.

To update, quit the app, download it again and replace the old copy. You may need to click **Open Anyway** again, but the permissions you gave normally stay.

### Build it yourself

You need macOS 15 or later and [Xcode](https://apps.apple.com/app/xcode/id497799835) 26 or newer, which is free. Open Xcode once after installing it. The smaller Command Line Tools are not enough.

```sh
git clone https://github.com/omar-a-eid/island-companion.git
cd island-companion
./install.sh
```

This builds the app on your Mac, puts it in Applications and opens it, without the first-time block. To update, run `git pull && ./install.sh`.

### With an AI assistant

Paste this into Claude Code, Codex or another assistant that can run commands on your Mac:

```
Install Island Companion on this Mac from https://github.com/omar-a-eid/island-companion. Read its AGENTS.md first.
```

### Which Macs

It is developed on an Apple silicon Mac with a notch and a recent macOS. Without a notch it draws a small island at the top of the screen. Macs without a notch, macOS 15 and Intel Macs are untested: please report what you find.

## Use

1. **At rest** it shows what is active beside the notch: music, a timer, a Claude Code session, or a prayer, task or event within 30 minutes.
2. **Point at it** and it widens with details and buttons. Swipe, or turn the mouse wheel, to switch.
3. **Click it**, or hold the pointer at the top of the screen, to open it fully.

![Pointing at the notch](docs/images/pointing.png)

When a reminder comes due it widens for a moment; over an app in full screen it drops below the notch instead.

![A prayer reminder over a full-screen app](docs/images/full-screen.png)

The names around the notch are its four places. Click the magnifying glass to find a page, task, event, note or card, or to add what you typed.

**Now** opens first: what matters at this moment, most urgent at the top, beside the cards you choose in Settings.

| Page | What it does |
|---|---|
| **Now** | |
| Now playing | Cover, progress, controls and volume, and YouTube or YouTube Music to find another song |
| **Plan** | |
| Your day | Today's events, tasks, next prayer, cards to review and weather, with a morning reminder |
| Tasks | Your Apple Reminders. Type "Call Ali tomorrow 3pm" to add one with a time. |
| Calendar | Your next events, with a Join button for online meetings |
| Notes | Your recent Apple Notes, and a quick way to add one |
| Focus | Focus sessions with breaks, and timers such as "10 tea" |
| **Prayer** | |
| Times | The five daily prayers, with a reminder and an optional sound |
| Tasbeeh | A counter for after prayer or a single phrase |
| **Tools** | |
| Learn | One short tip at a time on the topics you choose: programming, marketing, productivity, Islam or your own. Your answers (too easy, just right, too hard, more of this) set the level and how often a topic returns. Nothing Islamic is written by AI: the included verses are published texts, and you can add your own with their source. |
| Cards | Spaced repetition with FSRS. Type "question = answer", or import JSON or an Anki text export. |
| Files | Drag files to the notch to keep them at hand or AirDrop them. Clipboard history keeps text only, and is off until you turn it on. |
| Claude | Claude Code sessions that are working, waiting for you or finished, and short questions to Claude |
| This Mac | Processor, memory, heat, storage, battery, network and Bluetooth devices, with warnings |
| Look | Colour, glass or black, size, and which pages are listed |

![Learn](docs/images/learn.png)

![Flashcards](docs/images/flashcards.png)

![Now playing](docs/images/player.png)

**Pin** a task, event or note with the pin on its row, or type "pin gate code 4821", to keep it at the top of Now and beside the notch.

**Quick add:** set a shortcut in Settings to add a task, note, flashcard, timer or pin from any app.

Choose your city, what shows beside the notch, reminders and opening at login in **Settings**, from the menu bar icon.

**Resize it** by dragging a side, the bottom or a corner. Double-click an edge to reset it.

![Prayer times](docs/images/prayer.png)

## Connect an AI assistant

Turn on **Settings > AI assistants**, then copy the setup for Claude Code, Codex or Claude Desktop from there. For Claude Code it is this plugin:

```sh
claude plugin marketplace add omar-a-eid/island-companion
claude plugin install island-companion@island-companion
```

Then ask for things like "what is due today?", "add a task for 3pm" or "make flashcards from this chapter". Assistants can read your tasks, events, note titles, flashcards and learning topics, add new ones, start timers and complete tasks. They cannot delete anything. The connection is a private file on your Mac that only your account can open, not a network port.

The plugin also shows your sessions beside the notch. It passes on only the session's id, folder name and what happened, never your prompts or Claude's answers.

It has been tried with Claude Code. Codex and Claude Desktop are untested.

**Ask Claude** answers short questions in the island. It needs your own [Claude API key](https://platform.claude.com/settings/keys), and Anthropic charges your API account for each question. It uses Claude Opus 5.6, which an account with zero data retention cannot use; if the model declines a question, Anthropic may answer with another Claude model.

## Privacy

There are no analytics and no account. The app goes online only for three things, all off until you turn them on:

- **Weather** sends the position of the city you chose, rounded to about 11 km, to [Open-Meteo](https://open-meteo.com).
- **Ask Claude** sends your question and the conversation so far to Anthropic. Your key is kept in the Mac's keychain, and the conversation is gone when you quit. **Write more** on the Learn page uses the same key and sends your topics, levels and the titles you have read or liked, only when you click it.
- **Finding songs** opens YouTube or YouTube Music inside the island, where Google sees what it would in a browser. If YouTube is playing in Safari, it carries on here; macOS asks you first. Turning it off signs you out and removes what the sites saved.

If you connect an AI assistant, what it reads goes to the company that runs it. Prayer times are calculated on your Mac from the city you choose; it never asks for your location. Tasks, events and notes are read from Apple's apps only after you click Connect. Online meetings open in your browser or meeting app.

## Good to know

- **Permissions after an update:** downloaded versions share one signature, so macOS normally keeps them. If you build the app yourself, each build counts as a new app: click Connect again.
- **Prayer times** can differ from your mosque by a few minutes. You can choose the method and adjust each prayer.
- **Now playing and exact temperatures** use parts of macOS that Apple does not document, so a macOS update could stop them. The rest would keep working.
- **Other apps' notifications** can't be shown: macOS gives apps no public way to read them.
- **Weather** uses Open-Meteo's free service, which is for non-commercial use.

## If something goes wrong

- **macOS says it can't check the app:** that is the block described under [Download](#download). Click **Open Anyway** in System Settings > Privacy & Security, or build the app yourself.
- **The install stops with an error about Xcode:** open Xcode once, accept its licence and let it finish installing, then run `./install.sh` again.
- **Tasks, Calendar or Notes stay empty:** allow Island Companion in System Settings > Privacy & Security, under Reminders, Calendars or Automation, then open the app again.
- **No prayer times:** choose your city in Settings.
- **Anything else:** [open an issue](https://github.com/omar-a-eid/island-companion/issues) with your Mac model, your macOS version and what you saw. If you built it yourself, add the last lines from Terminal.

## Uninstall

Turn off **Open at login**, quit from the menu bar icon and move the app to the Trash. To remove its settings too, run `defaults delete io.github.island-companion` and delete `~/Library/Application Support/Island Companion`, which holds your flashcards. Remove your API key in Settings first.

## Develop

```sh
swift test   # the tests
./run.sh     # build and open from dist/
```

Every text needs an entry in both `Resources/en.lproj` and `Resources/ar.lproj`.

## Licence

[MIT](LICENSE). Prayer times use [Adhan Swift](https://github.com/batoulapps/adhan-swift), flashcards [Swift FSRS](https://github.com/open-spaced-repetition/swift-fsrs) and the shortcut [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts), all MIT: see [third-party notices](THIRD-PARTY-NOTICES.md). Weather data by [Open-Meteo](https://open-meteo.com) ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)).
