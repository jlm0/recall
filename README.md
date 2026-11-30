# Recall

A small native macOS app for keeping the prompts you reuse. Write a prompt once, then copy it anywhere with one keystroke.

Recall is built with SwiftUI and SwiftData. Everything stays on your Mac: no accounts, no sync, no network access (the app is sandboxed without the network entitlement).

## Features

- Two panes: a searchable list of prompts and the selected prompt.
- Favorites pin to the top. Everything else sorts by most recently edited.
- Edits save automatically.
- Copy from the floating Copy Prompt button, the copy button on any row, or the keyboard.
- Deleting a prompt can be undone.

## Keyboard

| Action | Shortcut |
|---|---|
| New prompt | ⌘N |
| Copy selected prompt | ⇧⌘C (or ⌘C when the list has focus) |
| Search | ⌘F |
| Add or remove favorite | ⌘D |
| Delete prompt | ⌘⌫ (or ⌫ in the list) |
| Undo delete | ⌘Z |

## Requirements

- macOS 26 or later
- Xcode 26 or later

## Build and run

Open `Recall.xcodeproj` in Xcode and press ⌘R.

From the command line:

```sh
xcodebuild -project Recall.xcodeproj -scheme Recall -configuration Debug -derivedDataPath build build
open build/Build/Products/Debug/Recall.app
```

Debug builds accept launch arguments for testing:

- `-UseInMemoryStore YES` keeps prompts in memory only.
- `-SeedSampleData YES` adds a few sample prompts to an empty library.
- `-ForceAppearance dark` or `-ForceAppearance light` overrides the system appearance.

Prompts are stored in `~/Library/Containers/io.github.jlm0.Recall/Data/Library/Application Support/default.store`.
