pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Unified compositor IPC bridge supporting Compositor and Niri (plus Wayland
// fallbacks via Quickshell.screens and ToplevelManager).
Singleton {
    id: root

    readonly property string compositor: {
        const d = (Quickshell.env("XDG_CURRENT_DESKTOP") || Quickshell.env("XDG_SESSION_DESKTOP") || "").toLowerCase();
        if (d.includes("niri"))
            return "niri";
        if (d.includes("umbriel"))
            return "umbriel";
        if (d.includes("hyprland"))
            return "hyprland";
        if (Quickshell.env("NIRI_SOCKET") !== "")
            return "niri";
        if (Quickshell.env("UMBRIEL_SOCKET") !== "")
            return "umbriel";
        if (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") !== "")
            return "hyprland";
        return "wayland";
    }
    readonly property bool isHyprland: compositor === "hyprland"
    readonly property bool isNiri: compositor === "niri"
    readonly property bool isUmbriel: compositor === "umbriel"

    property list<var> _outputList: []
    property list<var> _workspaceList: []
    property list<var> _windowList: []

    // Always provide a monitor entry for every ShellScreen, enriched with
    // Compositor output state when available.
    readonly property list<var> monitors: {
        const screens = Array.from(Quickshell.screens);
        const mapped = screens.map((s, idx) => {
            const u = _outputList.find(o => o.name === s.name) ?? null;
            const wsName = u?.activeWorkspaceName ?? "";
            const wsObj = _workspaceList.find(w => w.name === wsName) ?? (wsName ? { id: -1, name: wsName, output: s.name, focused: u?.focused ?? false, hasFullscreen: false, windows: 0 } : null);
            return {
                id: idx,
                name: s.name,
                make: u?.make ?? s.manufacturer ?? "",
                model: u?.model ?? s.model ?? "",
                description: u?.description ?? `${s.manufacturer ?? ""} ${s.model ?? ""}`.trim(),
                x: u?.x ?? s.x,
                y: u?.y ?? s.y,
                width: u?.width ?? Math.round(s.width * s.devicePixelRatio),
                height: u?.height ?? Math.round(s.height * s.devicePixelRatio),
                scale: u?.scale ?? s.devicePixelRatio,
                refreshRate: u?.refreshRate ?? 60,
                transform: u?.transform ?? 0,
                physicalWidth: u?.physicalWidth ?? 0,
                physicalHeight: u?.physicalHeight ?? 0,
                vrr: u?.vrr ?? false,
                availableModes: u?.availableModes ?? [],
                currentFormat: u?.currentFormat ?? "",
                colorManagementPreset: u?.hdrActive ? "hdr" : "srgb",
                sdrBrightness: 1,
                sdrSaturation: 1,
                focused: u ? !!u.focused : (idx === 0),
                hdr: u?.hdr ?? false,
                hdrActive: u?.hdrActive ?? false,
                hdrState: u?.hdrState ?? "off",
                activeWorkspace: wsObj,
                screen: s
            };
        });
        // Guarantee at least one monitor is marked focused if Compositor didn't report one
        if (mapped.length > 0 && !mapped.some(m => m.focused)) {
            mapped[0] = Object.assign({}, mapped[0], { focused: true });
        }
        return mapped;
    }

    readonly property var focusedMonitor: monitors.find(m => m.focused) ?? monitors[0] ?? null
    readonly property list<var> workspaces: _workspaceList
    readonly property var focusedWorkspace: workspaces.find(w => w.focused) ?? focusedMonitor?.activeWorkspace ?? null
    readonly property list<var> toplevels: _windowList
    readonly property var activeToplevel: toplevels.find(t => t.activated || t.focused) ?? null

    signal rawEvent(var event)

    function monitorFor(screen): var {
        if (!screen)
            return focusedMonitor;
        return monitors.find(m => m.name === screen.name) ?? focusedMonitor;
    }

    property bool _umbrielHasWindowCounts: false
    property bool _umbrielHasJsonWindows: false

    function workspaceHasWindows(monitor, workspace): bool {
        if ((workspace?.windows ?? 0) > 0)
            return true;
        if (isUmbriel && _umbrielHasWindowCounts)
            return false;
        const monName = monitor?.name ?? "";
        const wsName = workspace?.name ?? "";
        const wsId = workspace?.id ?? -1;
        return (toplevels ?? []).some(t => {
            if (!t || (t.hidden ?? false) || (t.minimized ?? false))
                return false;
            if (monName && t.monitor?.name && t.monitor.name !== monName)
                return false;
            if (wsName !== "" && t.workspace?.name) {
                const shortT = t.workspace.name.replace(/^[^:]+:/, "");
                const shortW = wsName.replace(/^[^:]+:/, "");
                return t.workspace.name === wsName || shortT === shortW;
            }
            if (isUmbriel && t.onActiveWorkspace !== undefined)
                return !!t.onActiveWorkspace;
            return wsName !== "" ? false : ((t.workspace?.id ?? -1) === wsId);
        });
    }

    function dpms(on: bool): void {
        if (isHyprland)
            msg(["dispatch", "dpms", on ? "on" : "off"]);
        else if (isNiri)
            msg([on ? "power-on-monitors" : "power-off-monitors"]);
        else
            Quickshell.execDetached(["sh", "-c", 'command -v wlopm >/dev/null 2>&1 && wlopm "$1" "*"', "_", on ? "--on" : "--off"]);
    }

    function msg(args: list<string>): void {
        if (isHyprland)
            Quickshell.execDetached(["hyprctl", ...args]);
        else if (isNiri)
            Quickshell.execDetached(["niri", "msg", "action", ...args]);
        else if (isUmbriel)
            Quickshell.execDetached(["umbriel", "msg", ...args]);
    }

    function setConfig(key: string, value: string): void {
        if (isUmbriel) {
            Quickshell.execDetached(["umbriel", "config", "set", key, value]);
        } else if (isNiri) {
            const m = key.match(/^output\.([^.]+)\.vrr$/);
            if (m) {
                const mode = value === "true" || value === "on" ? "on" : "off";
                Quickshell.execDetached(["niri", "msg", "output", m[1], "vrr", mode]);
                debounce.restart();
            }
        } else if (isHyprland) {
            const m = key.match(/^output\.([^.]+)\.vrr$/);
            if (m) {
                const mode = value === "true" || value === "on" ? "1" : "0";
                Quickshell.execDetached(["hyprctl", "keyword", "misc:vrr", mode]);
                debounce.restart();
            }
        }
    }

    function unsetConfig(key: string): void {
        if (isUmbriel)
            Quickshell.execDetached(["umbriel", "config", "unset", key]);
    }

    Timer {
        id: wsRefreshTimer

        interval: 120
        onTriggered: {
            root.refreshOutputs();
            root.refreshWorkspaces();
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.isHyprland
        onTriggered: {
            root.refreshOutputs();
            root.refreshWorkspaces();
        }
    }

    function workspaceLabel(mon, ws): string {
        if (!ws)
            return "";
        const rawName = String(ws.name ?? ws.id ?? "");
        const shortName = rawName.replace(/^[^:]+:/, "");
        if (!isNiri && !isUmbriel)
            return shortName.toUpperCase();
        if (shortName !== "" && !/^\d+$/.test(shortName))
            return shortName.toUpperCase();
        const monName = mon?.name ?? "";
        const scoped = monName ? workspaces.filter(w => !w.output || w.output === monName) : workspaces.slice();
        const slotOf = w => {
            const sn = String(w.name ?? "").replace(/^[^:]+:/, "");
            const pn = /^\d+$/.test(sn) ? parseInt(sn, 10) : 0;
            return (Number(w.idx) > 0 ? Number(w.idx) : 0) || (pn > 0 ? pn : 0) || (Number(w.id) > 0 ? Number(w.id) : 0);
        };
        const sorted = scoped.slice().sort((a, b) => slotOf(a) - slotOf(b));
        const pos = sorted.findIndex(w => (ws.name && w.name === ws.name) || (ws.id !== undefined && w.id === ws.id));
        return pos >= 0 ? String(pos + 1) : shortName.toUpperCase();
    }

    function switchWorkspace(name: string, output = ""): void {
        if (!name)
            return;
        const m = name.match(/^([^:]+):(.+)$/);
        const out = output || (m ? m[1] : "");
        const wsName = m ? m[2] : name;
        if (isHyprland) {
            const ws = /^\d+$/.test(wsName) ? Number(wsName) : JSON.stringify(wsName);
            Quickshell.execDetached(["hyprctl", "eval", `hl.dispatch(hl.dsp.focus({ workspace = ${ws} }))`]);
            wsRefreshTimer.restart();
        } else if (isNiri) {
            msg(["focus-workspace", wsName]);
        } else if (isUmbriel) {
            if (out)
                msg(["workspace-switch", wsName, "--output", out]);
            else
                msg(["workspace-switch", wsName]);
        }
    }

    function moveWindowToWorkspace(windowId: string, name: string): void {
        if (!name)
            return;
        if (isHyprland) {
            if (windowId)
                msg(["dispatch", "movetoworkspace", `${name},address:${windowId}`]);
            else
                msg(["dispatch", "movetoworkspace", name]);
        } else if (isNiri) {
            if (windowId)
                Quickshell.execDetached(["sh", "-c", 'niri msg action focus-window --id "$1" && niri msg action move-window-to-workspace "$2"', "_", String(windowId), name]);
            else
                msg(["move-window-to-workspace", name]);
        } else if (isUmbriel) {
            const ws = name.replace(/^[^:]+:/, "");
            if (windowId)
                Quickshell.execDetached(["sh", "-c", 'umbriel msg window-focus "$1" && umbriel msg window-move-to-workspace "$2"', "_", String(windowId), ws]);
            else
                msg(["window-move-to-workspace", ws]);
        }
    }

    function focusWindow(windowId: string): void {
        if (!windowId)
            return;
        if (isHyprland) {
            const win = toplevels.find(t => String(t.address) === String(windowId) || String(t.id) === String(windowId));
            if (win && win.width > 0 && win.height > 0 && win.x !== undefined && win.y !== undefined) {
                const cx = Math.round(win.x + win.width / 2);
                const cy = Math.round(win.y + win.height / 2);
                Quickshell.execDetached(["hyprctl", "--batch", `dispatch focuswindow address:${windowId} ; dispatch movecursor ${cx} ${cy}`]);
            } else {
                msg(["dispatch", "focuswindow", `address:${windowId}`]);
            }
        } else if (isNiri) {
            msg(["focus-window", "--id", String(windowId)]);
        } else if (isUmbriel) {
            if (windowId && !String(windowId).startsWith("win-"))
                msg(["window-focus-warp", String(windowId)]);
        }
    }

    function closeWindow(windowId: string): void {
        const win = toplevels.find(t => String(t.address) === String(windowId) || String(t.id) === String(windowId));
        if (win?.wayland) {
            win.wayland.close();
            return;
        }
        if (isHyprland) {
            if (windowId)
                msg(["dispatch", "closewindow", `address:${windowId}`]);
            else
                msg(["dispatch", "killactive"]);
        } else if (isNiri) {
            if (windowId)
                msg(["close-window", "--id", String(windowId)]);
            else
                msg(["close-window"]);
        } else if (isUmbriel) {
            if (windowId)
                msg(["window-close", String(windowId)]);
            else
                msg(["window-close"]);
        }
    }

    function refreshOutputs(): void {
        if (!outputsProc.running)
            outputsProc.running = true;
    }

    function refreshWorkspaces(): void {
        if (!workspacesProc.running)
            workspacesProc.running = true;
    }

    function refreshWindows(): void {
        if (!windowsProc.running)
            windowsProc.running = true;
    }

    function refreshAll(): void {
        refreshOutputs();
        refreshWorkspaces();
        refreshWindows();
    }

    function _parseOutputs(text: string): list<var> {
        const list = [];
        let cur = null;
        for (const raw of text.split("\n")) {
            const line = String(raw).replace(/\s+$/, "");
            if (!line)
                continue;
            if (!/^\s/.test(line)) {
                if (cur)
                    list.push(cur);
                const m = line.match(/^([^\s:]+)/);
                cur = {
                    name: m ? m[1] : line.trim(),
                    make: "",
                    model: "",
                    description: line.trim(),
                    x: 0,
                    y: 0,
                    width: 1920,
                    height: 1080,
                    scale: 1,
                    refreshRate: 60,
                    transform: 0,
                    physicalWidth: 0,
                    physicalHeight: 0,
                    vrr: false,
                    availableModes: [],
                    currentFormat: "",
                    focused: false,
                    hdr: false,
                    hdrActive: false,
                    hdrState: "off",
                    activeWorkspaceName: ""
                };
                continue;
            }
            if (!cur)
                continue;
            const trimmed = line.trim();
            let kv;
            if ((kv = trimmed.match(/^Focused:\s*(.+)$/i))) {
                cur.focused = /^(true|yes|1)$/i.test(kv[1].trim());
            } else if ((kv = trimmed.match(/^Active workspace:\s*(.+)$/i))) {
                cur.activeWorkspaceName = kv[1].trim().replace(/^"(.*)"$/, "$1");
            } else if ((kv = trimmed.match(/^Position:\s*(-?\d+)\s*,\s*(-?\d+)/i))) {
                cur.x = parseInt(kv[1]);
                cur.y = parseInt(kv[2]);
            } else if ((kv = trimmed.match(/^Scale:\s*([0-9.]+)/i))) {
                cur.scale = parseFloat(kv[1]) || 1;
            } else if ((kv = trimmed.match(/^Transform:\s*(.+)$/i))) {
                const t = kv[1].trim().toLowerCase();
                cur.transform = t.includes("90") ? 1 : t.includes("180") ? 2 : t.includes("270") ? 3 : 0;
            } else if ((kv = trimmed.match(/^Physical size:\s*(\d+)\s*x\s*(\d+)\s*mm/i))) {
                cur.physicalWidth = parseInt(kv[1]);
                cur.physicalHeight = parseInt(kv[2]);
            } else if ((kv = trimmed.match(/^Adaptive sync:\s*(.+)$/i))) {
                cur.vrr = /^(true|yes|on|enabled|1)$/i.test(kv[1].trim());
            } else if ((kv = trimmed.match(/^HDR:\s*(.+)$/i))) {
                const h = kv[1].trim().toLowerCase();
                cur.hdrState = h;
                cur.hdr = h !== "unsupported" && h !== "unavailable" && h !== "none";
                cur.hdrActive = h === "on" || h === "active" || h === "enabled" || h === "true";
            } else if ((kv = trimmed.match(/^Make:\s*(.+)$/i))) {
                cur.make = kv[1].trim();
            } else if ((kv = trimmed.match(/^Model:\s*(.+)$/i))) {
                cur.model = kv[1].trim();
            } else if ((kv = trimmed.match(/^(\d+)x(\d+)\s*@\s*([0-9.]+)\s*Hz(.*)$/i))) {
                const w = parseInt(kv[1]);
                const h = parseInt(kv[2]);
                const hz = parseFloat(kv[3]) || 60;
                cur.availableModes.push(`${w}x${h}@${hz.toFixed(2)}Hz`);
                if (/current/i.test(kv[4])) {
                    cur.width = w;
                    cur.height = h;
                    cur.refreshRate = hz;
                }
            }
        }
        if (cur)
            list.push(cur);
        return list;
    }

    function _parseWorkspaces(text: string): list<var> {
        const list = [];
        let idx = 1;
        for (const raw of text.split("\n")) {
            const line = raw.trim();
            if (!line)
                continue;
            // Support either JSON or text lines from `umbriel workspaces`
            if (line.startsWith("{") || line.startsWith("[")) {
                try {
                    const parsed = JSON.parse(line);
                    const arr = Array.isArray(parsed) ? parsed : [parsed];
                    for (const w of arr) {
                        list.push({
                            id: w.id ?? idx++,
                            name: String(w.name ?? w.id ?? ""),
                            output: w.output ?? "",
                            focused: !!(w.focused || w.active),
                            windows: w.windows ?? 0,
                            hasFullscreen: !!w.has_fullscreen
                        });
                    }
                    continue;
                } catch (e) {}
            }
            const active = /^\*/.test(line);
            const focused = /\(focused\)|\[active\]/i.test(line);
            const clean = line.replace(/^\*\s*/, "").replace(/\(focused\)|\[active\]/gi, "").replace(/\[[^\]]*\]/g, "").trim();
            // Handle `eDP-1: 1` (Compositor) or `<name> on <output>`
            let name = clean;
            let output = "";
            const um = clean.match(/^([^\s:]+):\s*(.+)$/);
            if (um) {
                output = um[1].trim();
                name = `${output}:${um[2].trim()}`;
            } else {
                const m = clean.match(/^([^\s:]+)(?:\s+on\s+([^\s]+))?/i);
                name = m ? m[1] : clean;
                output = m && m[2] ? m[2] : "";
            }
            const winMatch = line.match(/(\d+)\s+window/i);
            list.push({
                id: idx++,
                name,
                output,
                focused: focused || active,
                windows: winMatch ? parseInt(winMatch[1]) : 0,
                hasFullscreen: false
            });
        }
        return list;
    }

    function _rebuildWindows(parsed: list<var>): void {
        const wlList = Array.from(ToplevelManager.toplevels.values);
        const usedWl = new Set();
        const out = [];

        for (let i = 0; i < parsed.length; i++) {
            const w = parsed[i];
            let wl = wlList.find(t => !usedWl.has(t) && t.appId === w.appId && t.title === w.title)
                ?? wlList.find(t => !usedWl.has(t) && t.appId === w.appId)
                ?? null;
            if (wl)
                usedWl.add(wl);

            const mon = monitors.find(m => m.name === w.output) ?? focusedMonitor;
            const mw = mon ? Math.round(mon.width / (mon.scale || 1)) : 1920;
            const mh = mon ? Math.round(mon.height / (mon.scale || 1)) : 1080;
            const mx = mon?.x ?? 0;
            const my = mon?.y ?? 0;
            const x = w.x !== undefined ? w.x : mx + 40 + (i % 4) * 32;
            const y = w.y !== undefined ? w.y : my + 40 + (i % 4) * 24;
            const width = w.width || Math.round(mw * 0.45);
            const height = w.height || Math.round(mh * 0.6);

            out.push({
                id: w.id,
                address: String(w.id),
                appId: w.appId,
                class: w.appId,
                title: w.title,
                workspace: w.workspace ? { id: -1, name: w.workspace } : (isUmbriel ? null : (mon?.activeWorkspace ?? null)),
                monitor: mon,
                x,
                y,
                width,
                height,
                at: [x, y],
                size: [width, height],
                floating: w.floating,
                fullscreen: wl?.fullscreen ?? w.fullscreen,
                maximized: wl?.maximized ?? w.maximized,
                minimized: wl?.minimized ?? w.minimized,
                pinned: w.pinned,
                onActiveWorkspace: w.onActiveWorkspace ?? true,
                focused: w.focused || (wl?.activated ?? false),
                activated: w.focused || (wl?.activated ?? false),
                hidden: w.minimized,
                mapped: true,
                focusHistoryID: w.focused ? 0 : i + 1,
                wayland: wl
            });
        }

        // If `umbriel windows` returned nothing (e.g. socket unavailable),
        // synthesize entries from Wayland ToplevelManager so previews/tiles work.
        if (out.length === 0) {
            for (let i = 0; i < wlList.length; i++) {
                const wl = wlList[i];
                const mon = wl.screens?.length ? monitorFor(wl.screens[0]) : focusedMonitor;
                const mw = mon ? Math.round(mon.width / (mon.scale || 1)) : 1920;
                const mh = mon ? Math.round(mon.height / (mon.scale || 1)) : 1080;
                const mx = mon?.x ?? 0;
                const my = mon?.y ?? 0;
                const x = mx + 40 + (i % 4) * 32;
                const y = my + 40 + (i % 4) * 24;
                const width = Math.round(mw * 0.45);
                const height = Math.round(mh * 0.6);
                out.push({
                    id: String(i + 1),
                    address: String(i + 1),
                    appId: wl.appId ?? "",
                    class: wl.appId ?? "",
                    title: wl.title ?? "",
                    workspace: mon?.activeWorkspace ?? null,
                    monitor: mon,
                    x,
                    y,
                    width,
                    height,
                    at: [x, y],
                    size: [width, height],
                    floating: false,
                    fullscreen: wl.fullscreen,
                    maximized: wl.maximized,
                    minimized: wl.minimized,
                    pinned: false,
                    focused: wl.activated,
                    activated: wl.activated,
                    hidden: wl.minimized,
                    mapped: true,
                    focusHistoryID: wl.activated ? 0 : i + 1,
                    wayland: wl
                });
            }
        }

        _windowList = out;
    }

    function _parseWindows(text: string): list<var> {
        const list = [];
        for (const raw of text.split("\n")) {
            let line = raw.trim();
            if (!line)
                continue;
            // Format: `<id> <app_id>: <title> [<tile/flags>] [Xwayland] [xdg_tag=...] [content_type=...] [scratchpad=...] [minimized] (focused)`
            const focused = /\(focused\)\s*$/.test(line);
            line = line.replace(/\s*\(focused\)\s*$/, "");

            let minimized = false;
            let scratchpad = "";
            let extraFlags = "";
            // Strip known trailing bracketed tags from the right before matching the primary `[...]` block.
            while (true) {
                const tag = line.match(/\s+(\[(?:minimized|Xwayland|xdg_tag=[^\]]*|content_type=[^\]]*|scratchpad=[^\]]*)\])\s*$/i);
                if (!tag)
                    break;
                const t = tag[1].toLowerCase();
                if (t === "[minimized]")
                    minimized = true;
                else if (t.startsWith("[scratchpad="))
                    scratchpad = tag[1].slice(12, -1);
                else
                    extraFlags += " " + t;
                line = line.slice(0, line.length - tag[0].length);
            }

            const head = line.match(/^(\S+)\s+([^:\s]+):\s*(.*)$/);
            const tabParts = line.split("\t");
            let id = "";
            let appId = "";
            let title = "";
            let mainFlags = "";
            let onActive = true;
            if (head) {
                id = head[1];
                appId = head[2].trim();
                title = head[3];
            } else if (tabParts.length >= 2) {
                onActive = tabParts[0].startsWith("*");
                appId = tabParts[0].replace(/^\*/, "").trim();
                id = appId;
                title = tabParts.slice(1).join("\t");
            } else {
                continue;
            }
            const tail = title.match(/^(.*?)\s*\[([^\]]*)\]\s*$/);
            if (tail) {
                title = tail[1];
                mainFlags = tail[2];
            }
            const flags = (mainFlags + " " + extraFlags).toLowerCase();
            const wsMatch = mainFlags.match(/ws=([^\s,\]]+)/i);
            const geom = mainFlags.match(/(\d+)x(\d+)\+(-?\d+)\+(-?\d+)/);
            let gx = undefined, gy = undefined, gw = undefined, gh = undefined, outName = "";
            if (geom) {
                gw = parseInt(geom[1]);
                gh = parseInt(geom[2]);
                gx = parseInt(geom[3]);
                gy = parseInt(geom[4]);
                let m = monitors.find(mon => gx >= mon.x && gx < mon.x + mon.width && gy >= mon.y && gy < mon.y + mon.height)
                    ?? monitors.find(mon => gx >= mon.x && gx < mon.x + mon.width);
                if (!m && monitors.length > 0) {
                    const sorted = monitors.slice().sort((a, b) => a.x - b.x);
                    m = gx < sorted[0].x ? sorted[0] : sorted[sorted.length - 1];
                }
                if (m)
                    outName = m.name;
            }
            list.push({
                id,
                appId,
                title: title.trim(),
                workspace: wsMatch ? wsMatch[1] : "",
                scratchpad,
                output: outName,
                x: gx,
                y: gy,
                width: gw,
                height: gh,
                onActiveWorkspace: onActive,
                focused,
                minimized: minimized || !!scratchpad,
                floating: flags.includes("float"),
                fullscreen: flags.includes("fullscreen"),
                maximized: flags.includes("maximized"),
                pinned: flags.includes("pinned")
            });
        }
        return list;
    }

    function _parseNiriOutputs(text: string): list<var> {
        try {
            const obj = JSON.parse(text);
            const entries = Array.isArray(obj) ? obj : Object.values(obj);
            const out = [];
            for (const o of entries) {
                if (!o || !o.name)
                    continue;
                const modes = (o.modes ?? []).map(m => `${m.width}x${m.height}@${((m.refresh_rate ?? 60000) / 1000).toFixed(2)}Hz`);
                const curMode = (o.current_mode !== null && o.current_mode !== undefined && o.modes?.[o.current_mode]) ? o.modes[o.current_mode] : null;
                const log = o.logical ?? {};
                const phys = o.physical_size ?? [0, 0];
                const tStr = String(log.transform ?? "Normal").toLowerCase();
                const tr = tStr.includes("90") ? 1 : tStr.includes("180") ? 2 : tStr.includes("270") ? 3 : 0;
                const ws = _workspaceList.find(w => w.output === o.name && (w.active || w.focused));
                out.push({
                    name: o.name,
                    make: o.make ?? "",
                    model: o.model ?? "",
                    description: `${o.make ?? ""} ${o.model ?? ""}`.trim() || o.name,
                    x: log.x ?? 0,
                    y: log.y ?? 0,
                    width: curMode?.width ?? log.width ?? 1920,
                    height: curMode?.height ?? log.height ?? 1080,
                    scale: log.scale ?? 1,
                    refreshRate: curMode ? (curMode.refresh_rate / 1000) : 60,
                    transform: tr,
                    physicalWidth: phys[0] ?? 0,
                    physicalHeight: phys[1] ?? 0,
                    vrr: !!o.vrr_enabled,
                    availableModes: modes,
                    currentFormat: "",
                    focused: !!(ws?.focused),
                    hdr: false,
                    hdrActive: false,
                    hdrState: "off",
                    activeWorkspaceName: ws?.name ?? ""
                });
            }
            return out;
        } catch (e) {
            return [];
        }
    }

    function _parseNiriWorkspaces(text: string): list<var> {
        try {
            const arr = JSON.parse(text);
            if (!Array.isArray(arr))
                return [];
            return arr.map(w => ({
                id: w.id ?? w.idx ?? 0,
                idx: w.idx ?? 0,
                name: w.name ? String(w.name) : String(w.idx ?? w.id ?? ""),
                output: w.output ?? "",
                focused: !!w.is_focused,
                active: !!w.is_active,
                windows: 0,
                hasFullscreen: false
            }));
        } catch (e) {
            return [];
        }
    }

    function _parseNiriWindows(text: string): list<var> {
        try {
            const arr = JSON.parse(text);
            if (!Array.isArray(arr))
                return [];
            return arr.map(w => {
                const ws = _workspaceList.find(x => x.id === w.workspace_id);
                return {
                    id: String(w.id ?? ""),
                    appId: w.app_id ?? "",
                    title: w.title ?? "",
                    workspace: ws?.name ?? "",
                    scratchpad: "",
                    output: ws?.output ?? "",
                    focused: !!w.is_focused,
                    minimized: false,
                    floating: !!w.is_floating,
                    fullscreen: false,
                    maximized: false,
                    pinned: false
                };
            });
        } catch (e) {
            return [];
        }
    }

    Component.onCompleted: refreshAll()

    onFocusedMonitorChanged: {
        if (focusedMonitor?.name)
            ShellState.touchScreen(focusedMonitor.name);
    }

    Connections {
        target: ToplevelManager

        function onActiveToplevelChanged(): void {
            const scr = ToplevelManager.activeToplevel?.screens?.[0]?.name ?? "";
            if (scr)
                ShellState.touchScreen(scr);
            debounce.restart();
        }
    }

    Connections {
        target: ToplevelManager.toplevels

        function onValuesChanged(): void {
            debounce.restart();
        }
    }

    Timer {
        id: debounce

        interval: 40
        onTriggered: root.refreshAll()
    }

    function _parseHyprOutputs(text: string): list<var> {
        try {
            const arr = JSON.parse(text);
            if (!Array.isArray(arr))
                return [];
            return arr.map(m => ({
                name: m.name ?? "",
                make: m.make ?? "",
                model: m.model ?? "",
                description: m.description ?? m.name ?? "",
                x: m.x ?? 0,
                y: m.y ?? 0,
                width: m.width ?? 1920,
                height: m.height ?? 1080,
                scale: m.scale ?? 1,
                refreshRate: m.refreshRate ?? 60,
                transform: m.transform ?? 0,
                physicalWidth: m.physicalWidth ?? 0,
                physicalHeight: m.physicalHeight ?? 0,
                vrr: !!m.vrr,
                availableModes: m.availableModes ?? [],
                currentFormat: m.currentFormat ?? "",
                focused: !!m.focused,
                hdr: false,
                hdrActive: false,
                hdrState: "off",
                activeWorkspaceName: String(m.activeWorkspace?.name ?? m.activeWorkspace?.id ?? "")
            }));
        } catch (e) {
            return [];
        }
    }

    function _parseHyprWorkspaces(text: string): list<var> {
        try {
            const arr = JSON.parse(text);
            if (!Array.isArray(arr))
                return [];
            const focusedNames = {};
            for (const m of _outputList) {
                if (m.focused && m.activeWorkspaceName)
                    focusedNames[m.activeWorkspaceName] = true;
            }
            return arr
                .filter(w => (w.id ?? 0) > 0)
                .sort((a, b) => (a.id ?? 0) - (b.id ?? 0))
                .map(w => ({
                    id: w.id ?? 0,
                    name: String(w.name ?? w.id ?? ""),
                    output: w.monitor ?? "",
                    focused: !!focusedNames[String(w.name ?? w.id ?? "")],
                    windows: w.windows ?? 0,
                    hasFullscreen: !!w.hasfullscreen
                }));
        } catch (e) {
            return [];
        }
    }

    function _parseHyprWindows(text: string): list<var> {
        try {
            const arr = JSON.parse(text);
            if (!Array.isArray(arr))
                return [];
            return arr.map(c => ({
                id: String(c.address ?? ""),
                appId: c.class ?? c.initialClass ?? "",
                title: c.title ?? "",
                workspace: String(c.workspace?.name ?? c.workspace?.id ?? ""),
                scratchpad: "",
                output: c.monitor ?? "",
                x: c.at?.[0] ?? 0,
                y: c.at?.[1] ?? 0,
                width: c.size?.[0] ?? 0,
                height: c.size?.[1] ?? 0,
                focused: c.focusHistoryID === 0,
                minimized: false,
                floating: !!c.floating,
                fullscreen: !!c.fullscreen,
                maximized: false,
                pinned: !!c.pinned
            }));
        } catch (e) {
            return [];
        }
    }

    Process {
        id: outputsProc

        command: root.isHyprland ? ["hyprctl", "-j", "monitors"] : root.isNiri ? ["niri", "msg", "-j", "outputs"] : root.isUmbriel ? ["umbriel", "outputs"] : ["true"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.isHyprland)
                    root._outputList = root._parseHyprOutputs(text);
                else if (root.isNiri)
                    root._outputList = root._parseNiriOutputs(text);
                else if (root.isUmbriel)
                    root._outputList = root._parseOutputs(text);
            }
        }
    }

    Process {
        id: workspacesProc

        command: root.isHyprland ? ["hyprctl", "-j", "workspaces"] : root.isNiri ? ["niri", "msg", "-j", "workspaces"] : root.isUmbriel ? ["umbriel", "workspaces"] : ["true"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.isHyprland)
                    root._workspaceList = root._parseHyprWorkspaces(text);
                else if (root.isNiri)
                    root._workspaceList = root._parseNiriWorkspaces(text);
                else if (root.isUmbriel && !root._umbrielHasWindowCounts)
                    root._workspaceList = root._parseWorkspaces(text);
            }
        }
    }

    Process {
        id: windowsProc

        command: root.isHyprland ? ["hyprctl", "-j", "clients"] : root.isNiri ? ["niri", "msg", "-j", "windows"] : root.isUmbriel ? ["umbriel", "windows"] : ["true"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.isHyprland)
                    root._rebuildWindows(root._parseHyprWindows(text));
                else if (root.isNiri)
                    root._rebuildWindows(root._parseNiriWindows(text));
                else if (root.isUmbriel && !root._umbrielHasJsonWindows)
                    root._rebuildWindows(root._parseWindows(text));
                else
                    root._rebuildWindows([]);
            }
        }
    }

    Socket {
        id: hyprSocket

        connected: root.isHyprland && Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") !== ""
        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/hypr/${Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")}/.socket2.sock`
        parser: SplitParser {
            onRead: line => {
                const idx = line.indexOf(">>");
                const evName = idx > 0 ? line.slice(0, idx) : line;
                root.rawEvent({ event: evName, data: idx > 0 ? line.slice(idx + 2) : "" });
                debounce.restart();
            }
        }
    }

    Process {
        id: subscriber

        running: root.isNiri || root.isUmbriel
        command: root.isNiri ? ["niri", "msg", "-j", "event-stream"] : ["umbriel", "subscribe", "windows,workspaces,outputs,overview"]
        stdout: SplitParser {
            onRead: line => {
                if (!line.trim())
                    return;
                try {
                    const ev = JSON.parse(line);
                    root.rawEvent(ev);
                    if (root.isUmbriel && ev && ev.event && Array.isArray(ev.data)) {
                        if (ev.event === "outputs") {
                            root._outputList = ev.data.map(o => {
                                const curMode = (o.modes ?? []).find(m => m.current) ?? (o.modes ?? [])[0] ?? null;
                                const ls = o.logical_size ?? {};
                                const pos = o.position ?? {};
                                const phys = o.physical_size ?? {};
                                const tStr = String(o.transform ?? "normal").toLowerCase();
                                const tr = tStr.includes("90") ? 1 : tStr.includes("180") ? 2 : tStr.includes("270") ? 3 : 0;
                                return {
                                    name: o.name ?? "",
                                    make: o.make ?? "",
                                    model: o.model ?? "",
                                    description: o.description ?? "",
                                    x: pos.x ?? 0,
                                    y: pos.y ?? 0,
                                    width: curMode?.width ?? ls.width ?? 1920,
                                    height: curMode?.height ?? ls.height ?? 1080,
                                    scale: o.scale ?? 1,
                                    refreshRate: curMode ? (curMode.refresh_mhz / 1000) : 60,
                                    transform: tr,
                                    physicalWidth: phys.width_mm ?? 0,
                                    physicalHeight: phys.height_mm ?? 0,
                                    vrr: !!o.adaptive_sync,
                                    availableModes: (o.modes ?? []).map(m => `${m.width}x${m.height}@${((m.refresh_mhz ?? 60000) / 1000).toFixed(2)}Hz`),
                                    currentFormat: "",
                                    focused: !!o.focused,
                                    hdr: !!o.hdr_active,
                                    hdrActive: !!o.hdr_active,
                                    hdrState: o.hdr_active ? "on" : "off",
                                    activeWorkspaceName: o.active_workspace ?? ""
                                };
                            });
                            root.refreshWindows();
                            return;
                        }
                        if (ev.event === "workspaces") {
                            root._umbrielHasWindowCounts = true;
                            root._workspaceList = ev.data.map(w => ({
                                id: w.id ?? w.index ?? 0,
                                idx: w.index !== undefined ? Number(w.index) : undefined,
                                name: String(w.id ?? w.name ?? ""),
                                output: w.output ?? "",
                                focused: !!(w.focused || w.active),
                                windows: w.window_count ?? 0,
                                hasFullscreen: false
                            }));
                            return;
                        }
                        if (ev.event === "windows") {
                            root._umbrielHasJsonWindows = true;
                            root._rebuildWindows(ev.data.map(w => ({
                                id: String(w.id ?? ""),
                                appId: w.app_id ?? "",
                                title: w.title ?? "",
                                workspace: w.workspace ?? "",
                                scratchpad: w.scratchpad ?? "",
                                output: w.output ?? "",
                                x: w.x,
                                y: w.y,
                                width: w.w,
                                height: w.h,
                                onActiveWorkspace: w.active !== undefined ? !!w.active : undefined,
                                focused: !!(w.active && w.focused),
                                minimized: !!(w.minimized || w.scratchpad),
                                floating: !!w.floating,
                                fullscreen: !!w.fullscreen,
                                maximized: !!w.maximized,
                                pinned: !!w.pinned
                            })));
                            return;
                        }
                    }
                } catch (e) {}
                debounce.restart();
            }
        }
        onExited: {
            if (root.isNiri || root.isUmbriel)
                restartSub.restart();
        }
    }

    Timer {
        id: restartSub

        interval: 2000
        onTriggered: {
            if (root.isNiri || root.isUmbriel)
                subscriber.running = true;
        }
    }
}
