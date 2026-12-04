# Development notes

How the shell is put together, for anyone changing it. Using it is in the
[README](../README.md).

## Theming outside the shell

With `bin/scheme` on `PATH`, changing paper/ink or the accent runs
`scheme set --name lab`, which renders the same look for foot (always ink,
the accent on cursor and selection), GTK 3/4 and libadwaita apps, Qt through
qt6ct, hyprlock and Hyprland's window borders (`border` / `borderInactive`
in `hypr/scheme/current.lua`). Without it the shell itself is unaffected.

## Layout

- `shell.qml` — root; one `Variants` over `Quickshell.screens`, so every
  window lives under it and follows monitor hotplug. Singletons with side
  effects are touched once in `Component.onCompleted` so they instantiate.
- `config/Config.qml` — appearance constants plus `config.json`, hot-loaded
  through a `JsonAdapter` (any key may be omitted; defaults live on the
  adapter); `Config.setValue(section, key, value)` writes one key back.
  `config/Tokens.qml` is the lab design system: paper/ink colours, the
  accent presets, the three type presets, motion curves (`Tokens.ease`, no
  overshoot) and `Tokens.ms()` (scaled by `animation.scale`).
  `config/Theme.qml` turns `appearance.style` into the older component tokens;
  in `lab` they map onto `Tokens` (and `Colours.labRole()` maps the M3 roles),
  so popouts built on `components/Surface.qml` follow the same look.
- `ui/` — the lab parts: `Txt`, `Lbl` (mono uppercase label; set `size`),
  `Tag`, `Icon`, `Hairline`, `Corners`, `Hazard`, `Level` (segmented level),
  `Btn`, `Check`, `KV`, and the motion pieces `Wipe`, `Grow`, `Decode`,
  `Roll`, `Flash`, `WarningAct`.
- `components/` — shared widgets: `StyledText`, `MaterialIcon`, `Clickable`,
  `IconButton`, `Toggle`, `Slider`, `ListItem`, `SectionLabel`, `Meter`,
  `Chip`.
- `services/` — singletons: `Colours` (hot-loads
  `$XDG_STATE_HOME/scheme/colours.json`), `Wallpaper`, `ShellState`
  (persisted toggles: bar pin, DND, keep awake, desktop clock), `Audio`
  (Pipewire + `volumeOverdrive` 150% toggle), `Net` (Quickshell.Networking),
  `Vpn` (nmcli), `Brightness` (brightnessctl + ddcutil), `NightLight`
  (wlsunset/hyprsunset/gammastep), `Resources`, `Session`, `Idle` (inhibitor
  on its own invisible surface), `GameMode` (holds back non-critical popups),
  `Notifs` (DBus NotificationServer, single progress/expiry tick timer,
  hover-pause, rule filtering, markup sanitization, `lastGeneration` rebind),
  `Toast` (ephemeral bottom-center feedback), `Launcher` (apps, `>` shell
  actions, `@` window switcher via `ToplevelManager`, `=` qalc, `;`
  clipboard, `:` emoji), `Picker` (grim / satty / hyprpicker), `LabScheme`
  (runs `bin/scheme set --name lab` when paper/ink or accent changes),
  `Players` (Mpris), `Lyrics` (LRCLIB synced lyrics), `Sys`, `Umbriel`
  (outputs & workspace metadata via `umbriel` CLI), `MonitorWorkspace`,
  `Polkit`, `Requests` (IPC + overlay coordination), `Hdr`.
- `modules/wall/` — the drawn blueprint wallpaper (`WallContent`: plain field
  or custom image wallpaper, decorative lines, host/display readouts, desk
  clock) in a background layer per monitor.
- `modules/frame/` — four 1×1 edge windows whose exclusive zones reserve space
  for the pinned/always-visible bar (and frame border when using `frame` style).
- `modules/shell/ShellSurface.qml` — full-screen top-layer window per monitor:
  bar (`Rail`), popouts (`Popouts`), and OSD (`Osd`). Its input mask is the
  left edge band plus whatever is expanded; everything else clicks through.
- `modules/notifications/` — standalone `NotifPopups` (`i-shell-notifications`)
  and `ToastOverlay` (`i-shell-toast`) windows with per-monitor targeting,
  progress bars, rule muting, and click-through toast feedback.
- `modules/rail/` — the text rail (`Rail.qml`), status/network/bluetooth/audio/
  media/resources/tray/notifications/clock/power rows.
- `modules/popouts/` — `Popouts` container plus one file per popout
  (`NotificationsPopout` with search/filters, `PowerPopout` Control Center +
  Session controls, `TrayMenuPopout`, `NetworkPopout`, `BluetoothPopout`,
  `AudioPopout`, `MediaPopout`, `CalendarPopout`).
- `modules/launcher/` — standalone `LauncherWindow` (`i-shell-launcher`)
  with live inspector preview.
- `modules/deck/` — standalone `DashboardWindow` (`i-shell-dashboard`),
  `SettingsWindow` (`i-shell-settings`), and `PlayerWindow` (`i-shell-player`),
  using `Dashboard`, `Settings` (pages in `settings/`), and `Player` over
  `StationBackdrop` without taking over WM window management.
- `modules/lock/` — session lock (`WlSessionLock`).
- `modules/clip/` — clipboard panel (`ClipWindow`).
- `modules/osd/`, `modules/areapicker/`, `modules/polkit/`, `modules/summon/`
  — remaining standalone overlays.

## Hover model (read before touching input)

All hover decisions are made in `ShellSurface` by one `HoverHandler` and
geometry (`Rail.popoutAt`). Do **not** put a hover-enabled `MouseArea` under
anything that has a `HoverHandler`: in Qt 6 the handler steals the hover
and the `MouseArea` reports `exited`. Use `HoverHandler` for hover state and
plain `MouseArea` (no `hoverEnabled`) for clicks everywhere in the surface.

## Naming gotchas

- Colour roles `on*` are exposed as `*Text` (`Colours.surfaceText`): a
  property named `onFoo` is resolved as a signal-handler lookup inside JS
  expressions and reads as black.
- Singleton names must not collide with QML types (`State`, `Network`,
  `Settings` are all taken) — hence `ShellState`, `Net`.
- IPC function names must not collide with `qs ipc` subcommands (`show`,
  `call`, ...); use `open`/`close`/`pin`.
- `ColumnLayout.implicitWidth` is owned by the layout engine; popout roots
  set `width` explicitly.

## Adding a rail row

Add the row to `modules/rail/Rail.qml` with a `popout` id; `collect()` picks
up every visible child that has one, so hover and anchoring work at once.

## Adding a settings page

Create `modules/deck/settings/FooPage.qml` (an `Item` filling the page
area; only one page exists at a time, so start scans in
`Component.onCompleted` and stop them in `Component.onDestruction`), list
it in that directory's `qmldir`, and add `["foo", icon, "FOO", "中文"]` to
`sections` in `Settings.qml` — the page file name is derived from the key.

## Adding a popout

Create `modules/popouts/FooPopout.qml` (a `ColumnLayout` with an explicit
`width`; set `readonly property bool needsKeyboard: true` while a text
field is focused), register it in `qmldir`, and add it to the `registry`
map plus a `Component` in `Popouts.qml`. Shortcut access: add a
`GlobalShortcut` in `services/Requests.qml` that emits `popout("foo")`.

## config.json

Hot-loaded; every key is optional. The file itself is gitignored (it holds the
CalDAV url and username); `config.example.json` is the tracked default —
copy it to `config.json` to start.

| Key | Meaning |
|---|---|
| `appearance.style` | `lab` (default) — the design the rail, deck, stations, OSD, lock and notifications are drawn in. The older values (`rim`, `ledger`, `capsule`, `signal`, `poster`, `frame`, `classic`) are still accepted but only change the parts built on `config/Theme.qml` (popouts, summon) |
| `appearance.mode`, `appearance.accent`, `appearance.type`, `appearance.glyph` | `paper` / `ink`; `lime`, `cyan`, `magenta`, `amber`, `violet`; `geometric` (Montserrat + JetBrains Mono), `industrial` (IBM Plex Sans Condensed + Plex Mono), `technical` (Chakra Petch + JetBrains Mono; falls back to Plex when not installed); the activity letter on the wallpaper. All four are on the settings station's APPEARANCE page and on `theme mode/accent/type` |
| `appearance.zh` | the Traditional Chinese annotations next to the labels (`DASHBOARD · 儀表板`); off by default, on the APPEARANCE page |
| `appearance.opacity` | panel alpha multiplier (default `1`) for the Theme-built panels (popouts, summon); below 1 the Hyprland blur shows through. The blur rule in `hyprland/rules.lua` only blurs pixels above alpha 0.5, so keep it above that |
| `animation.scale` | multiplier for all animation durations |
| `border.thickness` / `border.rounding` | hover ring width; corner rounding of the bar |
| `bar.width`, `bar.pinThreshold`, `bar.autoHide`, `bar.trayCompact`, `bar.showResources`, `bar.position`, `bar.entries` | bar thickness; drag distance that pins it (a drag on the bar pins it until dragged back or `bar unpin`); hide the bar until hovered (default `true`; `false` keeps it out); fold tray icons behind a chevron that unfolds while hovered or while one of their menus is out (default `true`); CPU/memory meters entry; `left`, `right` or `top`; entry order; available ids `kgrid`, `window`, `spacer`, `media`, `resources`, `tray`, `status`, `notifications`, `clock`, `power` (default: `kgrid`, `spacer`, `tray`, `status`, `clock`, `power`; media, usage and notifications live in the dashboard) |
| `popouts.showOnHover`, `popouts.width`, `popouts.listHeight` | hover reveal; popout width; max list height |
| `osd.hideDelay`, `kgrid.osd`, `kgrid.hideDelay` | OSD timings; KGrid overlay on/off |
| `notifications.timeout`, `criticalTimeout`, `maxHistory`, `width`, `position` | popup timeouts (0 = never), history size, popup width, corner (`top-right` … `bottom-left`). Every card has a copy button that puts summary and body (markup stripped) on the clipboard. In frame style the stack is a panel welded to the side band and the cards slide out from under it |
| `idle.inhibitWhenAudio`, `idle.joystickHold` | inhibit while audio plays; seconds to hold after controller input |
| `actionPrefix`, `calcPrefix`, `clipPrefix`, `emojiPrefix`, `emojiFile`, `fuzzy`, `showDangerous`, `actions` | launcher behaviour and the action list (`name`, `icon`, `description`, `command`, `dangerous`, `enabled`; `@mode` / `@accent` / `@type` (the look, as on the APPEARANCE page) / `@hdr` / `@settings` (the settings station) / `@config` (config.json) are built-in commands; `@hdr` (or typing `>hdr`) lists the HDR-capable monitors, focused one first, and Enter toggles one) |
| `lock.pam`, `lock.pamDir` | PAM service the lock authenticates against (default `login`) and the directory it is read from (empty = `/etc/pam.d`; nested tests point it at a `pam_permit` copy) |
| `player.lyrics` | synced lyrics in the player station (default `true`). The lookup sends the track's title, artist, album and length to `lrclib.net` |
| `screenshot.directory` | relative to `$HOME` |
| `resources.interval` | background poll interval in ms |
| `brightness.external`, `brightness.step` | use ddcutil for external displays; key step in percent |

## Calendar and tasks

Events and tasks shown in the dashboard station and the rail (and the calendar popout) come from
`services/Calendar.qml`, which runs the `i-shell-calendar` helper for the
months around today and keeps a per-day index. Sources, all optional:

- A CalDAV server such as a self-hosted Radicale, set through `calendar.url`
  (root, principal or calendar-home URL — `https://cal.example.org/alice/`)
  and `calendar.username`. Every calendar collection found there is read:
  events (VEVENT) fill the month grid and agenda, tasks (VTODO) fill the
  task tile; an open task with a due date also shows in the grid and the
  agenda, marked with a hollow dot and a `Due HH:MM` time (task managers such
  as Planify write VTODO, so this is where their dated entries land). The
  collection's `calendar-color` colours both. Ticking a task
  writes `STATUS:COMPLETED` back; `todo add` (IPC or the helper) creates one in
  `calendar.todoList` (or the first collection that accepts tasks).
  `calendar.collections` limits the calendars shown by name. The last good
  answer is cached under `$XDG_STATE_HOME/i-shell/calendar/`, so an
  unreachable server keeps showing it with a sync-problem mark on the task
  tile (`qs -c i-shell ipc call calendar status` tells why).
- `$XDG_DATA_HOME/i-shell/calendar/` (override with `calendar.dir` in
  `config.json`): one subdirectory per calendar holding one `.ics` file per
  event — the layout `vdirsyncer` writes. A `color` file (`#rrggbb`) in a
  subdirectory colours that calendar's dots and bars; `displayname` names it.
- `events.json` in that directory for quick hand-written entries:

  ```json
  [
    {"date": "2026-09-05", "title": "Mum's birthday", "colour": "#e5c08e"},
    {"date": "2026-09-19", "end": "2026-09-21", "title": "Trip"},
    {"start": "2026-09-04T10:00", "end": "2026-09-04T11:30", "title": "Thesis sync", "location": "Lab 402"}
  ]
  ```

- `$XDG_STATE_HOME/i-shell/calendar/` is read the same way as a
  scratch source (this is where nested test sessions keep their sample data).

### The server password

`config.json` never holds the password. The helper gets it from one of:

- `i-shell-calendar set-password --url … --user …` (the default): prompts
  once and stores the password with `systemd-creds --user encrypt`, sealed to
  this machine's TPM and this user, in
  `$XDG_STATE_HOME/i-shell/radicale.cred` (mode 600). Nothing else is
  needed: no keyring daemon, no unlock prompt, and the file is useless on any
  other machine or account. Re-run it after changing the password.
- `calendar.passwordCommand`: any shell command that prints the password,
  for people who already keep secrets elsewhere — e.g.
  `secret-tool lookup service radicale` (libsecret; note that a gnome-keyring
  created with an empty password stores its items unencrypted) or
  `pass show radicale`. The command runs through `sh -c`, so the password
  never appears on a command line or in `ps`.

Also worth doing on the Radicale side: give the desktop its own user in
`rights` with access limited to the calendars it needs, so a leaked
credential cannot touch anything else.

The shell re-reads its sources every `calendar.refreshMinutes` (default 10),
whenever the dashboard opens, and on `qs -c i-shell ipc call calendar sync`.
`calendar.upcomingDays` (default 7) is how far "up next" looks ahead;
`calendar.doneDays` (default 7) is how long completed tasks stay listed.
The helper works on its own: `i-shell-calendar dump --from 2026-09-01
--to 2026-09-30 --dir DIR` or `… --url URL --user NAME` prints the events
overlapping the range and every task as JSON; `i-shell-calendar todo toggle
UID` and `todo add "text" --due 2026-09-06` change tasks on the server. It
expands DAILY/WEEKLY/MONTHLY/YEARLY rules with INTERVAL/COUNT/UNTIL and
weekly BYDAY, honours EXDATE and RECURRENCE-ID overrides, and converts
TZID/UTC times to local time.

## IPC targets

`launcher` (toggle/open/close/search/clipboard), `dashboard` (toggle/open/close),
`settings` (toggle/open/close), `player` (toggle/open/close),
`deck` (compatibility router: open/toggle `dashboard`|`settings`|`player`|`launcher`, close),
`clipboard` (toggle/open/close), `lock` (lock/isLocked),
`osd` (display <label> <icon> <value>), `bar` (toggle/pin/unpin/isPinned — the rail),
`desktopClock`, `audio`, `brightness`,
`idle` (toggle/enable/disable/isEnabled/isInhibited/activity),
`gameMode` (toggle/enable/disable/isEnabled),
`notifs` (clear/dismissAll/dismissOldest/markRead/toggleDnd/enableDnd/disableDnd/dnd/unreadCount/count/popupCount/muteApp <app>/test),
`toast` (send <title> <body> <kind>/dismiss),
`nightLight` (toggle/enable/disable/setTemp <kelvin>),
`popout` (open <id>/close/session), `screenshot` (region/regionCopy/fullscreen/pickColor/cancel/capture),
`session` (lock/suspend/logout), `media` (playPause/next/previous/stop),
`wallpaper` (set/get), `calendar` (sync/refresh/status/count/setDir <path>/getDir),
`todo` (items/count/toggle <uid>/add <text>),
`theme` (set <style>/get/cycle/mode <paper|ink>/accent <name>/type <preset>),
`summon` (toggle/open/center/hide).
Call with `qs -c i-shell ipc call <target> <function> [args]`.
