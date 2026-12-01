# Recall

![Recall: keep the prompts you reuse, copy one in a keystroke, and let Claude make it sharper.](docs/hero.png)

A small native macOS app for keeping the prompts you reuse. Write a prompt once, then copy it anywhere with one keystroke.

Recall is built with SwiftUI and SwiftData. Your library stays on your Mac: no accounts and no sync. The only thing that leaves your Mac is a prompt you choose to improve with Claude, which goes through your local Claude Code installation.

## Features

- Two panes: a searchable list of prompts and the selected prompt.
- Favorites pin to the top. Everything else sorts by most recently edited.
- Edits save automatically.
- Copy from the floating Copy Prompt button, the copy button on any row, or the keyboard.
- Deleting a prompt can be undone.
- Each prompt keeps a version history. Open it to compare any version with the current text, and restore a version to return to it. Restoring removes every newer version.
- Improve with Claude turns a rough idea into a finished, ready-to-paste prompt: one structured paragraph built around what you want done. It works out where the prompt will run (a fresh chat, an ongoing session, or a coding agent such as Claude Code), adds the method an expert would use, and keeps every specific you gave, with no placeholders to fill in. To refine a prompt, write the new requirements under it and improve it again. It runs the `claude` command-line tool from [Claude Code](https://claude.com/claude-code) with your Claude Code sign-in, using Claude Sonnet 5.5 at low effort, and counts toward your Claude usage. The version before the rewrite stays in the history.

![Version history comparing an earlier version with the current prompt](docs/history.png)

## Keyboard

| Action | Shortcut |
|---|---|
| New prompt | ⌘N |
| Copy selected prompt | ⇧⌘C (or ⌘C when the list has focus) |
| Search | ⌘F |
| Add or remove favorite | ⌘D |
| Delete prompt | ⌘⌫ (or ⌫ in the list) |
| Improve with Claude | ⇧⌘I (Esc cancels) |
| Show or hide version history | ⌘Y |
| Undo delete, restore, or improve | ⌘Z |

## Requirements

- macOS 26 or later
- Xcode 26 or later
- Claude Code, installed and signed in, for Improve with Claude

## Build and run

Open `Recall.xcodeproj` in Xcode and press ⌘R.

To install a Release build in your Applications folder:

```sh
xcodebuild -project Recall.xcodeproj -scheme Recall -configuration Release -derivedDataPath build build
ditto build/Build/Products/Release/Recall.app /Applications/Recall.app
```

The build is signed ad hoc for your own Mac. It is not notarized, so it is not meant for distribution.

From the command line:

```sh
xcodebuild -project Recall.xcodeproj -scheme Recall -configuration Debug -derivedDataPath build build
open build/Build/Products/Debug/Recall.app
```

Debug builds accept launch arguments for testing:

- `-UseInMemoryStore YES` keeps prompts in memory only.
- `-SeedSampleData YES` adds a few sample prompts to an empty library.
- `-ForceAppearance dark` or `-ForceAppearance light` overrides the system appearance.

Prompts are stored in `~/Library/Application Support/Recall/Recall.store`. Recall runs without the App Sandbox, because a sandboxed app cannot run the Claude Code command-line tool or read its sign-in.
