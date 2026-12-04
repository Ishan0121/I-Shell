pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import "../config"

// Notification daemon: live popups with countdown/hover-pause, rules,
// markup sanitization, live updates, sender window focus, and persistent history.
Singleton {
    id: root

    property var list: []        // newest first
    property var popups: []      // active popup keys, newest first
    property var popupMeta: ({}) // key -> { duration, elapsed, paused, progress }
    property var hovered: ({})
    property int minuteTick: 0
    readonly property int unread: list.filter(e => !e.read).length
    readonly property bool dnd: ShellState.dnd
    readonly property bool quiet: dnd || GameMode.enabled
    readonly property string dir: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/i-shell`
    property bool loaded: false
    property string conflictDaemon: ""
    property int _seq: 0
    property var _pendingRebinds: []
    property var _watchers: ({})

    function escapeHtml(t: string): string {
        if (!t)
            return "";
        return String(t)
            .replace(/&(?!amp;|lt;|gt;|quot;|apos;|#\d+;|#x[0-9a-fA-F]+;)/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;");
    }

    // Preserve safe freedesktop notification markup (<b>, <i>, <u>, <br>, <a href=...>)
    // while escaping stray '&' and invalid '<...>' tokens so Qt Text.StyledText never drops text.
    function sanitizeBody(text: string): string {
        if (!text)
            return "";
        const parts = String(text).split(/(<[^>]+>)/);
        let out = "";
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i];
            if (/^<\/?(?:b|i|u)>\s*$/i.test(p)) {
                out += p.trim().toLowerCase();
            } else if (/^<br\s*\/?>$/i.test(p)) {
                out += "<br/>";
            } else if (/^<\/a>$/i.test(p)) {
                out += "</a>";
            } else {
                const am = p.match(/^<a\s+href\s*=\s*(?:"([^"]*)"|'([^']*)')\s*>$/i);
                if (am) {
                    const href = escapeHtml(am[1] ?? am[2] ?? "");
                    out += `<a href="${href}">`;
                } else {
                    out += escapeHtml(p);
                }
            }
        }
        return out;
    }

    function timeout(entry): int {
        if (Config.notifications.respectExpireTimeout) {
            if (entry.expireTimeout === 0)
                return 0;
            if (entry.expireTimeout > 0)
                return Math.round(entry.expireTimeout);
        }
        if (entry.urgency === NotificationUrgency.Critical)
            return Config.notifications.criticalTimeout;
        if (entry.urgency === NotificationUrgency.Low)
            return Config.notifications.lowTimeout;
        return Config.notifications.timeout;
    }

    function _matchPattern(pat: string, hay: string, exactApp = false): bool {
        if (!pat)
            return false;
        if (pat.length >= 3 && pat.startsWith("/") && pat.endsWith("/")) {
            try {
                return new RegExp(pat.slice(1, -1), "i").test(hay);
            } catch (e) {
                return false;
            }
        }
        if (pat.includes("*")) {
            try {
                const reStr = pat.replace(/[.+?^${}()|[\]\\]/g, "\\$&").replace(/\*/g, ".*");
                return new RegExp(exactApp ? `^${reStr}$` : reStr, "i").test(hay);
            } catch (e) {
                return exactApp
                    ? hay.toLowerCase() === pat.toLowerCase()
                    : hay.toLowerCase().includes(pat.toLowerCase());
            }
        }
        return exactApp
            ? hay.toLowerCase() === pat.toLowerCase()
            : hay.toLowerCase().includes(pat.toLowerCase());
    }

    function evaluateRule(appName: string, desktopEntry: string, summary: string, body: string): string {
        const rules = Config.notifications.rules ?? [];
        const hayAll = [appName || "", summary || "", body || ""].join(" ");
        for (let i = 0; i < rules.length; i++) {
            const r = rules[i];
            const pat = (r?.pattern || "").trim();
            if (!pat)
                continue;
            let matched = false;
            if ((r?.field || "") === "app") {
                matched = _matchPattern(pat, appName || "", true)
                    || (desktopEntry !== "" && _matchPattern(pat, desktopEntry, true));
            } else {
                matched = _matchPattern(pat, hayAll, false);
            }
            if (matched) {
                const act = (r.action || "mute").toLowerCase();
                if (act === "block" || act === "hide" || act === "mute")
                    return act;
                return "mute";
            }
        }
        return "";
    }

    function addRule(pattern: string, action = "mute", field = ""): void {
        const p = (pattern || "").trim();
        if (!p)
            return;
        const cur = (Config.notifications.rules ?? []).slice();
        const exists = cur.some(r =>
            (r.pattern || "").toLowerCase() === p.toLowerCase()
            && (r.field || "") === field
        );
        if (!exists) {
            const rule = field ? { pattern: p, action, field } : { pattern: p, action };
            cur.push(rule);
            Config.setValue("notifications", "rules", cur);
            Toast.showNotice("Notification rule added", `${p} (${action})`, "notifications_off");
        }
    }

    function removeRule(idx: int): void {
        const cur = (Config.notifications.rules ?? []).slice();
        if (idx >= 0 && idx < cur.length) {
            cur.splice(idx, 1);
            Config.setValue("notifications", "rules", cur);
        }
    }

    function find(key: string): var {
        return list.find(e => e.key === key) ?? null;
    }

    function popupProgress(key: string): real {
        return popupMeta[key]?.progress ?? 1.0;
    }

    function popupDuration(key: string): int {
        return popupMeta[key]?.duration ?? 0;
    }

    function update(key: string, patch): void {
        list = list.map(e => e.key === key ? Object.assign({}, e, patch) : e);
        save.restart();
    }

    function plainText(entry): string {
        const body = (entry.body ?? "")
            .replace(/<br\s*\/?>/gi, "\n")
            .replace(/<[^>]+>/g, "")
            .replace(/&lt;/g, "<")
            .replace(/&gt;/g, ">")
            .replace(/&quot;/g, '"')
            .replace(/&#39;|&apos;/g, "'")
            .replace(/&amp;/g, "&");
        return [entry.summary ?? "", body].filter(t => t !== "").join("\n");
    }

    function copy(entry): void {
        Quickshell.execDetached(["wl-copy", "--", plainText(entry)]);
        Toast.showNotice("Notification copied", entry.summary || entry.appName || "", "content_copy");
    }

    function iconSource(entry): string {
        const icon = entry.appIcon ?? "";
        if (icon === "")
            return entry.desktopEntry ? Quickshell.iconPath(entry.desktopEntry, true) || "" : "";
        if (icon.startsWith("/") || icon.startsWith("file://") || icon.startsWith("image://"))
            return icon;
        return Quickshell.iconPath(icon, true) || "";
    }

    function _attachWatcher(key: string, n: Notification): void {
        _detachWatcher(key);
        const w = watcherComp.createObject(root, { key, notif: n });
        if (w)
            _watchers[key] = w;
    }

    function _detachWatcher(key: string): void {
        const w = _watchers[key];
        if (w) {
            delete _watchers[key];
            w.destroy();
        }
    }

    function _rebindNotification(n: Notification): void {
        const appName = n.appName || n.desktopEntry || "Notification";
        const match = list.find(e => !e.notif && e.appName === appName && e.summary === (n.summary ?? "") && e.body === (n.body ?? ""));
        if (match) {
            const k = match.key;
            update(k, { notif: n, id: n.id });
            _attachWatcher(k, n);
            n.closed.connect(() => root.onClosed(k));
        }
    }

    function _reconcileRebinds(): void {
        if (_pendingRebinds.length === 0)
            return;
        const pending = _pendingRebinds.slice();
        _pendingRebinds = [];
        for (const n of pending)
            _rebindNotification(n);
    }

    function add(n: Notification): void {
        conflictDaemon = "";
        n.tracked = true;
        const appName = n.appName || n.desktopEntry || "Notification";

        // Re-emitted on Quickshell reload: rebind live object without re-popping
        if (n.lastGeneration) {
            if (!root.loaded)
                _pendingRebinds = [..._pendingRebinds, n];
            else
                _rebindNotification(n);
            return;
        }

        const rule = evaluateRule(appName, n.desktopEntry ?? "", n.summary ?? "", n.body ?? "");
        if (rule === "block") {
            n.dismiss();
            return;
        }

        // Replace live notification with same server id
        const existing = list.findIndex(e => e.notif && e.id === n.id);
        const key = existing >= 0 ? list[existing].key : `${Date.now()}-${++_seq}-${n.id}`;
        const entry = {
            key,
            id: n.id,
            appName,
            appIcon: n.appIcon ?? "",
            desktopEntry: n.desktopEntry ?? "",
            summary: n.summary ?? "",
            body: n.body ?? "",
            bodyRich: sanitizeBody(n.body ?? ""),
            image: n.image ?? "",
            urgency: n.urgency,
            expireTimeout: n.expireTimeout,
            time: Date.now(),
            actions: (n.actions ?? []).map(a => ({ id: a.identifier, text: a.text })),
            hasInlineReply: !!n.hasInlineReply,
            replyPlaceholder: n.inlineReplyPlaceholder ?? "",
            transient: !!n.transient,
            read: false,
            notif: n
        };

        // Deduplicate identical active popup content
        if (existing < 0) {
            const dup = popups.find(pk => {
                const pe = find(pk);
                return pe && pe.appName === entry.appName && pe.summary === entry.summary && pe.body === entry.body;
            });
            if (dup)
                hidePopup(dup);
        }

        list = existing >= 0
            ? list.map((e, i) => i === existing ? entry : e)
            : [entry, ...list].slice(0, Config.notifications.maxHistory);

        if (existing < 0) {
            _attachWatcher(key, n);
            n.closed.connect(() => root.onClosed(key));
        }

        if (!quiet && rule !== "hide" && rule !== "mute") {
            if (existing < 0)
                Sound.playNotification(entry.urgency, entry.appName);
            const nextPopups = [key, ...popups.filter(k => k !== key)];
            // Cap simultaneous visible popups at 5; overflow stays in history
            const overflow = nextPopups.slice(5);
            for (const ok of overflow)
                _dropPopupState(ok);
            popups = nextPopups.slice(0, 5);

            const dur = timeout(entry);
            const metaCopy = Object.assign({}, popupMeta);
            metaCopy[key] = {
                duration: dur,
                elapsed: 0,
                paused: !!hovered[key],
                progress: 1.0
            };
            popupMeta = metaCopy;
        }
        save.restart();
    }

    function _syncFromLive(key: string): void {
        const e = find(key);
        const n = e?.notif;
        if (!e || !n)
            return;
        const appName = n.appName || n.desktopEntry || "Notification";
        const body = n.body ?? "";
        update(key, {
            appName,
            appIcon: n.appIcon ?? "",
            desktopEntry: n.desktopEntry ?? "",
            summary: n.summary ?? "",
            body,
            bodyRich: sanitizeBody(body),
            image: n.image ?? "",
            urgency: n.urgency,
            actions: (n.actions ?? []).map(a => ({ id: a.identifier, text: a.text })),
            hasInlineReply: !!n.hasInlineReply,
            replyPlaceholder: n.inlineReplyPlaceholder ?? ""
        });
    }

    function _dropPopupState(key: string): void {
        if (popupMeta[key] !== undefined) {
            const m = Object.assign({}, popupMeta);
            delete m[key];
            popupMeta = m;
        }
        if (hovered[key] !== undefined) {
            const h = Object.assign({}, hovered);
            delete h[key];
            hovered = h;
        }
    }

    function onClosed(key: string): void {
        _detachWatcher(key);
        popups = popups.filter(p => p !== key);
        _dropPopupState(key);
        const e = find(key);
        if (e?.transient)
            list = list.filter(x => x.key !== key);
        else if (e)
            update(key, { notif: null });
    }

    function hidePopup(key: string, expired = false): void {
        popups = popups.filter(p => p !== key);
        _dropPopupState(key);
        const e = find(key);
        if (expired && e?.notif) {
            e.notif.expire();
        } else if (e?.transient) {
            if (e.notif)
                e.notif.dismiss();
            list = list.filter(x => x.key !== key);
        }
    }

    function dismiss(key: string): void {
        const e = find(key);
        popups = popups.filter(p => p !== key);
        _dropPopupState(key);
        if (e?.notif)
            e.notif.dismiss();
        else
            list = list.filter(x => x.key !== key);
        save.restart();
    }

    function dismissAllPopups(): void {
        const keys = popups.slice();
        popups = [];
        popupMeta = ({});
        hovered = ({});
        for (const k of keys) {
            const e = find(k);
            if (e?.transient) {
                if (e.notif)
                    e.notif.dismiss();
                list = list.filter(x => x.key !== k);
            }
        }
    }

    function dismissOldestPopup(): void {
        if (popups.length > 0)
            hidePopup(popups[popups.length - 1]);
    }

    function remove(key: string): void {
        _detachWatcher(key);
        const e = find(key);
        if (e?.notif)
            e.notif.dismiss();
        list = list.filter(x => x.key !== key);
        popups = popups.filter(p => p !== key);
        _dropPopupState(key);
        save.restart();
    }

    function clearAll(): void {
        for (const k of Object.keys(_watchers))
            _detachWatcher(k);
        for (const e of list)
            if (e.notif)
                e.notif.dismiss();
        list = [];
        popups = [];
        popupMeta = ({});
        hovered = ({});
        save.restart();
    }

    function markRead(key: string): void {
        const e = find(key);
        if (e && !e.read)
            update(key, { read: true });
    }

    function markAllRead(): void {
        if (unread === 0)
            return;
        list = list.map(e => e.read ? e : Object.assign({}, e, { read: true }));
        save.restart();
    }

    function invoke(key: string, actionId: string): void {
        const e = find(key);
        const a = e?.notif?.actions?.find(x => x.identifier === actionId);
        if (a)
            a.invoke();
        markRead(key);
        hidePopup(key);
    }

    function focusSenderWindow(appName: string, desktopEntry = ""): bool {
        const terms = [desktopEntry, appName]
            .map(s => (s || "").toLowerCase().replace(/\.desktop$/, "").replace(/\s+/g, ""))
            .filter(s => s !== "" && s !== "notification");
        if (terms.length === 0)
            return false;

        const wls = Array.from(ToplevelManager.toplevels.values);
        for (const wl of wls) {
            const appId = (wl.appId || "").toLowerCase();
            const seg = appId.split(".").pop() || "";
            if (terms.some(t => appId === t || seg === t || appId.includes(t) || t.includes(seg))) {
                wl.activate();
                return true;
            }
        }
        const uw = Compositor.toplevels.find(u => {
            const appId = (u.appId || "").toLowerCase();
            const seg = appId.split(".").pop() || "";
            return terms.some(t => appId === t || seg === t || appId.includes(t) || t.includes(seg));
        });
        if (uw) {
            Compositor.focusWindow(uw.address);
            return true;
        }
        return false;
    }

    function reply(key: string, text: string): void {
        const e = find(key);
        if (e?.notif?.hasInlineReply)
            e.notif.sendInlineReply(text);
        markRead(key);
        hidePopup(key);
    }

    function setHovered(key: string, on: bool): void {
        if (on && !popups.includes(key))
            return;
        const copy = Object.assign({}, hovered);
        if (on)
            copy[key] = true;
        else
            delete copy[key];
        hovered = copy;

        if (popupMeta[key] !== undefined) {
            const metaCopy = Object.assign({}, popupMeta);
            metaCopy[key] = Object.assign({}, metaCopy[key], { paused: on });
            popupMeta = metaCopy;
        }
    }

    Component {
        id: watcherComp

        Connections {
            property string key
            property Notification notif

            target: notif
            function onSummaryChanged(): void { root._syncFromLive(key); }
            function onBodyChanged(): void { root._syncFromLive(key); }
            function onAppIconChanged(): void { root._syncFromLive(key); }
            function onImageChanged(): void { root._syncFromLive(key); }
            function onActionsChanged(): void { root._syncFromLive(key); }
            function onUrgencyChanged(): void { root._syncFromLive(key); }
        }
    }

    // Single lightweight 50ms tick drives progress bars + auto-expiry for all popups
    Timer {
        id: tickTimer

        interval: 50
        repeat: true
        running: root.popups.length > 0
        onTriggered: {
            const expired = [];
            const nextMeta = Object.assign({}, root.popupMeta);
            let changed = false;

            for (const k of root.popups) {
                const m = nextMeta[k];
                if (!m || m.duration <= 0 || m.paused || root.hovered[k])
                    continue;
                const elapsed = m.elapsed + interval;
                const progress = Math.max(0, 1.0 - elapsed / m.duration);
                if (elapsed >= m.duration) {
                    expired.push(k);
                } else {
                    nextMeta[k] = Object.assign({}, m, { elapsed, progress });
                    changed = true;
                }
            }

            if (changed)
                root.popupMeta = nextMeta;
            for (const k of expired)
                root.hidePopup(k, true);
        }
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.list.length > 0
        onTriggered: root.minuteTick++
    }

    NotificationServer {
        keepOnReload: true
        actionsSupported: true
        actionIconsSupported: false
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: false
        imageSupported: true
        inlineReplySupported: true
        persistenceSupported: true
        onNotification: n => root.add(n)
    }

    Timer {
        id: save

        interval: 800
        onTriggered: {
            if (!root.loaded)
                return;
            const data = root.list.filter(e => !e.transient).map(e => {
                const copy = Object.assign({}, e);
                delete copy.notif;
                return copy;
            });
            file.setText(JSON.stringify(data));
        }
    }

    FileView {
        id: file

        path: root.dir + "/notifications.json"
        printErrors: false
        onLoaded: {
            try {
                const data = JSON.parse(text())
                    .filter(e => e.key)
                    .map(e => Object.assign({}, e, {
                        notif: null,
                        bodyRich: root.sanitizeBody(e.body ?? "")
                    }));
                root.list = [...root.list, ...data.filter(e => !root.list.some(x => x.key === e.key))]
                    .slice(0, Config.notifications.maxHistory);
            } catch (e) {
                console.warn("Notifs: cannot parse notifications.json:", e);
            }
            root.loaded = true;
            root._reconcileRebinds();
        }
        onLoadFailed: {
            root.loaded = true;
            root._reconcileRebinds();
        }
    }

    function checkConflict(): void {
        if (!conflictProc.running)
            conflictProc.running = true;
    }

    Process {
        id: conflictProc

        command: ["sh", "-c", "pid=$(busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetConnectionUnixProcessID s org.freedesktop.Notifications 2>/dev/null | awk '{print $2}'); [ -n \"$pid\" ] && [ \"$pid\" != \"$PPID\" ] && ps -p \"$pid\" -o pid=,comm= 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = text.trim();
                if (!line) {
                    root.conflictDaemon = "";
                    return;
                }
                const parts = line.split(/\s+/);
                const comm = parts.slice(1).join(" ");
                root.conflictDaemon = comm && !comm.includes("qs") && !comm.includes("quickshell") ? comm : "";
            }
        }
    }

    Component.onCompleted: {
        Quickshell.execDetached(["mkdir", "-p", dir]);
        checkConflict();
    }

    IpcHandler {
        target: "notifs"

        function clear(): void {
            root.clearAll();
        }

        function dismissAll(): void {
            root.dismissAllPopups();
        }

        function dismissOldest(): void {
            root.dismissOldestPopup();
        }

        function toggleDnd(): void {
            ShellState.toggle("dnd");
            Toast.showNotice(
                ShellState.dnd ? "Do Not Disturb enabled" : "Do Not Disturb disabled",
                ShellState.dnd ? "Popups are silenced" : "Popups will be shown",
                ShellState.dnd ? "notifications_off" : "notifications"
            );
        }

        function enableDnd(): void {
            ShellState.set("dnd", true);
        }

        function disableDnd(): void {
            ShellState.set("dnd", false);
        }

        function dnd(): bool {
            return root.dnd;
        }

        function unreadCount(): int {
            return root.unread;
        }

        function count(): int {
            return root.list.length;
        }

        function popupCount(): int {
            return root.popups.length;
        }

        function markRead(): void {
            root.markAllRead();
        }

        function muteApp(app: string): void {
            root.addRule(app, "mute", "app");
        }

        function test(): void {
            Quickshell.execDetached(["notify-send", "-a", "I-Shell", "-i", "notifications", "Notification Test", "Desktop notifications are active and working."]);
        }
    }
}
