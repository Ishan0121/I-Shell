pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Appearance constants plus the hot-loaded config.json (any key may be
// omitted; the defaults declared on the adapter apply).
Singleton {
    id: root

    readonly property string fontFamily: Theme.font
    readonly property string fontFamilyMono: Theme.fontMono
    readonly property FontLoader _plexSans: FontLoader {
        source: Qt.resolvedUrl("../assets/fonts/IBMPlexSans.ttf")
    }
    readonly property FontLoader _plexMonoRegular: FontLoader {
        source: Qt.resolvedUrl("../assets/fonts/IBMPlexMono-Regular.ttf")
    }
    readonly property FontLoader _plexMonoMedium: FontLoader {
        source: Qt.resolvedUrl("../assets/fonts/IBMPlexMono-Medium.ttf")
    }
    readonly property FontLoader _plexMonoSemiBold: FontLoader {
        source: Qt.resolvedUrl("../assets/fonts/IBMPlexMono-SemiBold.ttf")
    }
    readonly property FontLoader _iconSharp: FontLoader {
        source: Qt.resolvedUrl("../assets/fonts/MaterialSymbolsSharp.ttf")
    }
    readonly property FontLoader _iconRounded: FontLoader {
        source: Qt.resolvedUrl("../assets/fonts/MaterialSymbolsRounded.ttf")
    }
    readonly property string iconFontSharp: _iconSharp.status === FontLoader.Ready ? _iconSharp.name : "Material Symbols Sharp"
    readonly property string iconFontRounded: _iconRounded.status === FontLoader.Ready ? _iconRounded.name : "Material Symbols Rounded"
    readonly property string iconFont: Theme.lab ? iconFontSharp : iconFontRounded
    readonly property int fontSize: 13
    readonly property int iconSize: 21

    readonly property int radius: Theme.radiusItem
    readonly property int radiusLarge: Theme.radius
    readonly property int padding: Theme.padding

    readonly property real animSpeed: adapter.animation.scale
    readonly property int animDurationFast: Math.round(150 * animSpeed)
    readonly property int animDuration: Math.round(300 * animSpeed)
    readonly property int animDurationSlow: Math.round(500 * animSpeed)

    readonly property int borderThickness: adapter.border.thickness
    readonly property int borderRounding: adapter.border.rounding
    readonly property int barWidth: Theme.barSpan
    readonly property int barPinThreshold: adapter.bar.pinThreshold

    readonly property alias bar: adapter.bar
    readonly property alias appearance: adapter.appearance
    readonly property alias popouts: adapter.popouts
    readonly property alias osd: adapter.osd
    readonly property alias sounds: adapter.sounds
    readonly property alias kgrid: adapter.kgrid
    readonly property alias calendar: adapter.calendar
    readonly property alias notifications: adapter.notifications
    readonly property alias idle: adapter.idle
    readonly property alias launcher: adapter.launcher
    readonly property alias screenshot: adapter.screenshot
    readonly property alias resources: adapter.resources
    readonly property alias brightness: adapter.brightness
    readonly property alias audio: adapter.audio
    readonly property alias nightLight: adapter.nightLight
    readonly property alias lock: adapter.lock
    readonly property alias player: adapter.player
    readonly property alias desktop: adapter.desktop
    readonly property alias transfer: adapter.transfer
    readonly property alias hud: adapter.hud
    readonly property alias edgeRuler: adapter.edgeRuler
    readonly property alias notch: adapter.notch
    readonly property alias hairline: adapter.hairline
    readonly property list<string> styles: ["lab", "rim", "ledger", "capsule", "signal", "poster", "frame", "classic"]

    // writes config.json back through the adapter (keys are preserved)
    function setStyle(name: string): void {
        if (!styles.includes(name)) {
            console.warn("Config: unknown style", name);
            return;
        }
        adapter.appearance.style = name;
        file.writeAdapter();
    }

    IpcHandler {
        target: "theme"

        function set(name: string): void {
            root.setStyle(name);
        }

        function get(): string {
            return adapter.appearance.style;
        }

        function cycle(): void {
            const i = root.styles.indexOf(adapter.appearance.style);
            root.setStyle(root.styles[(i + 1) % root.styles.length]);
        }

        function mode(name: string): void {
            root.setAppearance("mode", name, ["paper", "ink"]);
        }

        function toggleMode(): void {
            const next = adapter.appearance.mode === "paper" ? "ink" : "paper";
            root.setAppearance("mode", next, ["paper", "ink"]);
            Toast.showNotice("Theme Mode", next === "ink" ? "Ink (Dark)" : "Paper (Light)", "contrast");
        }

        function accent(name: string): void {
            adapter.appearance.autoWallpaperAccent = false;
            if (/^#[0-9a-fA-F]{6}$/.test(name)) {
                root.setValue("appearance", "accent", name.toLowerCase());
                return;
            }
            root.setAppearance("accent", name, Object.keys(Tokens.accents));
        }

        function type(name: string): void {
            root.setAppearance("type", name, ["geometric", "industrial", "technical"]);
        }
    }

    // writes one key of config.json through the adapter
    function setValue(section: string, key: string, value): void {
        adapter[section][key] = value;
        file.writeAdapter();
    }

    function setAppearance(key: string, value: string, allowed: list<string>): void {
        if (key === "accent" && /^#[0-9a-fA-F]{6}$/.test(value)) {
            adapter.appearance.autoWallpaperAccent = false;
            adapter.appearance.accent = value.toLowerCase();
            file.writeAdapter();
            return;
        }
        if (!allowed.includes(value)) {
            console.warn("Config: unknown", key, value);
            return;
        }
        if (key === "accent")
            adapter.appearance.autoWallpaperAccent = false;
        adapter.appearance[key] = value;
        file.writeAdapter();
    }

    function setDesktop(key: string, value: bool): void {
        adapter.desktop[key] = value;
        file.writeAdapter();
    }

    function formatHour(h: int): int {
        if (!adapter.appearance.use12Hour)
            return h;
        const mod = h % 12;
        return mod === 0 ? 12 : mod;
    }

    function formatTime(d: date): string {
        return Qt.formatTime(d, adapter.appearance.use12Hour ? "hh:mm AP" : "HH:mm");
    }

    function formatTimeShort(d: date): string {
        if (!adapter.appearance.use12Hour)
            return Qt.formatTime(d, "HH:mm");
        const h = formatHour(d.getHours());
        return `${String(h).padStart(2, "0")}:${String(d.getMinutes()).padStart(2, "0")}`;
    }

    function formatTimeSeconds(d: date): string {
        return Qt.formatTime(d, adapter.appearance.use12Hour ? "hh:mm:ss AP" : "HH:mm:ss");
    }

    function formatDateTimeShort(d: date): string {
        return Qt.formatDateTime(d, adapter.appearance.use12Hour ? "MM.dd hh:mm AP" : "MM.dd HH:mm");
    }

    function toggleBarItem(listKey: string, id: string): void {
        const cur = Array.from(adapter.bar[listKey] ?? []);
        const idx = cur.indexOf(id);
        if (idx >= 0)
            cur.splice(idx, 1);
        else
            cur.push(id);
        adapter.bar[listKey] = cur;
        file.writeAdapter();
    }

    function toggleHudItem(id: string): void {
        const cur = Array.from(adapter.hud.items ?? []);
        const idx = cur.indexOf(id);
        if (idx >= 0)
            cur.splice(idx, 1);
        else
            cur.push(id);
        adapter.hud.items = cur;
        file.writeAdapter();
    }

    readonly property var sectionDefaults: ({
        appearance: {
            style: "lab", opacity: 1, mode: "ink", accent: "lime", type: "geometric",
            glyph: true, zh: false, use12Hour: false, wallpaperMode: "drawn",
            wallpaperDir: "", wallpaperImage: "", autoWallpaperAccent: false,
            syncWmBorders: false, windows: true, overviewStyle: "rail",
            clockStyle: "editorial", startupStyle: "doors"
        },
        animation: { scale: 0.8 },
        border: { thickness: 10, rounding: 25 },
        bar: {
            width: 44, pinThreshold: 20, autoHide: true, trayCompact: true,
            showResources: true, showClock: true, showWorkspaces: true, showTray: true,
            railStatus: ["network", "bluetooth", "audio", "display", "notify", "agenda", "player", "battery"],
            railButtons: ["launch", "deck", "dash", "clip", "shot", "send"],
            position: "left",
            entries: ["kgrid", "spacer", "tray", "status", "clock", "power"]
        },
        popouts: { showOnHover: true, width: 340, listHeight: 320 },
        osd: {
            enabled: true, size: "normal", displayTarget: "active", hideDelay: 2000,
            position: "bottom-center", overlayLayer: true, volume: true,
            brightness: true, mic: true, lockKeys: true
        },
        sounds: {
            enabled: true, volume: 0.50, muteInDnd: true, notifications: true,
            notificationVolume: 0.7, volumeFeedback: true, volumeFeedbackVolume: 0.55,
            actions: true
        },
        kgrid: { osd: true, hideDelay: 250 },
        notifications: {
            lowTimeout: 3500, timeout: 5000, criticalTimeout: 0,
            respectExpireTimeout: false, overlayLayer: true, allMonitors: false,
            displayTarget: "active", showProgress: true, maxHistory: 200,
            width: 380, position: "top-right"
        },
        audio: { volumeOverdrive: false, step: 5 },
        nightLight: {
            enabled: false, temp: 4000, auto: false, autoMode: "sun",
            startTime: "20:00", endTime: "06:30", gradual: true, transitionMinutes: 30
        },
        idle: { inhibitWhenAudio: true, joystickHold: 60 },
        launcher: {
            actionPrefix: ">", calcPrefix: "=", clipPrefix: ";", emojiPrefix: ":",
            windowPrefix: "@", webPrefix: "?", shellPrefix: "$",
            fuzzy: true, showDangerous: false
        },
        screenshot: { directory: "Pictures/Screenshots" },
        resources: { interval: 2000 },
        player: { lyrics: true },
        lock: {
            pam: "login", pamDir: "", autoLock: true, dpmsTimeout: 180,
            lockTimeout: 300, suspendTimeout: 900, lockBeforeSuspend: true,
            showSeconds: true, style: "lab"
        },
        brightness: { external: true, step: 5 },
        desktop: { weather: true, mediaPlayer: true, systemStats: true, audioVisualizer: true },
        transfer: { provider: "localsend", deviceName: "", downloadDir: "~/Downloads", port: 53317 },
        hud: {
            enabled: true, style: "minimal", hideOnEmptyDesktop: true, fadeOnHover: true,
            autoHideSeconds: 0, position: "top-right", opacity: 0.72,
            items: ["time", "battery", "cpu", "temp", "mem", "net", "vol", "ws"]
        },
        edgeRuler: { enabled: false, side: "right", showBattery: true, showTime: true, binaryClock: false },
        notch: { enabled: false, showTime: true, showBattery: true, binaryClock: false },
        hairline: { enabled: false, edge: "top", source: "battery" }
    })

    readonly property var pageSections: ({
        appearance: ["appearance", "animation", "border", "desktop"],
        display: ["nightLight", "brightness"],
        audio: ["audio", "sounds"],
        notifications: ["notifications"],
        bar: ["bar"],
        hud: ["hud", "osd", "edgeRuler", "notch", "hairline"],
        power: ["idle"],
        lock: ["lock"],
        services: ["resources", "player"],
        system: ["launcher", "kgrid", "screenshot", "transfer"]
    })

    function canResetPage(pageId: string): bool {
        return Boolean(pageSections[pageId]);
    }

    function _applyDefaults(section: string, keys: var): void {
        const defs = sectionDefaults[section];
        const target = adapter[section];
        if (!defs || !target)
            return;
        const list = keys ?? Object.keys(defs);
        for (const k of list) {
            if (k in defs)
                target[k] = Array.isArray(defs[k]) ? defs[k].slice() : defs[k];
        }
    }

    function resetSection(section: string): void {
        _applyDefaults(section, null);
        file.writeAdapter();
    }

    function resetKeys(section: string, keys: list<string>): void {
        _applyDefaults(section, keys);
        file.writeAdapter();
    }

    function resetPage(pageId: string): void {
        const secs = pageSections[pageId];
        if (!secs)
            return;
        for (const s of secs)
            _applyDefaults(s, null);
        if (pageId === "bar") {
            _applyDefaults("appearance", ["use12Hour"]);
            _applyDefaults("launcher", ["fuzzy"]);
        }
        file.writeAdapter();
    }

    FileView {
        id: file

        path: Quickshell.shellDir + "/config.json"
        watchChanges: true
        atomicWrites: true
        onFileChanged: reload()
        onLoadFailed: err => {
            if (err !== FileViewError.FileNotFound)
                console.warn("Config: cannot load config.json:", FileViewError.toString(err));
        }

        adapter: JsonAdapter {
            id: adapter

            property JsonObject appearance: JsonObject {
                property string style: "lab"   // lab | rim | ledger | capsule | signal | poster | frame | classic
                property real opacity: 1       // panel alpha multiplier; below 1 the compositor blur shows through
                property string mode: "ink"     // paper | ink
                property string accent: "lime"  // lime | cyan | magenta | amber | violet
                property string type: "geometric"   // geometric | industrial | technical
                property bool glyph: true       // the background letter drawn on the wallpaper
                property bool zh: false         // the Traditional Chinese annotations next to the labels
                property bool use12Hour: false  // 12-hour vs 24-hour clock format
                property string wallpaperMode: "drawn" // drawn | image
                property string wallpaperDir: ""       // custom folder, empty = ~/Pictures/...
                property string wallpaperImage: ""
                property bool autoWallpaperAccent: false
                property bool syncWmBorders: false
                property bool windows: true
                property string overviewStyle: "rail" // rail | carousel | grid | deck | dossier
                property string clockStyle: "editorial" // editorial | stacked | chrono | minimal
                property string startupStyle: "doors" // doors | curtain | iris
            }
            property JsonObject animation: JsonObject {
                property real scale: 0.8
            }
            property JsonObject border: JsonObject {
                property int thickness: 10
                property int rounding: 25
            }
            property JsonObject bar: JsonObject {
                property int width: 44
                property int pinThreshold: 20
                property bool autoHide: true   // false keeps the bar out permanently
                property bool trayCompact: true   // tray icons fold behind a chevron
                property bool showResources: true
                property bool showClock: true
                property bool showWorkspaces: true
                property bool showTray: true
                property list<string> railStatus: ["network", "bluetooth", "audio", "display", "notify", "agenda", "player", "battery"]
                property list<string> railButtons: ["launch", "deck", "dash", "clip", "shot", "send"]
                property string position: "left"   // left | right | top
                // order of bar entries; unknown ids are skipped
                property list<string> entries: ["kgrid", "spacer", "tray", "status", "clock", "power"]
            }
            property JsonObject popouts: JsonObject {
                property bool showOnHover: true
                property int width: 340
                property int listHeight: 320
            }
            property JsonObject osd: JsonObject {
                property bool enabled: true
                property string size: "normal"              // minimal | normal | large
                property string displayTarget: "active"     // active | all | <screenName>
                property int hideDelay: 2000
                property string position: "bottom-center"   // bottom-center | top-right | top-center | top-left | bottom-right | bottom-left
                property bool overlayLayer: true
                property bool volume: true
                property bool brightness: true
                property bool mic: true
                property bool lockKeys: true
            }
            property JsonObject sounds: JsonObject {
                property bool enabled: true
                property real volume: 0.50
                property bool muteInDnd: true
                property bool notifications: true
                property real notificationVolume: 0.7
                property bool volumeFeedback: true
                property real volumeFeedbackVolume: 0.55
                property bool actions: true
                property string normalSound: "message-new-instant.oga"
                property string lowSound: "message.oga"
                property string criticalSound: "dialog-warning.oga"
                property string volumeSound: "audio-volume-change.oga"
                property string shutterSound: "camera-shutter.oga"
                property string actionSound: "complete.oga"
                property string warningSound: "dialog-warning.oga"
                property var excludedApps: []
            }
            property JsonObject kgrid: JsonObject {
                property bool osd: true
                property int hideDelay: 250
            }
            property JsonObject calendar: JsonObject {
                property string dir: ""   // empty: $XDG_DATA_HOME/i-shell/calendar
                property string url: ""   // CalDAV server (Radicale): root, principal or calendar-home URL; empty = local sources only
                property string username: ""
                property string passwordCommand: ""   // prints the password; empty = the systemd-creds file from `i-shell-calendar set-password`
                property list<string> collections: []   // calendar names to show; empty = all of them
                property string todoList: ""   // calendar that takes new tasks; empty = the first one accepting tasks
                property string googleIcsUrl: ""   // legacy single Google Calendar iCal URL
                property list<string> googleIcsUrls: []   // Google Calendar secret/public iCal (.ics) URLs
                property int refreshMinutes: 10
                property int upcomingDays: 7
                property int doneDays: 7   // completed tasks stay listed this long
                property bool notifications: true
                property int reminderMinutes: 10
            }
            property JsonObject notifications: JsonObject {
                property int lowTimeout: 3500
                property int timeout: 5000
                property int criticalTimeout: 0
                property bool respectExpireTimeout: false
                property bool overlayLayer: true
                property bool allMonitors: false
                property string displayTarget: "active"     // active | all | <screenName>
                property bool showProgress: true
                property int maxHistory: 200
                property int width: 380
                property string position: "top-right"   // top-right | bottom-right | top-left | bottom-left | top-center | bottom-center
                property var rules: []                  // [{ pattern, action: "mute"|"hide"|"block" }]
            }
            property JsonObject audio: JsonObject {
                property bool volumeOverdrive: false
                property int step: 5
            }
            property JsonObject nightLight: JsonObject {
                property bool enabled: false
                property int temp: 4000
                property bool auto: false
                property string autoMode: "sun"       // "sun" | "custom"
                property string startTime: "20:00"    // HH:mm
                property string endTime: "06:30"      // HH:mm
                property bool gradual: true
                property int transitionMinutes: 30
            }
            property JsonObject idle: JsonObject {
                property bool inhibitWhenAudio: true
                property int joystickHold: 60
            }
            property JsonObject launcher: JsonObject {
                property string actionPrefix: ">"
                property string calcPrefix: "="
                property string clipPrefix: ";"
                property string emojiPrefix: ":"
                property string windowPrefix: "@"
                property string webPrefix: "?"
                property string shellPrefix: "$"
                property string emojiFile: "/usr/share/unicode/emoji/emoji-test.txt"
                property bool fuzzy: true
                property bool showDangerous: false
                property var actions: []
            }
            property JsonObject screenshot: JsonObject {
                property string directory: "Pictures/Screenshots"
            }
            property JsonObject resources: JsonObject {
                property int interval: 2000
            }
            property JsonObject player: JsonObject {
                property bool lyrics: true   // synced lyrics from lrclib.net (sends title / artist / album / length)
                property var musicDirs: []   // local music directories shown as albums in Player
            }
            property JsonObject lock: JsonObject {
                property string pam: "login"     // PAM service that authenticates the lock
                property string pamDir: ""       // empty: /etc/pam.d
                property bool autoLock: true     // auto-lock screen when idle
                property int dpmsTimeout: 180    // seconds until display power-off (0 = disabled)
                property int lockTimeout: 300    // seconds until auto-lock (default 5 min)
                property int suspendTimeout: 900 // seconds until auto-suspend (0 = disabled)
                property bool lockBeforeSuspend: true
                property bool showSeconds: true
                property string style: "lab"     // lab | center | minimal
            }
            property JsonObject brightness: JsonObject {
                property bool external: true
                property int step: 5
            }
            property JsonObject desktop: JsonObject {
                property bool weather: true
                property bool mediaPlayer: true
                property bool systemStats: true
                property bool audioVisualizer: true
            }
            property JsonObject transfer: JsonObject {
                property string provider: "localsend"   // "localsend" | "airdrop"
                property string deviceName: ""
                property string downloadDir: "~/Downloads"
                property int port: 53317
            }
            property JsonObject hud: JsonObject {
                property bool enabled: true
                property string style: "minimal"   // minimal | gauge
                property bool hideOnEmptyDesktop: true
                property bool fadeOnHover: true
                property int autoHideSeconds: 0    // 0 = always stay, >0 = peek for N seconds on workspace switch
                property string position: "top-right"   // top-right | top-center | top-left | bottom-right | bottom-center | bottom-left
                property real opacity: 0.72
                property list<string> items: ["time", "battery", "cpu", "temp", "mem", "net", "vol", "ws"]
            }
            property JsonObject edgeRuler: JsonObject {
                property bool enabled: false
                property string side: "right"      // left | right
                property bool showBattery: true
                property bool showTime: true
                property bool binaryClock: false
            }
            property JsonObject notch: JsonObject {
                property bool enabled: false
                property bool showTime: true
                property bool showBattery: true
                property bool binaryClock: false
            }
            property JsonObject hairline: JsonObject {
                property bool enabled: false
                property string edge: "top"        // top | bottom
                property string source: "battery"  // battery | time | media | cpu
            }
        }
    }
}
