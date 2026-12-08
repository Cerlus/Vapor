<p align="center"><img src="docs/banner.png" alt="Vapor: Windows Steam games on your Apple Silicon Mac. By ArchiusDev."></p>

Vapor is a small native macOS app (SwiftUI) that runs the **Windows version of Steam** through a free,
CrossOver-based Wine engine and gives you a clean launcher: one click to start Steam, your installed
Windows games with their art, and a Play button for each.

Vapor doesn't emulate anything itself. It drives a [Sikarugir](https://github.com/Sikarugir-App/Sikarugir)
wrapper (free, open source, built from CodeWeavers' open CrossOver Wine sources) and Apple's D3DMetal
for graphics. Vapor is the launcher on top.

> Not affiliated with Valve, CodeWeavers, Apple or the Sikarugir project. No Steam or game files are included.

<p align="center"><img src="docs/screenshots.png" alt="Vapor library and settings"></p>

## What works / what doesn't

- ✅ Windows Steam login, store and library; one-click Launch and Play
- ✅ Many DirectX 11 games (tested on an M3 MacBook Pro)
- ⚙️ Graphics translator per your games: **D3DMetal**, **DXMT** or **DXVK** (Settings)
- ❌ Games with kernel anti-cheat (most competitive multiplayer)
- ⚠️ Some games need tweaks — see [Troubleshooting](#troubleshooting)

## Requirements

- Apple Silicon Mac, macOS 14 or later (Rosetta 2 is installed automatically)
- Xcode or the Xcode Command Line Tools (`xcode-select --install`)
- [Homebrew](https://brew.sh)
- ~10 GB free for Steam, plus space for your games

## Setup (about 15 minutes)

**1. Install Sikarugir**

```bash
brew tap sikarugir-app/sikarugir
brew trust --cask sikarugir-app/sikarugir/sikarugir
brew install --cask sikarugir-app/sikarugir/sikarugir
```

**2. Create the engine wrapper** in *Sikarugir Creator*:
1. Click **+** and install the newest **WS12WineSikarugir…** engine.
2. Click **Update Wrapper**.
3. **Create New Blank Wrapper** — name it anything (e.g. `VaporEngine`). It's saved in `~/Applications/Sikarugir/`.

**3. Install Windows Steam into the wrapper**
1. Download `SteamSetup.exe` from [store.steampowered.com/about](https://store.steampowered.com/about/) (choose the Windows installer).
2. Open the wrapper's Configure window: `open ~/Applications/Sikarugir/VaporEngine.app/Contents/Configure.app`
3. **Install Software → Choose Setup Executable →** pick `SteamSetup.exe` and click through.

**4. Build and run Vapor**

```bash
git clone https://github.com/Cerlus/Vapor.git
cd Vapor
./run.sh
```

Vapor finds the wrapper automatically (header shows **CX engine**). Click **Launch Steam**, sign in,
install games, and they appear in Vapor's library.

Tip: right-click Vapor in the Dock → *Options → Keep in Dock*.

## Troubleshooting

- **Steam window is black** — you're on a stock WineHQ engine. Use the Sikarugir wrapper (Setup step 2).
- **Game crashes at start** — try another translator in **Settings → Graphics** (quit Steam fully first).
- **Unity 6 game aborts inside `AppUINativePlugin.dll`** — that plugin calls a Windows API Wine doesn't
  support yet. Renaming `<Game>_Data/Plugins/x86_64/AppUINativePlugin.dll` (e.g. add `.disabled`) lets
  some games run. Steam's *Verify integrity of game files* undoes it.
- **Nothing happens on Launch/Play** — click **Stop Steam**, wait a few seconds, launch again, and press Play
  once after the library has loaded.
- Copy the **Log** (bottom of the window) when asking for help.

## How it works

<p align="center"><img src="docs/how-it-works.png" alt="How Vapor works"></p>

| Piece | Role |
|---|---|
| Vapor (this repo) | SwiftUI launcher: library, Launch/Play/Stop, settings |
| Sikarugir wrapper | Runs Wine with the right environment; Vapor sets its program and options, then opens it |
| Wine (CrossOver sources) | Runs the Windows Steam client and games |
| D3DMetal / DXMT / DXVK | Translate DirectX to Metal |

Vapor also works with a plain WineHQ build (`./install-wine.sh`), but Steam's window renders black on current
upstream Wine, so the Sikarugir engine is recommended.

## Credits

Built by **ArchiusDev**, with help from Claude.
Thanks to the [Wine](https://www.winehq.org) project, [CodeWeavers](https://www.codeweavers.com),
[Sikarugir](https://github.com/Sikarugir-App/Sikarugir), [Gcenx](https://github.com/Gcenx),
the DXMT and DXVK projects, and Apple's Game Porting Toolkit.

## License

MIT — see [LICENSE](LICENSE). Use it, fork it, improve it.
