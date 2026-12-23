# Island Companion: instructions for AI assistants

A native macOS app (Swift 6, SwiftUI, Swift Package Manager) that turns the notch into a dynamic island.

## Install it for someone

1. Check that `sw_vers -productVersion` is 15 or later and that Xcode 26 or newer is in `/Applications`. If Xcode is missing, offer two choices: the ready-made download under Install in README.md, which the person opens and allows themselves, or installing Xcode from the App Store and opening it once. It is a large download; do not start it for them.
2. Clone the repository to a folder they agree to, then run `./install.sh` in it. It puts the app in `/Applications` and opens it. Without write access there, use `./install.sh ~/Applications` after creating that folder.
3. Never use `sudo`, and do not change Gatekeeper or privacy settings. The app does not need either.
4. Tell them to point at the notch, choose a city in Settings (menu bar icon), and click Connect on Tasks, Calendar and Notes. Only they can allow the permission prompts.

To connect yourself afterwards, ask first, because it lets you read their tasks, events, note titles, flashcards and learning topics. They turn on Settings > AI assistants, which also shows the setup for each assistant.

To update: `git pull && ./install.sh`. To uninstall, follow the README.

## Change the code

- `swift test` runs the tests; `./run.sh` builds and opens the app from `dist/`.
- Add every text to both `Resources/en.lproj` and `Resources/ar.lproj`, and check the layout right to left.
- The closed island stays solid black and at the notch's height; only a reminder over a full-screen app drops below it.
- Never write Islamic content: no verses, sayings, meanings, titles or rulings from memory. `Tips.json` holds only exact published texts with their source; anything else comes from the user, with its source.
- No analytics or location services. Weather, Ask Claude and the music site are the only network requests, and all stay off until the user turns them on.
- `IslandCompanion mcp` and `IslandCompanion hook` only pass messages to the running app through a private socket. Tools never delete, and hooks never forward prompts, answers or file paths.
- After changing `plugin/`, run `claude plugin validate .` and raise the version in `plugin.json`.
