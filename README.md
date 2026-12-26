<p align="center">
  <img src="https://cdn.jsdelivr.net/gh/sztephen/Layer@7663fd020a44cac528b6e877a737ad6788e359fe/docs/icon.png" alt="Layer app icon" width="96">
</p>
<h1 align="center">Layer</h1>
<p align="center">One frosted note that lives on your Mac desktop.</p>
<p align="center">
  <a href="https://github.com/sztephen/Layer/archive/refs/heads/main.zip"><strong>Download source</strong></a> ·
  <a href="#get-started">Build instructions</a> ·
  <a href="LICENSE">Free for noncommercial use</a>
</p>

<p align="center">
  <img src="https://cdn.jsdelivr.net/gh/sztephen/Layer@7663fd020a44cac528b6e877a737ad6788e359fe/docs/screenshots/morning.png" width="49%" alt="Layer in light mode with a Sunday morning plan over a sunrise">
  <img src="https://cdn.jsdelivr.net/gh/sztephen/Layer@7663fd020a44cac528b6e877a737ad6788e359fe/docs/screenshots/night.png" width="49%" alt="Layer in dark mode with a night photography reminder over a moonlit ridge">
</p>

Click anywhere in the note and type. Layer saves each change on your Mac and remembers where you left the note, even after a restart.

## Get started

You’ll need macOS 13 or later and Apple’s Command Line Tools. If you need the tools, run `xcode-select --install` in Terminal.

```sh
git clone https://github.com/sztephen/Layer.git
cd Layer
./build.sh
open Layer.app
```

If you downloaded the ZIP, unzip it, open Terminal in the extracted folder, and run the last two commands.

To start Layer when you log in, quit it, move **Layer.app** to **Applications**, and open it there. Layer turns on **Open at Login** the first time it runs from Applications. Right-click the note to change this setting.

## Using Layer

- **Move the note** by dragging a margin or the blank space below your text. Drag toward an edge or corner to snap into place. Hold Option to place it freely.
- **Bring it forward** by clicking the layers icon in the menu bar. Right-click the note and choose **Keep on Top** to leave it above other windows.
- **Edit** with familiar Mac shortcuts. Press ⌘A to select everything, ⌘Z to undo, ⇧⌘Z to redo, and ⌘F to find text.
- **Hide the note** with ⌘W. Click the menu bar icon to bring it back, or press ⌘Q while editing to quit.

Layer normally sits behind your windows across desktop Spaces. It hides while Mission Control is open.

## Storage and privacy

Layer keeps one plain-text file at `~/Library/Application Support/Layer/Note.txt`. There’s no account or cloud sync. Clearing the note also clears the saved file. To undo a deletion, press ⌘Z before quitting.

<details>
<summary>Mission Control and testing</summary>

On macOS 27, Layer compares visible window IDs and checks window metadata when the list changes. It hides the note when it detects the Mission Control overview. This [detection method](https://github.com/ShubhamJ010/mission-control-shortcuts/blob/main/docs/MISSION_CONTROL.md) depends on system window layers that may change in future macOS versions. AppKit provides the default hide effect on earlier versions. Layer doesn’t capture your screen or monitor global keystrokes.

Run `./build.sh test` to check note storage, editing, layout, snapping, and window behavior. The build script creates a locally signed app for your Mac’s architecture.

</details>

## License

Layer is free to use, modify, and share for noncommercial purposes. Include the license and copyright notice with copies you share, and mark modified versions. Commercial use requires separate written permission. See the [Layer Noncommercial License 1.0](LICENSE) for the full terms.
