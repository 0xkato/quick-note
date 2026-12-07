# Quick Note

A small native macOS notepad that starts in the menu bar. Tap **F19** once to show the pad and again to hide it. You can also dismiss it with Escape or by clicking back into the app you were using. Use **Command–F** to search within the note.

On a ZSA Voyager, open your layout in Oryx, select the spare key, and assign **F19** to **When tapped** with no modifiers. Compile the layout and flash it to the keyboard.

The pad remembers its position and size. Your text autosaves locally to `~/Library/Application Support/Quick Note/Note.txt`. Clicking the menu-bar pencil once shows the pad, and clicking it again hides it. Right-click the pencil to quit the app.

## Build and run

On macOS 13 or later with the Swift 5.9+ toolchain, run `make run`. The standalone app is at `build/Quick Note.app`. Run `make test` for the Swift tests.
