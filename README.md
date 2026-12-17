# Storage Widget

A tiny macOS app that shows your disk usage as a bar in the menu bar, right next to the notch (camera).

```
mac  ▬▬▬▬▬▬▬▬────  44%
```

- Bar turns **green → orange (75%) → red (90%)**
- Hover for details (free / used / total), updates every 30 s
- Drag the right edge to make the bar longer or shorter (remembered)
- Right-click: Refresh · Open Storage Settings · Launch at Login · Quit
- Works on Apple Silicon and Intel, macOS 13 Ventura or later
- On Macs without a notch it sits just right of the top-centre of the menu bar

## Install

1. Download `StorageWidget-x.y.dmg` from [Releases](../../releases).
2. Open it and drag **Storage Widget** into **Applications**.
3. The app isn't notarized by Apple, so the first launch is blocked. Either:
   - open **System Settings › Privacy & Security** and click **Open Anyway** after the first attempt, or
   - run once in Terminal:
     ```bash
     xattr -dr com.apple.quarantine "/Applications/Storage Widget.app"
     ```
4. Right-click the bar and enable **Launch at Login** if you want it to start automatically.

## Build from source

Requires Xcode or the Command Line Tools (`xcode-select --install`).

```bash
./build.sh
```

Outputs `build/Storage Widget.app` and `build/StorageWidget-1.0.dmg`.

## Files

| File | What it is |
| --- | --- |
| `StorageWidget.swift` | The whole app (SwiftUI + AppKit) |
| `MakeIcon.swift` | Draws the app icon |
| `build.sh` | Builds a universal app, icon, and DMG |
