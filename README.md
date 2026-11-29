# WindowsDoProgram

[Русский](README.ru.md) | **English**

A post-install setup script for Windows 10/11. Everything it does is described in a single `config.json`: edit it once, then after every clean install run `Run.bat` and get the same configured system — apps, privacy, Explorer, cursors, theme.

## Features

- **Apps** — by category (AI, games, bypass/VPN, creative, system…): winget, latest GitHub release, direct link, silent exe/msi install from disk.
- **Two languages** — the menu runs in English or Russian and switches right in the menu.
- **Privacy** — telemetry, advertising ID, activity history, Cortana, Bing in Start, Copilot, Recall.
- **Debloat** — remove built-in apps (Xbox, Bing, Teams, Clipchamp, Solitaire, …; they come back from Microsoft Store). OneDrive (completely: folders, registry, tasks; Desktop and Documents move back out of OneDrive) and Microsoft Edge optional (Edge is removed only if another browser is installed; WebView2 stays).
- **Explorer & taskbar** — file extensions, hidden files, classic context menu, compact view, navigation pane, widgets, search, seconds in clock, Start "Recommended".
- **Appearance** — cursor scheme and a third-party `.msstyles` theme (with UltraUXThemePatcher).
- **System** — power plan, display/sleep timeouts, long paths, clipboard history, Sticky Keys, developer mode, time zone.
- **Pick what you want** — every module opens a checklist: tick only what you need and run.
- **Safe** — restore point before changes, DryRun mode, a log for every run.

## Layout

```
WindowsDoProgram\
├─ Run.bat            double-click to start (asks for admin rights itself)
├─ Setup.ps1          main script: menu, config loading, module runner
├─ config.json        ALL settings — edit this file
├─ modules\
│   ├─ Common.ps1     shared helpers: log, registry, services, dry-run
│   ├─ Lang.ps1       UI language: strings in Russian and English
│   ├─ Menu.ps1       console UI: menu and checklists
│   ├─ Apps.ps1       install apps by category
│   ├─ Privacy.ps1    telemetry, ads, Cortana, Copilot, Recall
│   ├─ Debloat.ps1    remove built-in apps, OneDrive, Edge
│   ├─ Explorer.ps1   Explorer, taskbar, dark theme, Start menu
│   ├─ Theme.ps1      cursors and theme from resources
│   └─ System.ps1     power plan, sleep, long paths, clipboard, etc.
├─ resources\         things installed from disk rather than winget (see resources\README.md)
│   ├─ installers\        exe/msi — installed silently by the apps module
│   ├─ cursors\           cursor schemes (dark / light)
│   ├─ themes\EJECT\      EJECT theme + UltraUXThemePatcher + Themes Fix.reg
│   └─ scripts\           bat files for manual use
└─ logs\              a log for every run
```

## Quick start

1. Copy the folder to a USB stick or cloud storage so it survives reinstalls.
2. After installing Windows, double-click `Run.bat`. A menu appears, driven by the arrow keys:

```
  WindowsDoProgram — Windows post-install setup

    [x] Install apps                              0 of 60
    [x] Privacy and telemetry                     12 of 13
    [x] Remove built-in apps                      25 of 32
    [x] Explorer, taskbar, appearance             12 of 24
    [x] Looks: cursors and EJECT theme            0 of 2
    [x] System: power and settings                4 of 12

       Language / Язык:  < English >
    [ ] Dry run — change nothing, only show what would happen

    >> Start selected (4 sections)
       Save selection                            not saved
       Update all apps (winget)
       Backup and restore
       Network diagnostics — ping and spikes
       Exit

  ↑↓ move   Space on/off   Enter open / run   Esc exit
```

The menu has six sections: Install apps, Privacy and telemetry, Remove built-in apps, Explorer, taskbar, appearance, Looks: cursors and EJECT theme, and System: power and settings.

- **↑↓** — move to a line; a hint for it appears at the bottom.
- At startup the sections are on, but **nothing inside is ticked**. You tick only what you need. The exceptions are Privacy and telemetry, Remove built-in apps and Explorer: their Recommended group (safe settings; ads, discontinued services, things with a replacement; Explorer and taskbar conveniences) starts ticked. The Optional group (location; Xbox, Phone Link, new Outlook, Camera, Sound Recorder, OneDrive, Edge; Explorer and taskbar looks, a matter of taste) you tick yourself — each item's hint says what breaks without it. To have the menu open with the ticks from `config.json` instead, set `"menuPreselect": true` there.
- **Enter** on a section opens it so you can tick items (see below).
- **Space** on a section turns it on or off; the ticks inside stay as they are. A section with nothing ticked is skipped and not counted in "Start selected".
- **Language / Язык** — Space, Enter or **←→** switch the menu between English and Russian. The starting language comes from `"language"` in `config.json` (`"auto"` follows Windows).
- **Dry run** — the script walks through every step but changes nothing; it only logs what it would do (marked `[DRY]`). Handy for checking your selection.
- **Start selected** — shows what will run, then runs it after Enter. The report goes to the `logs` folder; its path is printed at the end.

### Picking apps

Apps are grouped into categories. The first time you open it nothing is ticked (unless `config.json` has `"menuPreselect": true`). **A** ticks every app at once:

```
  Install apps  →  D:\Programs\<app>   Selected: 58 of 59
── AI                           ── Bypass / VPN                ── System
  [x] Bionic                      [x] Cloudflare WARP            [x] MiniBin
  [x] Claude                      [x] AmneziaVPN                 [x] PowerToys
  [x] ChatGPT                     [x] Happ                       [x] Notepad++
  [x] Codex CLI                   [x] zapret-discord-youtube     [x] Ocypus Digital

── Games                        ── Creative                    ── Monitoring & testing
  [x] Steam                       [x] OBS Studio                 [x] HWiNFO
  [x] Epic Games Launcher         [x] CapCut                     [x] CrystalDiskInfo

  winget: Anthropic.Claude
  ↑↓←→ move   Space on/off   A all   N none   I invert   Enter/Esc done
```

- **Space** toggles an app. **A** / **N** / **I** — all, none, invert.
- If the list doesn't fit the window's height, it is laid out in several columns across the window. **↑↓** walk the list in order, **←→** jump to the next column, **PgUp/PgDn** page through columns when not all of them fit (the bottom right then says "more on the right →"). The bigger the window, the more columns: full screen usually shows the whole list.
- The hint at the bottom shows where the app comes from (winget, GitHub, a link, disk) and its note.
- **Enter** or **Esc** returns to the menu and keeps your ticks. If nothing is ticked, the section is turned off. The selection applies to this run only; `config.json` is not changed.

### Save selection

Once you have ticked what you need in every section, pick **Save selection** in the main menu and press Enter. The ticks (and the apps folder) go to `selection.json` next to the script, and next time the menu opens with them. `config.json` is not changed. **Delete** on this item forgets the saved selection. Apps added to `config.json` after saving appear unticked. Runs without the menu (`-All`, `-Modules`) do not use the saved selection.

### Update all apps

**Update all apps (winget)** shows what has updates and, after `Y`, updates everything at once (`winget upgrade --all`). In a dry run it only lists them.

### Backup and restore

**Backup and restore**:

- **[B] Back up** — before reinstalling. Saves to another drive (by default the non-system drive with the most free space, folder `WDP-Backup`; drive C: will not do — the reinstall wipes it):
  - **drivers** (`Export-WindowsDriver`) — hardware works after the reinstall without internet. Third-party drivers are split by kind — network, Bluetooth, audio, chipset, USB and input, storage, NVIDIA graphics, AMD graphics, virtual adapters (VPN, VMware), other; each kind shows its devices, driver count and size. Graphics and virtual adapters are off by default: a fresh graphics driver is easier from NVIDIA App or AMD Software, and VPN apps and VMware install their drivers themselves. For AMD only video, HDMI audio and Adrenalin components count as graphics — AMD chipset drivers go to Chipset. Restore offers the same kinds;
  - **Wi-Fi profiles with passwords** (passwords are stored as plain text);
  - **app settings** — OBS (scenes, profiles), Windhawk (mods and their settings, with its registry key), Telegram (sign-in without a code), PowerToys, Notepad++;
  - **game saves** from `Saved Games`, `Documents\My Games` and `AppData\LocalLow` — without caches and service folders.

  Before copying it shows a list with sizes — untick what you don't need. It offers to close open apps.
- **[R] Restore** — after reinstalling and installing your apps. Finds backups on every drive (USB sticks included), offers the newest and puts back what you tick: Wi-Fi, drivers (`pnputil`, then reboot), app settings, saves.

What to back up is in the `backup` section of `config.json`: app folders (with `%APPDATA%`, `%LOCALAPPDATA%`, `%ProgramData%`, `{documents}` and `{programs}` — the apps folder from `installRoot`), which subfolders and files to skip, registry keys and save folders.

### Summary at the end

After the sections run, a short summary comes at the bottom: per section — how much was done, warnings and errors, then the errors themselves (up to 15 lines) and whether a reboot is needed. The full log is still in `logs`.

### Network diagnostics

The **Network diagnostics — ping and spikes** item in the main menu (or `.\Setup.ps1 -NetCheck`) finds what makes ping jump. It works in three steps:

1. **Diagnostics — changes nothing.** Pings the router and the internet (`8.8.8.8`) for a minute, times DNS and, if you agree, measures ping under load (downloads a test file for ~15 seconds to reveal bufferbloat). Then it says where the problem is — at home (Wi-Fi, network card, router) or further out (ISP, VPN) — and lists likely causes: VPN, Wi-Fi and weak signal, Wi-Fi and network card power saving (Green Ethernet, EEE), roaming, torrents and background traffic, update sharing, non-default TCP settings, slow DNS.
2. **Fixes one by one.** For each cause that can be fixed from the PC it shows what it will do and waits: `Y` apply, `N` skip, `Q` stop. The rest is advice (a cable instead of Wi-Fi, QoS on the router).
3. **The "after" test** and a before/after table: green is better, red is worse.

If a VPN is on, the script asks you to turn it off for the test: many VPNs answer pings themselves, so the internet test through them is not real. Every applied fix is saved to `logs\network_undo_*.json` — the next time you run the diagnostics you can undo them with `U`. Each run's report goes to `logs\network_*.txt`. Test length and the ping address are set in the `netcheck` section of `config.json`.

### Without the menu, from PowerShell

```powershell
.\Setup.ps1 -All                       # everything per config
.\Setup.ps1 -Modules apps,privacy,system   # selected modules only (apps, privacy, debloat, explorer, theme, system)
.\Setup.ps1 -All -DryRun               # show what would happen, change nothing
.\Setup.ps1 -All -NoRestorePoint       # skip the restore point
.\Setup.ps1 -ConfigPath D:\my.json     # another config
.\Setup.ps1 -Lang en                   # language: auto, ru or en
.\Setup.ps1 -NetCheck                  # network diagnostics only
```

Modules: only `apps` for now.

## Configuring config.json

- Lines starting with `//`, and the rest of a line after `//`, are comments.
- `true` — apply, `false` — skip. Every module has its own `"enabled"`.
- A trailing comma after the last list item is fine.
- `"language": "auto"` — menu language: `"auto"` (follow Windows), `"ru"` or `"en"`.

### Apps by category

Apps live in `apps.categories`. A category has a name in both languages and a list of apps:

```json
"categories": [
  { "name": { "ru": "Игры", "en": "Games" },
    "apps": [
      { "name": "Steam",   "winget": "Valve.Steam" },
      { "name": "Discord", "winget": "Discord.Discord", "enabled": false }
    ] }
]
```

Current categories:

| Category | Apps |
|---|---|
| AI | Bionic, Claude, ChatGPT, Codex CLI, DSH Desktop (DeepSeek Harness), Antigravity |
| Games | Steam, Epic Games Launcher, Rockstar Games Launcher, EA app, Ubisoft Connect, Discord, qBittorrent |
| Game runtimes | Visual C++ 2015+ (x64, x86), DirectX 9-11, .NET Desktop Runtime 8 and 10, XNA Framework 4.0 (off by default) |
| Bypass / VPN | Cloudflare WARP, AmneziaVPN, Happ, zapret-discord-youtube |
| Creative | OBS Studio, CapCut, ArtCraft, VLC |
| Study | Obsidian |
| Drivers | NVIDIA App, GIGABYTE Control Center, Snappy Driver Installer Origin |
| Development | Android Studio, Git, VS Code, PowerShell 7, Docker Desktop, Python 3.14, JDK 25 (Eclipse Temurin) |
| System | MiniBin, PowerToys, Notepad++, Ocypus Digital |
| Monitoring & testing | HWiNFO, CrystalDiskInfo, OCCT, MSI Afterburner |
| Archivers | WinRAR, 7-Zip |
| System customization | Windhawk, Everything, TranslucentTB, WinDynamicDesktop |
| Passwords | KeePassXC |
| Messengers | Telegram, Mattermost |
| Browsers | Firefox, Google Chrome, Opera, Opera GX, Yandex Browser |

Each app has a `"name"` and exactly one source:

| Source | Example | What it does |
|---|---|---|
| `winget` | `"winget": "Valve.Steam"` | installs a winget package |
| `github` | `"github": { "repo": "Flowseal/zapret-discord-youtube", "asset": "*.rar", "dest": "{desktop}" }` | downloads a file from the latest release |
| `download` | `"download": { "url": "https://...zip", "dest": "{root}", "folder": "Ocypus Digital" }` | downloads a file from a direct link |
| `local` | `"local": { "path": "resources\\installers\\MiniBin-6.1.1.1-Setup.exe", "args": "/S", "detect": "MiniBin" }` | runs an installer from disk silently |
| `manual` | `"manual": "https://example.com/download"` | only shows the link and opens it in the browser |

Optional fields:

- `"enabled": false` — the app is listed but not ticked by default.
- `"note"` — a hint, as a string or `{ "ru": "...", "en": "..." }`. Shown in the menu and after install.
- Category names, `note` and even the winget ID can be given in both languages. That is how Firefox installs as Russian (`Mozilla.Firefox.ru`) or English (`Mozilla.Firefox`) depending on the menu language.

Install order: all winget apps first (including WinRAR, needed for `.rar`), then GitHub and link downloads, then installers from disk, and manual steps last. Apps that are already installed are skipped.

Find a winget package ID:

```powershell
winget search "chrome"
```

A winget app can also have `"args"` (extra switches), `"folder"`, `"location"` or `"noLocation"` (see below).

### Install folder (off the system drive)

```json
"installRoot": [ "D:\\Programs", "auto" ],
"askInstallRoot": true
```

Every app goes into its own subfolder: `D:\Programs\Firefox`, `D:\Programs\Steam`, `D:\Programs\OBS Studio` (folder name = app name without parentheses).

**When you open the Install apps section, the script first asks which drive to install to**, and only then shows the app list. If you never open the section, the question comes after Start, before anything is installed. Pick with the arrow keys:

```
  Where should apps be installed?

    D:\Programs        drive D: «Data», 500 of 931 GB free   (recommended)
    E:\Programs        drive E: «Games», 200 of 466 GB free
    C:\Program Files   drive C:, standard Windows folder
    C:\Programs        drive C:, 120 of 476 GB free, system

    Custom path...
```

- The script finds every local drive, including the system one. Each drive offers `<drive>\Programs`, with every app in its own folder inside.
- `C:\Program Files` means "as usual": each installer uses its own default folder.
- "Custom path..." lets you type any folder, e.g. `E:\Soft`.
- The cursor starts on the `installRoot` option from the config, and on your previous choice when reopened. **Esc** goes back to the menu.
- The chosen folder is shown next to the section in the main menu and on the confirmation screen.

- `installRoot` — options in order; the first whose drive exists wins: a specific path, `"auto"` (the non-system drive with the most free space, `Programs` folder on it) or `"%SystemDrive%\\Programs"` (a separate folder on the system drive). Empty list `[]` — defaults.
- In `-All` / `-Modules` mode there are no questions: the first matching option is used, or defaults if none match.
- The folder is passed to winget as `--location`. Installers that cannot choose a folder (Discord, CapCut, msix packages such as TranslucentTB and ChatGPT) silently install where they always do; the log tells you where each app actually landed.
- A winget app can set `"folder": "Games\\Steam"` (inside `installRoot`), `"location": "E:\\Steam"` (any path) or `"noLocation": true` (leave the folder alone).
- Portable winget packages (such as Codex CLI) go to `installRoot\_portable` (the script writes this into winget settings).

### Downloads: GitHub and direct links

`github` downloads a file from a repository's latest release; `download` uses a direct link. This is how [zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube) (a `.rar` on the desktop, unpacked into `zapret-discord-youtube-<version>`) and Ocypus Digital (a zip into `<apps folder>\Ocypus Digital`) are set up.

- `asset` (`github` only) — file mask in the release: `*.rar`, `*.zip`, `*x64*.exe`.
- `dest` — where to put it: `{desktop}` (the desktop, even if redirected to OneDrive), `{downloads}`, `{root}` (the chosen apps folder) or any path.
- `folder` — the unpack folder name inside `dest`. Without it, the archive name without extension is used (GitHub releases include the version there).
- `extract` — unpack it. `.zip` is unpacked by PowerShell; `.rar`/`.7z`/`.tar.gz` by WinRAR, 7-Zip or Windows' built-in `tar.exe`, whichever works first.
- `keepArchive: false` — the archive is deleted after a successful unpack. If unpacking fails, the archive stays.
- If the folder already exists, it is skipped. A new GitHub release downloads next to the old one.
- `run` — run an installer after downloading: `true` runs the downloaded file itself; a mask such as `"*Setup*.exe"` picks a file in the unpacked folder. Without `args` the installer opens its normal window and the script waits until you finish. NVIDIA App and GIGABYTE Control Center (not in winget) are installed this way.
- `detect` — how to tell the app is already installed (same as for installers from disk). If found, nothing is downloaded. For NVIDIA App it is a file path: on Russian Windows the app is listed as «Приложение NVIDIA», so a name match would fail.
- `cleanup: true` — delete the downloaded installer after a successful install.
- The NVIDIA App and GIGABYTE Control Center links contain a version number. The old link keeps working, but for a newer version you need to replace it in `config.json` (the comment there says where to get it).
- Antivirus software may flag the WinDivert driver inside zapret. If files disappear after unpacking, add the folder to Defender exclusions yourself; the script does not add exclusions.

### Installers from disk

`local` — exe/msi from `resources\installers`, installed silently:

```json
{ "name": "MiniBin",
  "local": { "path": "resources\\installers\\MiniBin-6.1.1.1-Setup.exe", "args": "/S /D={root}\\MiniBin", "detect": "MiniBin" } }
```

- `args` — silent switches: NSIS `/S`, Inno Setup `/VERYSILENT /NORESTART`; for msi the script adds `/qn` itself.
- `{root}` in `args` is replaced by the apps folder: NSIS `/D={root}\\App` (always last, no quotes), Inno Setup `/DIR={root}\\App`. If no folder is chosen, such arguments are dropped.
- `detect` — part of the name in "Apps & features", or a file path (`%ProgramFiles(x86)%\...`). If found, the app is skipped.
- Without `args` the installer opens its normal window and the script waits until you finish.

### Manual

`manual` — a link to something you install by hand. At the end the module prints these apps and, if `openManualLinks: true`, opens the links in the browser.

### Removing built-in apps

See what is installed:

```powershell
Get-AppxPackage | Select-Object Name | Sort-Object Name
```

Add the name to `debloat.apps`. Wildcards are supported, e.g. `"*Xbox*"`. Removing the Xbox packages breaks sign-in for Microsoft Store games that need an Xbox account — if you play those, remove them from the list.

### Cursors and theme (theme module)

```json
"theme": {
  "enabled": true,
  "cursors": "dark",                    // "dark" | "light" | "" — a folder in resources\cursors
  "cursorsFolder": "resources\\cursors",
  "eject": { "enabled": true, "folder": "resources\\themes\\EJECT",
             "patchUxTheme": true, "themesFix": true, "themesService": true, "apply": true }
}
```

- **Cursors** are copied to `C:\Windows\Cursors\<scheme>`, the scheme is written to the registry and applied immediately (same as right-click → Install on `Install.inf`).
- **Theme** is a third-party `.msstyles`; Windows refuses it without a patch. The script silently installs `UltraUXThemePatcher.exe`, copies the theme to `C:\Windows\Resources\Themes`, applies `Themes Fix.reg` (so the theme does not touch icons, cursors or wallpaper) and enables the Themes service.
- If the patcher was just installed, **a reboot is required**; the theme is applied automatically at next logon. If the patcher was already present, the theme is applied right away.
- UltraUXThemePatcher modifies system files; a major Windows update may undo the patch — just run the `theme` module again.

### Explorer

Keys in the `explorer` section match the checklist items. Everything "Apply All" did in `resources\scripts\Explorer config.bat` is here: `compactView`, `hideStatusBar`, `hideHomeInNavPane`, `hideGalleryInNavPane`, `hideNetworkInNavPane`, `showRecycleBinInNavPane`, `hideDesktopRecycleBin`, `hideRecentFilesInExplorer`, `classicContextMenu`, `openExplorerToThisPC`.

## Safety

- A restore point is created before changes (disable with `createRestorePoint: false` or `-NoRestorePoint`).
- `-DryRun` prints every action tagged `[DRY]` without touching the system.
- The script does not disable Defender, UAC or Windows Update. From the internet it installs only what winget provides; from disk only files in `resources`.
- Removed built-in apps can be reinstalled from Microsoft Store.
- Every run writes a log to `logs\`.

## Troubleshooting

**Every app fails with code `-1978335138` (0x8A15005E) after a couple of seconds.** That is `PINNED_CERTIFICATE_MISMATCH` from winget's **msstore** source: a fresh Windows ships an old App Installer whose pinned Store certificate no longer matches. winget opens all sources at once, so every install dies. By default the script uses only the `winget` source (`apps.source` in the config), which avoids the problem. If it still shows up, either:

```powershell
winget source remove msstore            # drop the problematic source
```

or update "App Installer" from Microsoft Store, which refreshes the pinned certificate.

**`winget` not found.** Install "App Installer" from Microsoft Store, or download the `.msixbundle` from https://github.com/microsoft/winget-cli/releases and run it.

**PowerShell refuses to run the script after a ZIP download.** `Run.bat` works around this, but if needed, unblock the files:

```powershell
Get-ChildItem -Recurse | Unblock-File
```

**Need to see what went wrong.** The full log of every run is in `logs\`; winget's own logs are in `%LOCALAPPDATA%\Packages\Microsoft.DesktopAppInstaller_8wekyb3d8bbwe\LocalState\DiagOutputDir`.

## What applies after a reboot

Telemetry, power plan and most settings apply immediately. Theme, context menu and taskbar — after Explorer restarts (done automatically). Long paths, developer mode, verbose logon, UltraUXThemePatcher and the EJECT theme — after a reboot.

## Requirements

- Windows 10 / 11, PowerShell 5.1 (built in).
- winget ("App Installer" from Microsoft Store) — for the `apps` module.
- Administrator rights — `Run.bat` asks for them itself.

## License

[MIT](LICENSE). Third-party components in `resources` keep their own terms (see below).

## Third-party components in resources

- **W11 Cursors Concept** — [Jepri Creations](https://www.deviantart.com/jepricreations). Free to share with attribution.
- **UltraUXThemePatcher** — [Manuel Hoefs](https://mhoefs.eu/software_uxtheme.php). Free utility.
- **MiniBin** — [e-sushi](https://e-sushi.net/minibin/). Free tray recycle bin.
- **EJECT theme** — a third-party Windows 11 theme; the author is credited inside the theme.
