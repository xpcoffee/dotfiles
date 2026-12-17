# komorebi + whkd (Windows tiling window manager)

Windows-side half of a cross-OS tiling setup; the Linux half is omarchy's
default Hyprland, see [`../hypr/tiling-consistency.conf`](../hypr/tiling-consistency.conf).

**The two sides use different modifiers.** Linux uses Super; Windows uses Alt.
Windows reserves a number of `Win+<key>` combos below the level whkd's keyboard
hook can intercept — `Win+L` (lock workstation) is effectively uninterceptable,
and `Win+H` (voice typing) wins over whkd in practice — so a Super-keyed setup
here produces hotkeys that silently do the wrong thing. Alt is komorebi's own
default modifier and has no such conflicts.

The *layout* of the bindings is still the same on both sides (`hjkl` to focus,
`+Shift` to move, numbers for workspaces), so only the modifier finger changes
between machines.

## Setup

```powershell
.\install.ps1
```

Run from PowerShell on a fresh machine (no admin rights required). It clones
this repo if needed, installs komorebi and whkd via winget, points both at this
folder via the `KOMOREBI_CONFIG_HOME` and `WHKD_CONFIG_HOME` environment
variables, validates the config, starts everything, and registers autostart at
login. Re-running it is safe — see the script's own header comment for the full
step list.

This follows [komorebi's documented setup](https://lgug2z.github.io/komorebi/)
with one deviation: config is read from this repo rather than `$Env:USERPROFILE`.
That's done the supported way — by pointing the two `CONFIG_HOME` variables here
— so every `komorebic` subcommand resolves the same files and no symlinking is
needed. Updating any machine after an edit here is `git pull` followed by
`Alt+Ctrl+R` (or `komorebic reload-configuration`).

Useful commands:

| | |
|---|---|
| Validate config (do this after editing) | `komorebic check` |
| Start | `komorebic start --whkd` |
| Stop cleanly | `komorebic stop --whkd` |
| Reload after an edit | `komorebic reload-configuration` |

Stop with `komorebic stop` rather than killing the processes — komorebi removes
its own socket in `%LOCALAPPDATA%\komorebi` on a clean exit, and a hard kill can
leave one behind that blocks the next start.

### Prerequisites

komorebi's docs ask for long path support, which needs one admin command:

```powershell
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name 'LongPathsEnabled' -Value 1
```

`install.ps1` checks this and warns if it's missing, but won't set it (the rest
of the script deliberately needs no admin rights).

### Optional extras

PowerToys isn't installed by `install.ps1` — it's unrelated to komorebi and its
installer needs an elevation prompt. Install it separately if you want its
Keyboard Manager for the CapsLock→Esc remap:

```powershell
winget install --id Microsoft.PowerToys
```

`install.ps1` starts komorebi and whkd, but not `komorebi-bar`. Windows' own
taskbar already shows the clock, battery, network and media, so the only thing
the bar adds is the workspace and layout indicator, and that comes from
[komorebi-tray](https://github.com/starise/komorebi-tray) instead without
costing any tiling space (see "Workspace indicator" below). To run the bar
anyway, pass `--bar` to both commands:

```powershell
komorebic stop --whkd
komorebic start --whkd --bar
komorebic enable-autostart --whkd --bar
```

Turning the bar off again while komorebi keeps running leaves a gap where it
used to be. The bar reserves 50 pixels at the top and bottom of the work area
when it starts and does not release them when it exits, so clear the offset by
hand:

```powershell
komorebic monitor-work-area-offset 0 0 0 0 0
```

### Workspace indicator

`install.ps1` installs [komorebi-tray](https://github.com/starise/komorebi-tray)
into `%LOCALAPPDATA%\Programs\komorebi-tray` and starts it at login. Its tray
icon shows the focused workspace number, and a popup names the workspace on
each switch. Clicking the icon pauses komorebi; right-click for start, stop and
restart.

- Windows may put the icon in the hidden-icons menu (^) the first time. Drag it
  onto the taskbar once and it stays.
- It only has icons for workspaces 1-8, so workspace 9 doesn't get a number.
- It's an AutoHotkey app that always runs one hotkey "profile" from
  `profiles\`. `profiles\whkd.ahk` does nothing and is selected in
  `komorebi-tray.ini`, because hotkeys live in `whkdrc`. If that folder is ever
  empty, the tray copies in its own Alt bindings, which would fire alongside
  whkd's.
- If komorebi isn't running when the tray starts, the tray starts it with plain
  `komorebic start` (no whkd). The komorebi autostart shortcut starts whkd
  anyway, so this only matters if you remove that.
- To update: bump `$TrayVersion` and `$TraySha256` in `install.ps1` (the hash is
  on the GitHub release page), delete the install folder, re-run the script.

## Files

- `komorebi.json` — window manager config: 9 workspaces, borders/theme,
  per-workspace app routing (see below), and `ignore_rules` so game launchers
  (Steam, Epic, GOG Galaxy, Battle.net) aren't tiled and can go exclusive
  fullscreen. Add specific game `.exe` names here as you hit friction with
  individual titles.
- `whkdrc` — the hotkey bindings. See the table below.
- `komorebi.bar.json` — status bar config (widgets, fonts), themed to match
  `komorebi.json`. Generated by `komorebi-bar` on first run, then hand-editable.
  The bar itself is not started — see "Optional extras".
- `install.ps1` — one-shot setup/update script, see above.
- `komorebi-tray.ini`, `profiles/whkd.ahk` — komorebi-tray settings and its
  deliberately empty hotkey profile. See "Workspace indicator".
- `applications.json` — community-maintained per-app tiling tweaks, downloaded
  by `komorebic fetch-app-specific-configuration`. Generated, not hand-edited,
  and gitignored.
- `scripts/start-cluster-coding.ps1` — example "workspace cluster" launcher
  (opens editor + terminal + browser together). `komorebi.json`'s
  `initial_workspace_rules` route each app to the right workspace as it opens;
  duplicate this script per cluster you want.

## Workspace layout

Workspaces 1-4 have a theme, and the most-used apps are routed to them
automatically via `initial_workspace_rules` in `komorebi.json`. 5-9 are unassigned
scratch space.

| Workspace | Purpose | Auto-routed apps |
|---|---|---|
| 1 | Comms | WhatsApp, Teams, Discord, Slack, Outlook |
| 2 | Reading & research | Edge |
| 3 | Coding / technical | Windows Terminal, VS Code, Claude, Docker Desktop |
| 4 | Recreational | Spotify, Steam |

The same four themes exist on the Linux side, in
[`../hypr/tiling-consistency.conf`](../hypr/tiling-consistency.conf). The apps
differ per operating system, the numbers do not, so "comms is on 1" holds on
either machine. Change a theme here and change it there too.

These are `initial_workspace_rules`: a window is placed on its workspace when
it first opens, and after that you can move it anywhere with `Alt+Shift+N`.
Swap the key to `workspace_rules` if you want the strict version, which sends
a matching window back to its workspace every time komorebi sees it.

Matching is on executable name. To find the right one for a new app, focus its
window and run `komorebic visible-windows` — it prints the `exe`, `class` and
`title` komorebi sees. A few are not what you'd guess: WhatsApp is
`WhatsApp.Root.exe`, new Teams is `ms-teams.exe`, and Steam's actual window
belongs to `steamwebhelper.exe` rather than `steam.exe` (both are listed).
Outlook ships as two separate programs and which one opens depends on the
"new Outlook" toggle, so both `OUTLOOK.EXE` (classic) and `olk.exe` (new) are
listed. Docker Desktop's executable name contains a space, which is fine in a
JSON string but easy to mistype.

Claude is the exception: its rule also matches on title (`Claude`), so only the
main window is routed. Artifact windows are `claude.exe` too, and Claude
reopens them already minimized at startup. komorebi only removes a minimized
window from the workspace you're *on*, so an artifact routed to Coding while
you're elsewhere stays behind there as an empty ghost tile. Give any other app
whose secondary windows start minimized the same treatment.

## Gaming

Games often bind `Alt+<key>` themselves, and whkd's keyboard hook wins by
default, so the game never sees the keystroke.

**`Ctrl+Alt+P` toggles every hotkey off and on.** Press it before playing and
again afterwards. That's whkd's own `.pause` directive, and it's the thing to
reach for — `Alt+P` (`komorebic toggle-pause`) only stops komorebi *tiling*
windows; whkd carries on intercepting the keyboard regardless.

If you'd rather it be automatic for one specific game, whkd can decide per
focused application, which needs no mode to remember:

```
alt + h [
    Default       : komorebic focus left
    Cyberpunk2077 : Ignore
]
```

`Default` applies everywhere else and `Ignore` passes the key through to that
process (named as `Get-Process` shows it, with no `.exe`). The catch is that
this is per binding, not per app — covering a game properly means repeating the
block for every hotkey it might use, which is why `.pause` is the default
answer here and this is reserved for a game worth the effort.

## Gaming

Games often bind `Alt+<key>` themselves, and whkd's keyboard hook wins by
default, so the game never sees the keystroke.

**`Ctrl+Alt+P` toggles every hotkey off and on.** Press it before playing and
again afterwards. That's whkd's own `.pause` directive, and it's the thing to
reach for — `Alt+P` (`komorebic toggle-pause`) only stops komorebi *tiling*
windows; whkd carries on intercepting the keyboard regardless.

If you'd rather it be automatic for one specific game, whkd can decide per
focused application, which needs no mode to remember:

```
alt + h [
    Default       : komorebic focus left
    Cyberpunk2077 : Ignore
]
```

`Default` applies everywhere else and `Ignore` passes the key through to that
process (named as `Get-Process` shows it, with no `.exe`). The catch is that
this is per binding, not per app — covering a game properly means repeating the
block for every hotkey it might use, which is why `.pause` is the default
answer here and this is reserved for a game worth the effort.

## Keybindings

Modifier is `Alt` (the literal keyword `whkdrc` uses is `alt`).

| Action | Binding |
|---|---|
| Focus tile left/down/up/right | `Alt+h/j/k/l` |
| Move tile left/down/up/right | `Alt+Shift+h/j/k/l` |
| Grow tile on an edge | `Alt+Ctrl+h/j/k/l` |
| Shrink tile on an edge | `Alt+Ctrl+Shift+h/j/k/l` |
| Toggle to previously focused tile (e.g. terminal ↔ browser) | `` Alt+` `` |
| Promote tile to the main pane | `Alt+Shift+P` |
| Jump to workspace 1-9 | `Alt+1..9` |
| Send tile to workspace 1-9 | `Alt+Shift+1..9` |
| Previous / next workspace | `Alt+[` / `Alt+]` |
| Jump to former (last-focused) workspace | ``Alt+Shift+` `` |
| Toggle fullscreen/monocle | `Alt+F` |
| Toggle floating | `Alt+T` |
| Minimize | `Alt+M` |
| Close window | `Alt+Q` |
| Flip layout horizontally / vertically | `Alt+X` / `Alt+Y` |
| Retile | `Alt+Shift+R` |
| Reload configuration | `Alt+Ctrl+R` |
| On-screen shortcut overlay | `Alt+I` |
| Pause tiling (komorebi stops managing windows) | `Alt+P` |
| **Pause all hotkeys** (gaming escape hatch) | `Ctrl+Alt+P` |

`Alt+I` brings up komorebi's own overlay, so this table isn't something you need
to keep open.

### Known caveats

- **Don't move this back to the Win key.** `Win+L` (lock) and `Win+H` (voice
  typing) are handled below the level whkd's keyboard hook can intercept, so
  they can't be rebound — they just silently do the Windows thing instead of
  the komorebi thing. That's why the modifier is Alt.
- **`Alt+Tab` and `Alt+F4` are deliberately left alone** so Windows' window
  switcher and close shortcut keep working. Workspace cycling uses `Alt+[` /
  `Alt+]` instead of `Alt+Tab` for this reason.
- **No arrow-key duplicates for focus/move.** `Alt+Left`/`Alt+Right` are
  Back/Forward in browsers and File Explorer, and binding them here would
  swallow those everywhere. `hjkl` only.
- Alt is a menu-mnemonic key in Windows apps, so bindings like `Alt+F` shadow
  the File menu in apps that have one. Menus are still reachable by mouse, or
  by tapping and releasing Alt.
- komorebi has a known issue where a window in native fullscreen can minimize
  if you switch away from its workspace and back
  ([LGUG2Z/komorebi#1191](https://github.com/LGUG2Z/komorebi/issues/1191)).
  Staying on a game's workspace while playing avoids it.
- Some windows don't get tiled automatically. Three different causes, worth
  telling apart before reaching for config:
  - **Elevated apps (Task Manager)** can't be managed by an unelevated komorebi
    at all — Windows blocks cross-integrity-level window manipulation. Nothing
    to fix short of running komorebi elevated.
  - **Steam chat and popups** are ignored on purpose by the community
    `applications.json`, which ignores every `steamwebhelper.exe` window whose
    title isn't exactly `Steam`. Override with a `manage_rules` entry if you
    want them tiled, at the cost of Steam's transient popups tiling too.
  - **Everything else**: first re-run `komorebic fetch-app-specific-configuration`,
    since the community list may have caught up (it now covers `claude.exe`).
    Only then add a `manage_rules` entry, and match on `exe` **and** `class`:
    an `exe`-only rule also tiles the app's invisible helper windows (IME,
    tooltips), which shows up as an empty "ghost" tile. To find the
    right identifier, focus the window and run `komorebic manage` — if it snaps
    into place, `komorebic visible-windows` will show you its exact `exe`,
    `class` and `title`. Note `komorebic manage` only lasts for that window's
    lifetime, and `manage_rules` are applied on window events rather than
    retroactively, so test by reopening the app.
- `cycle-focus previous` (the previous-tile toggle) cycles by internal order,
  not strictly "most recently focused" — a clean toggle with exactly two
  tiles in a workspace, but may need `focus-last-workspace` instead with
  three or more.
