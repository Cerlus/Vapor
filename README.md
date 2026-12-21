<p align="center"><img src="docs/banner.png" alt="Vapor: Windows Steam games on your Apple Silicon Mac. By ArchiusDev."></p>

Vapor is a small native macOS app (SwiftUI) that runs the **Windows version of Steam** through a free,
CrossOver-based Wine engine and gives you a clean launcher: one click to start Steam, your installed
Windows games with their art, and a Play button for each. Since 0.3 it can also bring in your
**Epic Games** library (no Epic launcher needed).

Vapor doesn't emulate anything itself. It drives a [Sikarugir](https://github.com/Sikarugir-App/Sikarugir)
wrapper (free, open source, built from CodeWeavers' open CrossOver Wine sources) and Apple's D3DMetal
for graphics. Vapor is the launcher on top.

> Not affiliated with Valve, Epic Games, CodeWeavers, Apple, Legendary or the Sikarugir project. No Steam or game files are included.

<p align="center"><img src="docs/screenshots.png" alt="Vapor library with Steam and Epic games, and Settings"></p>

## What works / what doesn't

- ✅ Windows Steam login, store and library; one-click Launch and Play
- ✅ Epic Games: sign in, install and play Windows versions of your Epic games (new in 0.3)
- ✅ Many DirectX 11 games (tested on an M3 MacBook Pro)
- ⚙️ Graphics translator per your games: **D3DMetal**, **DXMT** or **DXVK** (Settings)
- ❌ Games with kernel anti-cheat (most competitive multiplayer, Fortnite included)
- ⚠️ Some games need tweaks — see [Troubleshooting](#troubleshooting)

## Requirements

- Apple Silicon Mac, macOS 14 or later (Rosetta 2 is installed automatically)
- Xcode or the Xcode Command Line Tools (`xcode-select --install`)
- [Homebrew](https://brew.sh)
- ~10 GB free for Steam, plus space for your games

## Setup

Vapor is built from source on your Mac (about a minute with `./run.sh`). There's no prebuilt download yet:
it isn't notarized by Apple, so macOS would block an app from the internet. Building it yourself avoids that.

Pick one of two ways to set up the engine and Steam. Both end in the same place.

| | **Option A: Guided** (new in 0.2) | **Option B: Manual** |
|---|---|---|
| How | Vapor shows a 4-step checklist with a button for each step | You run each step yourself |
| Terminal | Only to build Vapor | Homebrew commands + build |
| Steam install | Silent, one click | Through the wrapper's Configure window |
| Best for | Most people | Learning how it fits together, or if a button fails |

### Before either option

1. Install the Xcode Command Line Tools: `xcode-select --install`
2. Install [Homebrew](https://brew.sh) (its installer asks for your password).
3. Get and build Vapor:

```bash
git clone https://github.com/Cerlus/Vapor.git
cd Vapor
./run.sh
```

### Option A: Guided setup (recommended)

Vapor opens on a **setup checklist**. Each step ticks itself off when Vapor detects it, and nothing is
installed until you click.

1. **Homebrew** — already done above. Vapor checks for it.
2. **Sikarugir** — click **Install Sikarugir**. Vapor runs the same three Homebrew commands as Option B
   (`brew tap` / `brew trust --cask` / `brew install --cask sikarugir-app/sikarugir/sikarugir`) and shows the output in the Log.
3. **Engine wrapper** — click **Open Sikarugir Creator**, then: **+** → install the newest
   **WS12WineSikarugir…** engine → **Update Wrapper** → **Create New Blank Wrapper** (any name).
   This step stays in Sikarugir's own app on purpose: engine downloads are Sikarugir's job, and copying
   its internals would break whenever it updates. Vapor spots the new wrapper within a few seconds.
4. **Windows Steam** — click **Set Up Steam**. Vapor downloads Valve's official `SteamSetup.exe` and
   installs it silently inside your wrapper.

When all four are ticked, the checklist turns into your library. Click **Launch Steam**, sign in, and install games.

### Option B: Manual setup

**1. Install Sikarugir**

```bash
brew tap sikarugir-app/sikarugir
brew trust --cask sikarugir-app/sikarugir/sikarugir
brew install --cask sikarugir-app/sikarugir/sikarugir
```

**2. Create the engine wrapper** in *Sikarugir Creator*:
1. Click **+** and install the newest **WS12WineSikarugir…** engine.
2. Click **Update Wrapper**.
3. **Create New Blank Wrapper**, named anything (e.g. `VaporEngine`). It's saved in `~/Applications/Sikarugir/`.

**3. Install Windows Steam into the wrapper**
1. Download `SteamSetup.exe` from [store.steampowered.com/about](https://store.steampowered.com/about/) (the Windows installer).
2. Open the wrapper's Configure window: `open ~/Applications/Sikarugir/VaporEngine.app/Contents/Configure.app`
3. **Install Software → Choose Setup Executable →** pick `SteamSetup.exe` and click through.

**4. Open Vapor** (`./run.sh`). It finds the wrapper automatically (the header shows **CX engine**).

### Performance settings (both options)

Every time Vapor starts Steam it applies its tuned settings to your wrapper: Wine debug logging off,
msync on, MoltenVK fast math, and your chosen graphics translator. Turn on **Settings → Show FPS overlay**
to compare translators for a game.

Tip: right-click Vapor in the Dock → *Options → Keep in Dock*.

## Epic Games (optional)

Vapor doesn't run Epic's own launcher under Wine (its web-based UI is fragile there). Instead it uses
[Legendary](https://github.com/derrod/legendary), a free, open-source Epic client that runs natively on
your Mac. Only the game itself goes through the Wine engine, with the same graphics settings as your Steam games.

1. In your library, under **Epic Games**, click **Install Legendary** (runs `brew install pipx` and
   `pipx install legendary-gl`).
2. Click **Open sign-in page** and log in to Epic in your browser. The page then shows a short bit of text
   containing `"authorizationCode"`. Copy it (the code alone or the whole text), paste it into Vapor and
   click **Sign in**. Codes expire after a few minutes, so paste it right away. Vapor never sees your password.
3. Your owned games appear under **Not installed**. Click **Install** to download the Windows version into
   `C:\Epic Games` inside your wrapper, then **Play**.

### Tested games and settings

Tested on an M3 MacBook Pro with the D3DMetal translator:

| Game | Result | Settings that worked |
|---|---|---|
| Control | Plays well with ray tracing off; laggy and blurry with it on | Turn ray tracing **off** |
| Tiny Tina's Wonderlands | Low: just under 60 FPS · Medium: 30–40 · High: 17 · Ultra: 10 | Use **Low** or **Medium** |

Online play hasn't been tested yet.

If a game runs slowly, these are worth trying (general suggestions, not tested on the games above):

- Lower shadows and volumetric effects first, then resolution or render scale.
- Turn on the game's upscaler (such as FSR) if it has one.
- Plug in your MacBook and turn off Low Power Mode.
- Use **Settings → Show FPS overlay** to compare changes. It applies the next time a game starts.

Online games get a fresh Epic login token each launch, as the official launcher would pass. Sign out or
re-sync from **Settings → Epic Games**. To uninstall a game for now, run `legendary uninstall <name>` in Terminal.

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
| Legendary | Signs in to Epic, downloads Epic games and builds their launch command |
| Wine (CrossOver sources) | Runs the Windows Steam client and games |
| D3DMetal / DXMT / DXVK | Translate DirectX to Metal |

Vapor also works with a plain WineHQ build (`./install-wine.sh`), but Steam's window renders black on current
upstream Wine, so the Sikarugir engine is recommended.

## Credits

Built by **ArchiusDev**, with help from Claude.
Thanks to the [Wine](https://www.winehq.org) project, [CodeWeavers](https://www.codeweavers.com),
[Sikarugir](https://github.com/Sikarugir-App/Sikarugir), [Legendary](https://github.com/derrod/legendary), [Gcenx](https://github.com/Gcenx),
the DXMT and DXVK projects, and Apple's Game Porting Toolkit.

## Changelog

**0.3**
- Epic Games support through Legendary: one-click install, sign-in, library sync, install with progress, Play
- One library for both stores, with STEAM / EPIC badges on each game
- Tested with Control and Tiny Tina's Wonderlands

**0.2**
- Guided setup checklist: Homebrew → Sikarugir (one-click install) → engine wrapper → Steam (one-click silent install)
- FPS overlay toggle, performance settings applied on every launch
- About window with credits; usernames hidden from paths and logs
- Fixes for stale launchers and dropped Play clicks

**0.1**
- First release: library with art, Launch/Play/Stop, D3DMetal/DXMT/DXVK switch

## License

MIT — see [LICENSE](LICENSE). Use it, fork it, improve it.
