pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../config"

// Launcher model: apps, built-in shell actions, calculator (qalc), clipboard
// (cliphist), emoji, window switcher (ToplevelManager), and theme pickers.
Singleton {
    id: root

    property bool open: false
    property bool altTabActive: false
    property string targetScreen: ""
    property string query: ""
    property int selected: 0
    property string mode: "apps"
    property string term: ""
    property var results: []
    property string calcResult: ""
    property var clips: []
    property var emojis: []
    property bool hasApp2unit: false
    readonly property string cacheDir: `${Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"}/i-shell/clip`
    readonly property var builtinActions: [
        { name: "Notifications", description: "Open Notification Center", icon: "notifications", command: ["@popout:notifications"] },
        { name: "Do Not Disturb", description: "Toggle notification popups", icon: "do_not_disturb_on", command: ["@dnd"] },
        { name: "Control Center", description: "Quick settings & session power", icon: "tune", command: ["@popout:power"] },
        { name: "Dashboard", description: "Telemetry, calendar & notification log", icon: "dashboard", command: ["@dashboard"] },
        { name: "Settings", description: "Configure shell appearance & behaviour", icon: "settings", command: ["@settings"] },
        { name: "Media Player", description: "MPRIS playback & synced lyrics", icon: "music_note", command: ["@player"] },
        { name: "Clipboard History", description: "Browse & paste clipboard entries", icon: "content_paste", command: ["@clipboard"] },
        { name: "Screenshot Region", description: "Capture screen area", icon: "screenshot_region", command: ["@shot"] },
        { name: "Screenshot Copy", description: "Copy screen area to clipboard", icon: "content_copy", command: ["@shotcopy"] },
        { name: "Fullscreen Capture", description: "Save & copy whole screen", icon: "screenshot_monitor", command: ["@shotfull"] },
        { name: "Color Picker", description: "Pick screen pixel hex color", icon: "colorize", command: ["@colorpicker"] },
        { name: "Screen Record", description: "Toggle fullscreen screen recording", icon: "screen_record", command: ["@record"] },
        { name: "Focus 25m", description: "Start or pause 25-minute Pomodoro timer", icon: "timer", command: ["@focus"] },
        { name: "Wallpaper", description: "Browse & apply wallpapers", icon: "wallpaper", command: ["@wall"] },
        { name: "Next Wallpaper", description: "Cycle to the next wallpaper", icon: "skip_next", command: ["@nextwall"] },
        { name: "Keep Awake", description: "Toggle idle inhibitor", icon: "coffee", command: ["@awake"] },
        { name: "Pin Bar", description: "Toggle pinned side rail", icon: "push_pin", command: ["@pinbar"] },
        { name: "Night Light", description: "Toggle blue-light filter", icon: "nightlight", command: ["@nightlight"] },
        { name: "Mode", description: "Switch Paper (light) or Ink (dark)", icon: "contrast", command: ["@mode"] },
        { name: "Accent", description: "Pick lab accent colour", icon: "palette", command: ["@accent"] },
        { name: "Type", description: "Switch typography preset", icon: "font_download", command: ["@type"] },
        { name: "HDR", description: "Toggle HDR on a monitor", icon: "hdr_on", command: ["@hdr"] },
        { name: "Lock", description: "Lock the session", icon: "lock", command: ["@lock"] },
        { name: "Suspend", description: "Suspend the system", icon: "bedtime", command: ["@suspend"] },
        { name: "Reload Shell", description: "Hot-reload Quickshell configuration", icon: "refresh", command: ["@reload"] },
        { name: "Config File", description: "Open config.json", icon: "data_object", command: ["@config"] },
        { name: "Log out", description: "End the session", icon: "logout", command: ["@logout"], dangerous: true },
        { name: "Reboot", description: "Reboot the machine", icon: "restart_alt", command: ["@reboot"], dangerous: true },
        { name: "Shut down", description: "Power off the machine", icon: "power_settings_new", command: ["@shutdown"], dangerous: true }
    ]
    readonly property var actions: {
        const custom = (Config.launcher.actions ?? []).filter(a => a.enabled !== false);
        const merged = [...custom, ...builtinActions.filter(b => !custom.some(c => c.name === b.name))];
        return merged.filter(a => a.enabled !== false && (!a.dangerous || Config.launcher.showDangerous));
    }
    readonly property string stateDir: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/i-shell`
    property var usage: ({})

    function show(screenName = ""): void {
        Requests.closeOverlays("launcher");
        targetScreen = screenName || (Compositor.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "");
        query = "";
        selected = 0;
        open = true;
        clipList.running = true;
        Compositor.refreshWindows();
        compute();
    }

    function setModePrefix(prefix: string): void {
        if (!open)
            show();
        query = prefix;
    }

    function hide(): void {
        open = false;
        altTabActive = false;
    }

    function cycleWindows(delta = 1): void {
        const winPrefix = Config.launcher.windowPrefix || "@";
        if (!open || mode !== "windows") {
            show();
            altTabActive = true;
            query = winPrefix;
            if (results.length > 1)
                selected = 1;
            return;
        }
        altTabActive = true;
        if (results.length > 0)
            selected = (selected + delta + results.length) % results.length;
    }

    function toggle(screenName = ""): void {
        if (open)
            hide();
        else
            show(screenName);
    }

    onQueryChanged: {
        selected = 0;
        compute();
    }

    function score(q: string, text: string): real {
        if (!text)
            return 0;
        const t = text.toLowerCase();
        if (q === "")
            return 1;
        if (t === q)
            return 200;
        if (t.startsWith(q))
            return 150 - t.length * 0.01;
        const words = t.split(/[\s\-_.]+/);
        if (words.some(w => w.startsWith(q)))
            return 120 - t.length * 0.01;
        const idx = t.indexOf(q);
        if (idx >= 0)
            return 90 - idx * 0.5;
        if (!Config.launcher.fuzzy)
            return 0;
        let ti = 0, gaps = 0, last = -1;
        for (const ch of q) {
            const i = t.indexOf(ch, ti);
            if (i < 0)
                return 0;
            if (last >= 0)
                gaps += i - last - 1;
            last = i;
            ti = i + 1;
        }
        return Math.max(1, 50 - gaps);
    }

    function mathLike(q: string): bool {
        return /^[\d\s()+\-*/^.,%!]+$/.test(q) && /[\d]/.test(q) && /[+\-*/^%!]/.test(q) || /^(sqrt|sin|cos|tan|log|ln|abs|round|floor|ceil|pi|e)\b/.test(q);
    }

    function compute(): void {
        const q = query;
        const p = Config.launcher;
        if (q.startsWith(p.actionPrefix)) {
            const rest = q.slice(p.actionPrefix.length);
            const sub = rest.match(/^(mode|accent|type|hdr|wall)\s*(.*)$/);
            if (sub) {
                mode = sub[1];
                term = sub[2].trim().toLowerCase();
            } else {
                mode = "actions";
                term = rest.trim().toLowerCase();
            }
        } else if (q.startsWith(p.calcPrefix)) {
            mode = "calc";
            term = q.slice(p.calcPrefix.length).trim();
        } else if (q.startsWith(p.clipPrefix)) {
            mode = "clip";
            term = q.slice(p.clipPrefix.length).trim().toLowerCase();
        } else if (p.emojiPrefix !== "" && q.startsWith(p.emojiPrefix) && emojis.length > 0) {
            mode = "emoji";
            term = q.slice(p.emojiPrefix.length).trim().toLowerCase();
        } else if (p.windowPrefix !== "" && q.startsWith(p.windowPrefix)) {
            mode = "windows";
            term = q.slice(p.windowPrefix.length).trim().toLowerCase();
        } else if (p.webPrefix !== "" && q.startsWith(p.webPrefix)) {
            mode = "web";
            term = q.slice(p.webPrefix.length).trim();
        } else if (p.shellPrefix !== "" && q.startsWith(p.shellPrefix)) {
            mode = "shell";
            term = q.slice(p.shellPrefix.length).trim();
        } else {
            mode = "apps";
            term = q.trim().toLowerCase();
        }

        let out = [];
        switch (mode) {
        case "apps":
            if (mathLike(term)) {
                calc.expr = term;
                calc.restart();
                out.push(calcRow(term));
            }
            out = out.concat(appRows(term));
            if (term !== "")
                out = out.concat(actionRows(term).slice(0, 3));
            if (term !== "" && out.length === 0)
                out = webRows(query.trim()).slice(0, 2);
            break;
        case "actions":
            out = actionRows(term);
            break;
        case "calc":
            calc.expr = term;
            calc.restart();
            out = term ? [calcRow(term)] : [];
            break;
        case "clip":
            out = clipRows(term);
            break;
        case "mode":
            out = modeRows(term);
            break;
        case "accent":
            out = accentRows(term);
            break;
        case "type":
            out = typeRows(term);
            break;
        case "emoji":
            out = emojiRows(term);
            break;
        case "windows":
            out = windowRows(term);
            break;
        case "hdr":
            out = hdrRows(term);
            break;
        case "wall":
            out = wallRows(term);
            break;
        case "web":
            out = webRows(term);
            break;
        case "shell":
            out = shellRows(term);
            break;
        }
        results = out;
        if (selected >= out.length)
            selected = Math.max(0, out.length - 1);
    }

    function ranked(items, key): list<var> {
        return items.map(i => ({ item: i, s: key(i) })).filter(x => x.s > 0).sort((a, b) => b.s - a.s).map(x => x.item);
    }

    function appRows(q: string): list<var> {
        const apps = DesktopEntries.applications.values.filter(a => !a.noDisplay);
        const used = a => Math.min(usage[a.id] ?? 0, 20);
        const list = q === "" ? apps.slice().sort((a, b) => (used(b) - used(a)) || a.name.localeCompare(b.name)) : ranked(apps, a => {
            const s = Math.max(score(q, a.name), score(q, a.genericName) * 0.8, score(q, a.comment) * 0.5, ...a.keywords.map(k => score(q, k) * 0.7));
            return s > 0 ? s + used(a) * 2 : 0;
        });
        return list.map(a => ({
            kind: "app",
            title: a.name,
            subtitle: a.genericName || a.comment,
            iconSource: a.icon ? (Quickshell.iconPath(a.icon, true) || "") : "",
            hint: "",
            run: () => root.launchApp(a)
        }));
    }

    function launchApp(entry): void {
        const copy = Object.assign({}, usage);
        copy[entry.id] = (copy[entry.id] ?? 0) + 1;
        usage = copy;
        usageFile.setText(JSON.stringify(usage));
        if (hasApp2unit)
            Quickshell.execDetached(["app2unit", "--", entry.id.endsWith(".desktop") ? entry.id : entry.id + ".desktop"]);
        else
            entry.execute();
    }

    // In its own unit the command neither inherits the shell's process state
    // nor dies when the shell restarts.
    function run(command: list<string>): void {
        Quickshell.execDetached(hasApp2unit ? ["app2unit", "--", ...command] : command);
    }

    function actionRows(q: string): list<var> {
        const list = q === "" ? actions : ranked(actions, a => Math.max(score(q, a.name), score(q, a.description) * 0.6));
        return list.map(a => ({
            kind: "action",
            title: a.name,
            subtitle: a.description ?? "",
            icon: a.icon ?? "bolt",
            danger: a.dangerous === true,
            hint: a.command?.[0]?.startsWith("@") ? "›" : "",
            run: () => root.runAction(a)
        }));
    }

    function runAction(a): bool {
        const cmd = a.command ?? [];
        const c0 = cmd[0] ?? "";
        if (c0 === "@mode" || c0 === "@accent" || c0 === "@type" || c0 === "@hdr" || c0 === "@wall") {
            query = Config.launcher.actionPrefix + c0.slice(1) + " ";
            return true;
        }
        if (c0 === "@record") {
            Recorder.toggle(false);
            return false;
        }
        if (c0 === "@nextwall") {
            Wallpaper.next();
            return false;
        }
        if (c0 === "@focus") {
            if (FocusTimer.totalSecs > 0)
                FocusTimer.togglePause();
            else
                FocusTimer.startMinutes(25);
            return false;
        }
        if (c0 === "@settings") {
            Requests.openSettings(targetScreen);
            return true;
        }
        if (c0 === "@dashboard") {
            Requests.openDashboard(targetScreen);
            return true;
        }
        if (c0 === "@player") {
            Requests.openPlayer(targetScreen);
            return true;
        }
        if (c0 === "@clipboard") {
            Clipboard.show();
            return true;
        }
        if (c0.startsWith("@popout:")) {
            Requests.popout(c0.slice(8));
            return false;
        }
        if (c0 === "@dnd") {
            ShellState.toggle("dnd");
            Toast.showNotice(ShellState.dnd ? "Do Not Disturb enabled" : "Do Not Disturb disabled", "", ShellState.dnd ? "notifications_off" : "notifications");
            return false;
        }
        if (c0 === "@awake") {
            Idle.toggle();
            Toast.showNotice("Keep Awake", Idle.keepAwake ? "Enabled" : "Disabled", "coffee");
            return false;
        }
        if (c0 === "@pinbar") {
            ShellState.toggle("barPinned");
            return false;
        }
        if (c0 === "@nightlight") {
            NightLight.toggle();
            return false;
        }
        if (c0 === "@shot") {
            Picker.start("save");
            return false;
        }
        if (c0 === "@shotcopy") {
            Picker.start("copy");
            return false;
        }
        if (c0 === "@shotfull") {
            Picker.fullscreen();
            return false;
        }
        if (c0 === "@colorpicker") {
            Picker.pickColor();
            return false;
        }
        if (c0 === "@lock") {
            Session.lock();
            return false;
        }
        if (c0 === "@suspend") {
            Session.suspend();
            return false;
        }
        if (c0 === "@logout") {
            Session.logout();
            return false;
        }
        if (c0 === "@reboot") {
            Session.reboot();
            return false;
        }
        if (c0 === "@shutdown") {
            Session.shutdown();
            return false;
        }
        if (c0 === "@reload") {
            Quickshell.reload(false);
            return false;
        }
        if (c0 === "@config") {
            run(["xdg-open", Quickshell.shellDir + "/config.json"]);
        } else if (cmd.length > 0) {
            Quickshell.execDetached(cmd);
        }
        return false;
    }

    function wallRows(q: string): list<var> {
        const list = Wallpaper.list ?? [];
        const filtered = q === "" ? list : ranked(list, p => score(q, p.split("/").pop()));
        return filtered.map(p => {
            const name = p.split("/").pop();
            const active = p === Wallpaper.path;
            return {
                kind: "action",
                title: name,
                subtitle: p,
                icon: active ? "check_circle" : "wallpaper",
                hint: active ? "active" : "apply",
                run: () => {
                    Wallpaper.apply(p);
                    return false;
                }
            };
        });
    }

    function webRows(q: string): list<var> {
        const engines = [
            { prefix: "g ", name: "Google", icon: "travel_explore", url: s => `https://www.google.com/search?q=${encodeURIComponent(s)}` },
            { prefix: "arch ", name: "ArchWiki", icon: "menu_book", url: s => `https://wiki.archlinux.org/index.php?search=${encodeURIComponent(s)}` },
            { prefix: "gh ", name: "GitHub", icon: "code", url: s => `https://github.com/search?q=${encodeURIComponent(s)}` },
            { prefix: "yt ", name: "YouTube", icon: "play_circle", url: s => `https://www.youtube.com/results?search_query=${encodeURIComponent(s)}` }
        ];
        if (q === "") {
            return [
                { kind: "action", title: "Search Web", subtitle: "Type query after ?  (or ?g, ?arch, ?gh, ?yt)", icon: "public", hint: "", run: () => true }
            ];
        }
        for (const e of engines) {
            if (q.toLowerCase().startsWith(e.prefix)) {
                const term = q.slice(e.prefix.length).trim();
                return [{
                    kind: "action",
                    title: `${e.name}: ${term || "..."}`,
                    subtitle: `Open ${e.name} search in browser`,
                    icon: e.icon,
                    hint: "web",
                    run: () => {
                        if (term)
                            Quickshell.execDetached(["xdg-open", e.url(term)]);
                        return false;
                    }
                }];
            }
        }
        const all = [
            { name: "DuckDuckGo", icon: "public", url: s => `https://duckduckgo.com/?q=${encodeURIComponent(s)}` },
            ...engines
        ];
        return all.map(e => ({
            kind: "action",
            title: `${e.name}: ${q}`,
            subtitle: `Search ${e.name} in default browser`,
            icon: e.icon,
            hint: "web",
            run: () => {
                Quickshell.execDetached(["xdg-open", e.url(q)]);
                return false;
            }
        }));
    }

    function shellRows(q: string): list<var> {
        if (q === "") {
            return [{
                kind: "action",
                title: "Run Shell Command",
                subtitle: "Type a command after $ to execute",
                icon: "terminal",
                hint: "",
                run: () => true
            }];
        }
        return [
            {
                kind: "action",
                title: `Run: ${q}`,
                subtitle: "Execute silently via sh -c",
                icon: "bolt",
                hint: "sh",
                run: () => {
                    Quickshell.execDetached(["sh", "-c", q]);
                    return false;
                }
            },
            {
                kind: "action",
                title: `Terminal: ${q}`,
                subtitle: "Open in terminal window and keep open",
                icon: "terminal",
                hint: "tty",
                run: () => {
                    const term = Quickshell.env("TERMINAL") || "kitty";
                    Quickshell.execDetached([term, "-e", "sh", "-c", `${q}; printf '\\nPress Enter to close... '; read _`]);
                    return false;
                }
            }
        ];
    }

    function calcRow(expr: string): var {
        return {
            kind: "calc",
            title: calcResult || "…",
            subtitle: expr,
            icon: "calculate",
            hint: "copy",
            run: () => {
                if (calcResult) {
                    Quickshell.execDetached(["wl-copy", "--", calcResult]);
                    Toast.showNotice("Calculator", `${calcResult} copied`, "calculate");
                }
            }
        };
    }

    Timer {
        id: activateDelay

        property var targetWayland: null
        property string targetWinId: ""

        interval: 60
        onTriggered: {
            if (targetWayland)
                targetWayland.activate();
            if (targetWinId !== "" && !targetWinId.startsWith("win-"))
                Compositor.focusWindow(targetWinId);
            targetWayland = null;
            targetWinId = "";
        }
    }

    function windowRows(q: string): var {
        const wls = Array.from(ToplevelManager.toplevels.values);
        const list = q === "" ? wls : ranked(wls, w => Math.max(score(q, w.title), score(q, w.appId) * 0.9));
        return list.map(w => {
            const u = Compositor.toplevels.find(t => t.wayland === w)
                ?? Compositor.toplevels.find(t => t.title === w.title && t.appId === w.appId)
                ?? Compositor.toplevels.find(t => t.title === w.title)
                ?? null;
            const wsName = u?.workspace?.name ?? "";
            const winId = u ? String(u.address || u.id || "") : "";
            const outName = u?.output ?? "";
            return {
                kind: "window",
                title: w.title || w.appId || "Window",
                subtitle: wsName ? `WS ${wsName} · ${w.appId || ""}` : (w.appId || ""),
                iconSource: Quickshell.iconPath(w.appId, true) || "",
                icon: "web_asset",
                hint: w.activated ? "active" : (wsName ? `ws ${wsName}` : "focus"),
                run: () => {
                    if (wsName && !Compositor.isUmbriel)
                        Compositor.switchWorkspace(wsName, outName);
                    activateDelay.targetWayland = w;
                    activateDelay.targetWinId = winId;
                    activateDelay.restart();
                }
            };
        });
    }

    function clipFile(id: string): string {
        return `${cacheDir}/${id}.img`;
    }

    // decode a clip into the cache once; the rename keeps a half-written file
    // from ever being read while another row decodes the same clip
    function clipDecodeCommand(id: string): list<string> {
        return ["sh", "-c", '[ -s "$1" ] || { cliphist decode "$2" > "$1.$$" && mv -f "$1.$$" "$1"; }; echo "$1"', "_", clipFile(id), id];
    }

    function clipRows(q: string): list<var> {
        const list = q === "" ? clips : ranked(clips, c => score(q, c.preview));
        return list.map(c => ({
            kind: "clip",
            title: c.preview,
            subtitle: c.image ? "Image" : "",
            icon: c.image ? "image" : "content_paste",
            clipId: c.id,
            clipLine: c.line,
            image: c.image,
            width: c.width,
            height: c.height,
            hint: "",
            run: () => {
                Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy --type "$2"', "_", c.id, Clipboard.mime(c.format)]);
            }
        }));
    }

    function airdropClip(line: string): void {
        hide();
        AirDrop.shareClip(line);
    }

    function deleteClip(line: string): void {
        Quickshell.execDetached(["sh", "-c", "printf '%s\\n' \"$1\" | cliphist delete", "_", line]);
        clips = clips.filter(c => c.line !== line);
        compute();
    }

    // the look, as Settings › Appearance sets it; the current one is ticked
    function lookRows(q: string, key: string, list: list<var>, icon: string): list<var> {
        const items = q === "" ? list : ranked(list, x => Math.max(score(q, x[0]), score(q, x[1]) * 0.7));
        return items.map(x => ({
            kind: key,
            title: x[0],
            subtitle: x[1],
            icon: Config.appearance[key] === x[0] ? "check_circle" : icon,
            hint: Config.appearance[key] === x[0] ? "current" : "",
            run: () => {
                Config.setAppearance(key, x[0], list.map(y => y[0]));
                return true;
            }
        }));
    }

    function modeRows(q: string): list<var> {
        return lookRows(q, "mode", [["paper", Tokens.bi("Light", "紙")], ["ink", Tokens.bi("Dark", "墨")]], "contrast");
    }

    function accentRows(q: string): list<var> {
        return lookRows(q, "accent", Object.keys(Tokens.accents).map(k => [k, String(Tokens.accents[k]).toUpperCase()]), "palette");
    }

    function typeRows(q: string): list<var> {
        return lookRows(q, "type", [["geometric", "Montserrat + JetBrains Mono"], ["industrial", "IBM Plex Sans Condensed + Plex Mono"], ["technical", "Chakra Petch + JetBrains Mono"]], "font_download");
    }

    // the focused monitor first: that is the one the launcher is on
    function hdrRows(q: string): list<var> {
        const all = [...Hdr.monitors].sort((a, b) => (b.name === Hdr.activeName) - (a.name === Hdr.activeName));
        const list = q === "" ? all : ranked(all, m => Math.max(score(q, m.name), score(q, m.description) * 0.8, score(q, m.on ? "on hdr" : "off sdr") * 0.6));
        return list.map(m => ({
            kind: "hdr",
            title: m.name,
            subtitle: `${m.on ? "HDR" : "SDR"} · ${m.description}`,
            icon: m.on ? "hdr_on" : "hdr_off",
            hint: m.name === Hdr.activeName ? "active" : "",
            run: () => {
                Hdr.toggle(m.name);
            }
        }));
    }

    function emojiRows(q: string): list<var> {
        const list = q === "" ? emojis.slice(0, 60) : ranked(emojis, e => score(q, e.name)).slice(0, 60);
        return list.map(e => ({
            kind: "emoji",
            title: e.name,
            subtitle: "",
            emoji: e.char,
            hint: "copy + type",
            run: () => {
                Quickshell.execDetached(["wl-copy", "--", e.char]);
                typeLater.text = e.char;
                typeLater.restart();
            }
        }));
    }

    // typed after the overlay has released keyboard focus
    Timer {
        id: typeLater

        property string text: ""

        interval: 200
        onTriggered: Quickshell.execDetached(["wtype", "--", text])
    }

    FileView {
        path: Config.launcher.emojiFile
        printErrors: false
        onLoaded: {
            const out = [];
            for (const line of text().split("\n")) {
                const m = line.match(/^[0-9A-F ]+;\s*fully-qualified\s*#\s*(\S+)\s+E[\d.]+\s+(.*)$/);
                if (m)
                    out.push({ char: m[1], name: m[2] });
            }
            root.emojis = out;
        }
    }

    // Enter or a click runs the row and the launcher goes away; only a row that
    // opens a sub-list (scheme, variant, wallpaper, style) stays, by returning true
    function activate(index: int): void {
        const r = results[index];
        if (r && r.run() !== true)
            hide();
    }

    function move(delta: int): void {
        if (results.length === 0)
            return;
        // no wrap-around: overshooting the ends must not jump to the other end
        selected = Math.max(0, Math.min(results.length - 1, selected + delta));
    }

    Timer {
        id: calc

        property string expr: ""

        interval: 120
        onTriggered: {
            if (expr === "") {
                root.calcResult = "";
                return;
            }
            if (qalc.running)
                qalc.running = false;
            qalc.expr = expr;
            qalc.command = ["qalc", "-t", expr];
            qalc.running = true;
        }
    }

    Process {
        id: qalc

        property string expr: ""

        stdout: StdioCollector {
            onStreamFinished: {
                if (qalc.expr !== calc.expr)
                    return;
                root.calcResult = text.trim();
                root.compute();
            }
        }
    }

    Process {
        id: clipList

        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const line of text.split("\n")) {
                    const tab = line.indexOf("\t");
                    if (tab < 0)
                        continue;
                    const preview = line.slice(tab + 1);
                    const img = preview.match(/^\[\[ binary data (.*?) (?:image\/)?(png|jpe?g|webp|bmp|gif|tiff?) (\d+)x(\d+) \]\]$/i);
                    if (!img) {
                        const nullCount = (preview.match(/\x00/g) || []).length;
                        if (nullCount > preview.length * 0.2 || preview.toLowerCase().startsWith("<meta http-equiv="))
                            continue;
                    }
                    out.push({ id: line.slice(0, tab), line, preview: img ? `${img[2].toUpperCase()} ${img[3]}x${img[4]}` : preview, image: img !== null, format: img ? img[2] : "", width: img ? +img[3] : 0, height: img ? +img[4] : 0 });
                }
                root.clips = out;
                if (root.mode === "clip")
                    root.compute();
            }
        }
    }

    FileView {
        id: usageFile

        path: root.stateDir + "/launcher-usage.json"
        printErrors: false
        onLoaded: {
            try {
                root.usage = JSON.parse(text());
            } catch (e) {
                root.usage = {};
            }
        }
    }

    // entries arrive asynchronously after startup
    Connections {
        target: DesktopEntries.applications

        function onValuesChanged(): void {
            if (root.open)
                root.compute();
        }
    }

    Process {
        running: true
        command: ["sh", "-c", "command -v app2unit"]
        onExited: code => root.hasApp2unit = code === 0
    }

    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", cacheDir, stateDir])

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            root.toggle();
        }

        // "show" would collide with the `qs ipc show` subcommand
        function open(): void {
            root.show();
        }

        function close(): void {
            root.hide();
        }

        function search(query: string): void {
            root.altTabActive = false;
            root.show();
            root.query = query;
        }

        function cycleWindows(): void {
            root.cycleWindows(1);
        }

        function clipboard(): void {
            Clipboard.show();
        }
    }
}
