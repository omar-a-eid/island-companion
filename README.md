# Island Companion

A dynamic island for the Mac's notch: music, tasks, calendar, notes, prayer times, tasbeeh and the health of your Mac. In English and Arabic.

[العربية](README.ar.md)

![The open island](docs/images/overview.png)

## Install

You need macOS 15 or later and [Xcode](https://apps.apple.com/app/xcode/id497799835) 26 or newer, which is free. Open Xcode once after installing it. The smaller Command Line Tools are not enough.

```sh
git clone https://github.com/omar-a-eid/island-companion.git
cd island-companion
./install.sh
```

This builds the app on your Mac, puts it in Applications and opens it. To update, run `git pull && ./install.sh`.

### With an AI assistant

Paste this into Claude Code, Codex or another assistant that can run commands on your Mac:

```
Install Island Companion on this Mac from https://github.com/omar-a-eid/island-companion. Read its AGENTS.md first.
```

### Which Macs

It is developed on an Apple silicon Mac with a notch and a recent macOS. Without a notch it draws a small island at the top of the screen. Macs without a notch, macOS 15 and Intel Macs are untested: please report what you find.

## Use

1. **At rest** it shows what is active beside the notch: music, or a prayer, task or event within 30 minutes.
2. **Point at it** and it widens with details and buttons. Swipe, or turn the mouse wheel, to switch.
3. **Click it**, or hold the pointer at the top of the screen, to open it fully.

![Pointing at the notch](docs/images/pointing.png)

| Page | What it does |
|---|---|
| Overview | Several things at once |
| Tasks | Your Apple Reminders. Type "Call Ali tomorrow 3pm" to add one with a time. |
| Calendar | Your next events, with a Join button for online meetings |
| Notes | Your recent Apple Notes, and a quick way to add one |
| Now playing | Cover, progress, controls and volume |
| Prayer | The five daily prayers, with reminders |
| Tasbeeh | A counter for after prayer or a single phrase |
| Device | Processor, memory, heat, storage, battery and network, with warnings |

Choose your city, what shows beside the notch, reminders and opening at login in **Settings**, from the menu bar icon. Colours are on the palette page.

![Prayer times](docs/images/prayer.png)

## Privacy

The app makes no network requests of its own and has no analytics or account. Prayer times are calculated on your Mac from the city you choose; it never asks for your location. Tasks, events and notes are read from Apple's apps only after you click Connect. Online meetings open in your browser or meeting app.

## Good to know

- **Permissions after an update:** the app is signed on your own Mac, without a paid Apple certificate, so macOS may ask for access again.
- **Prayer times** can differ from your mosque by a few minutes. You can choose the method and adjust each prayer.
- **Now playing and exact temperatures** use parts of macOS that Apple does not document, so a macOS update could stop them. The rest would keep working.
- **Other apps' notifications** can't be shown: macOS gives apps no public way to read them.

## Uninstall

Turn off **Open at login**, quit from the menu bar icon and move the app to the Trash. To remove its settings too, run `defaults delete io.github.island-companion`.

## Develop

```sh
swift test   # the tests
./run.sh     # build and open from dist/
```

Every text needs an entry in both `Resources/en.lproj` and `Resources/ar.lproj`.

## Licence

[MIT](LICENSE). Prayer times use [Adhan Swift](https://github.com/batoulapps/adhan-swift), also MIT: see [third-party notices](THIRD-PARTY-NOTICES.md).
