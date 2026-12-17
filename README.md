# mouse-ptt-mac — Ultra-Lightweight Mouse 4 Push-to-Talk for macOS

> **Single-file Swift daemon (`<3 MB RAM`, `0% idle CPU`) that maps your mouse's Back side button (`Mouse 4`) to hold/release a Push-to-Talk hotkey (`Left Control + Left Option`) — built for Aqua Voice, Whisper dictation, and Discord without installing Logitech G Hub / Options+ / Razer Synapse.**

### Why
macOS lets browsers, IDEs, and DAWs hijack `Mouse 4` as *Navigate Back*, and many voice-dictation apps ignore raw mouse side buttons. Heavy vendor suites burn hundreds of megabytes of RAM just to bind one button.

`mouse-ptt-mac` hooks directly into `CGEventTap`:
- **Holds `Left Control + Left Option`** while `Mouse 4` (`buttonNumber == 3`) is pressed, and releases cleanly on mouse-up
- **Swallows `Mouse 4`** so Safari/Chrome, VS Code, and Logic Pro never jump backward while you talk
- **Auto-recovers** if macOS temporarily disables the event tap after sleep/timeout
- **Zero dependencies** — pure Swift (`Cocoa` + `ApplicationServices`), ~150 lines of code

### Quick Start
```bash
git clone https://github.com/Zerouone01/mouse-ptt-mac.git
cd mouse-ptt-mac
./build.sh
./mouse-ptt-mac
```
Grant **Accessibility** (and **Input Monitoring** if prompted) permission in:
`System Settings → Privacy & Security → Accessibility`

### Customizing Button or Hotkey
Edit `main.swift` and re-run `./build.sh`:
- **Mouse button** (line ~73): `guard btn == 3` (`2` = Middle, `3` = Back / MB4, `4` = Forward / MB5)
- **Hotkey** (`sendAquaHotkey`): currently `virtualKey: 59` (Left Control) + `virtualKey: 58` (Left Option)

### License
MIT
