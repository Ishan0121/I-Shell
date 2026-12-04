pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// Events and tasks. Local ICS collections / events.json under `dir` and, when
// `calendar.url` is set, a CalDAV server (Radicale) are read through the
// i-shell-calendar helper for the months around now; task changes go back
// the same way. The helper keeps the last good server answer in a cache so a
// dead network still shows something (`cached` + `error` say so).
Singleton {
    id: root

    property list<var> events: []
    property list<var> todos: []
    property list<var> lists: []
    property list<string> localFiles: []
    // open tasks with a due date, shaped like events so the month grid and the
    // agenda can draw them; `task` marks them for a different look
    readonly property list<var> dueTasks: todos.filter(t => !t.done && t.d).map(t => {
        const due = t.d;
        return {
            id: t.id,
            title: t.title,
            s: due,
            e: t.allDay ? new Date(due.getFullYear(), due.getMonth(), due.getDate() + 1) : due,
            allDay: t.allDay,
            colour: t.colour,
            location: "",
            task: true
        };
    })
    property var eventMap: ({})   // "yyyy-MM-dd" -> events touching that day
    property var _notified: ({})  // "yyyy-MM-dd:id:kind" -> true
    property string _notifiedDay: ""
    property string error: ""     // last server problem; "" when the sync worked
    property bool cached: false
    property string synced: ""
    property bool loaded: false
    readonly property bool ready: loaded
    readonly property bool server: Config.calendar.url !== ""
    readonly property bool syncing: dump.running
    readonly property int openTodos: todos.filter(t => !t.done).length
    property string dirOverride: ""   // runtime only (IPC setDir), not persisted
    readonly property string dir: dirOverride || Config.calendar.dir || `${Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share"}/i-shell/calendar`
    readonly property string stateDir: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/i-shell/calendar`
    readonly property date today: clock.date ?? new Date()
    property date rangeStart: new Date()
    property date rangeEnd: new Date()
    property bool queued: false
    property list<var> edits: []   // pending helper commands, run one at a time

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    function dayKey(d: date): string {
        return Qt.formatDate(d, "yyyy-MM-dd");
    }

    // "yyyy-MM-dd" or "yyyy-MM-ddTHH:MM", always local time
    function parseLocal(s: string): date {
        const y = parseInt(s.substr(0, 4));
        const m = parseInt(s.substr(5, 2)) - 1;
        const d = parseInt(s.substr(8, 2));
        if (s.length > 10)
            return new Date(y, m, d, parseInt(s.substr(11, 2)), parseInt(s.substr(14, 2)));
        return new Date(y, m, d);
    }

    function serverArgs(): list<string> {
        if (!server)
            return [];
        const c = Config.calendar;
        const args = ["--url", c.url, "--user", c.username, "--cache", `${stateDir}/cache.json`, "--done-days", String(c.doneDays)];
        if (c.passwordCommand !== "")
            args.push("--password-command", c.passwordCommand);
        if (c.collections.length > 0)
            args.push("--collections", c.collections.join(","));
        return args;
    }

    function allGoogleIcsUrls(): list<string> {
        const out = [];
        const list = Array.from(Config.calendar.googleIcsUrls ?? []);
        for (const u of list) {
            const s = String(u ?? "").trim();
            if (s !== "" && !out.includes(s))
                out.push(s);
        }
        const single = String(Config.calendar.googleIcsUrl ?? "").trim();
        if (single !== "" && !out.includes(single))
            out.push(single);
        return out;
    }

    function refreshLocalFiles(): void {
        if (!localListProc.running) {
            localListProc.command = [
                "sh", "-c",
                'mkdir -p "$1" && for f in "$1"/*.ics; do [ -e "$f" ] || continue; b=$(basename "$f"); case "$b" in google-calendar*.ics) continue;; esac; printf "%s\\n" "$b"; done',
                "_", dir
            ];
            localListProc.running = true;
        }
    }

    function importIcs(srcPath: string): void {
        let raw = String(srcPath ?? "").trim();
        if (!raw)
            return;
        if (raw.startsWith("file://"))
            raw = decodeURIComponent(raw.slice(7));
        if (raw === "~")
            raw = Quickshell.env("HOME") || "";
        else if (raw.startsWith("~/"))
            raw = (Quickshell.env("HOME") || "") + raw.slice(1);
        importProc.src = raw;
        importProc.command = [
            "sh", "-c",
            'src="$1"; dir="$2"; [ -f "$src" ] || exit 1; mkdir -p "$dir"; base=$(basename "$src"); case "$base" in *.ics|*.ICS) ;; *) base="${base}.ics";; esac; cp -f "$src" "$dir/$base"',
            "_", raw, dir
        ];
        importProc.running = true;
    }

    function removeLocalIcs(fileName: string): void {
        const base = String(fileName ?? "").replace(/[/\\]/g, "");
        if (!base || base.startsWith("google-calendar"))
            return;
        removeProc.command = ["rm", "-f", `${dir}/${base}`];
        removeProc.running = true;
    }

    function _runDump(): void {
        const bin = Quickshell.shellDir + "/bin/i-shell-calendar";
        dump.command = [bin, "dump", "--from", dayKey(rangeStart), "--to", dayKey(rangeEnd), "--dir", dir, ...serverArgs()];
        dump.running = true;
    }

    function refresh(): void {
        const t = new Date();
        rangeStart = new Date(t.getFullYear(), t.getMonth() - 1, 1);
        rangeEnd = new Date(t.getFullYear(), t.getMonth() + 3, 0);
        if (dump.running || googleSync.running) {
            queued = true;
            return;
        }
        const urls = allGoogleIcsUrls();
        if (urls.length > 0) {
            googleSync.command = [
                "sh", "-c",
                'dir="$1"; shift; mkdir -p "$dir"; fail=0; idx=0; ' +
                'for u in "$@"; do idx=$((idx+1)); ' +
                '  if curl -fsSL --max-time 12 "$u" -o "$dir/google-calendar-$idx.ics.tmp"; then ' +
                '    mv -f "$dir/google-calendar-$idx.ics.tmp" "$dir/google-calendar-$idx.ics"; ' +
                '  else rm -f "$dir/google-calendar-$idx.ics.tmp"; fail=1; fi; ' +
                'done; ' +
                'for f in "$dir"/google-calendar-*.ics "$dir"/google-calendar.ics; do ' +
                '  [ -e "$f" ] || continue; ' +
                '  base=$(basename "$f"); ' +
                '  n=${base#google-calendar-}; n=${n%.ics}; ' +
                '  if [ "$base" = "google-calendar.ics" ] || { [ -n "$n" ] && [ "$n" -gt "$idx" ] 2>/dev/null; }; then rm -f "$f"; fi; ' +
                'done; ' +
                'exit $fail',
                "_", dir, ...urls
            ];
            googleSync.running = true;
        } else {
            Quickshell.execDetached(["sh", "-c", 'rm -f "$1"/google-calendar*.ics', "_", dir]);
            _runDump();
        }
    }

    function apply(data: var): void {
        const list = data.events ?? [];
        const map = {};
        for (const ev of list) {
            ev.s = parseLocal(ev.start);
            ev.e = parseLocal(ev.end);
            // every day the event touches; an end at 00:00 belongs to the day before
            let d = new Date(ev.s.getFullYear(), ev.s.getMonth(), ev.s.getDate());
            const last = new Date(ev.e.getFullYear(), ev.e.getMonth(), ev.e.getDate());
            if (ev.allDay || (ev.e.getHours() === 0 && ev.e.getMinutes() === 0 && ev.e > ev.s))
                last.setDate(last.getDate() - 1);
            let guard = 0;
            while (d <= last && guard++ < 400) {
                const k = dayKey(d);
                (map[k] = map[k] ?? []).push(ev);
                d = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1);
            }
        }
        for (const k in map)
            map[k].sort(byStart);
        events = list;
        eventMap = map;
        todos = (data.todos ?? []).map(t => {
            t.d = t.due !== "" ? parseLocal(t.due) : null;
            return t;
        });
        lists = data.lists ?? [];
        error = data.error ?? "";
        cached = data.cached ?? false;
        synced = data.synced ?? "";
        loaded = true;
        checkNotifications();
    }

    function _notifyEvent(title: string, body: string): void {
        Toast.showNotice(title, body, "event");
        Quickshell.execDetached(["notify-send", "-a", "i-shell", "-i", "office-calendar", title, body]);
    }

    function checkNotifications(): void {
        if (!Config.calendar.notifications || !loaded)
            return;
        const now = new Date();
        const tKey = dayKey(now);
        if (_notifiedDay !== tKey) {
            _notifiedDay = tKey;
            _notified = {};
        }
        const todayList = eventsOn(now);
        const lead = Math.max(0, Config.calendar.reminderMinutes ?? 10);
        let changed = false;

        for (const ev of todayList) {
            if (!ev || !ev.id)
                continue;
            if (ev.allDay) {
                const k = `${tKey}:${ev.id}:allday`;
                if (!_notified[k]) {
                    _notified[k] = true;
                    changed = true;
                    const body = ev.location ? `Today · ${ev.location}` : "Today · All-day event";
                    _notifyEvent(ev.title, body);
                }
                continue;
            }
            const minsUntil = (ev.s.getTime() - now.getTime()) / 60000;
            if (lead > 0 && minsUntil > 0 && minsUntil <= lead) {
                const k = `${tKey}:${ev.id}:soon`;
                if (!_notified[k]) {
                    _notified[k] = true;
                    changed = true;
                    const loc = ev.location ? ` · ${ev.location}` : "";
                    _notifyEvent(ev.title, `In ${Math.ceil(minsUntil)} min (${Config.formatTime(ev.s)})${loc}`);
                }
            } else if (minsUntil >= -2 && minsUntil <= 0) {
                const k = `${tKey}:${ev.id}:start`;
                if (!_notified[k]) {
                    _notified[k] = true;
                    changed = true;
                    const loc = ev.location ? ` · ${ev.location}` : "";
                    _notifyEvent(ev.title, `Starting now (${Config.formatTime(ev.s)})${loc}`);
                }
            }
        }
        if (changed) {
            _notified = Object.assign({}, _notified);
            Quickshell.execDetached([
                "sh", "-c",
                'mkdir -p "$1" && printf "%s" "$2" > "$1/notified.json"',
                "_", stateDir, JSON.stringify({ day: tKey, keys: _notified })
            ]);
        }
    }

    function byStart(a: var, b: var): real {
        return a.allDay === b.allDay ? a.s - b.s : a.allDay ? -1 : 1;
    }

    // events of the day plus the tasks due on it, in one list
    function eventsOn(d: date): list<var> {
        const k = dayKey(d);
        return [...(eventMap[k] ?? []), ...dueTasks.filter(t => dayKey(t.s) === k)].sort(byStart);
    }

    function hasEvents(d: date): bool {
        return eventsOn(d).length > 0;
    }

    // ongoing and future entries starting within `days`, in start order
    function upcoming(days: int): list<var> {
        const now = new Date();
        const limit = new Date(now.getFullYear(), now.getMonth(), now.getDate() + days + 1);
        return [...events, ...dueTasks].filter(ev => ev.e > now && ev.s < limit).sort((a, b) => a.s - b.s);
    }

    // days from today to a task's due date; NaN without one
    function dueOffset(t: var): real {
        if (!t.d)
            return NaN;
        const a = new Date(t.d.getFullYear(), t.d.getMonth(), t.d.getDate());
        const b = new Date(today.getFullYear(), today.getMonth(), today.getDate());
        return Math.round((a - b) / 86400000);
    }

    // flips a task at once and lets the server answer settle it on the next sync
    function toggleTodo(id: string): void {
        todos = todos.map(t => t.id === id ? Object.assign({}, t, { done: !t.done, pending: true }) : t);
        run(["todo", "toggle", id]);
    }

    function addTodo(text: string, due: string): void {
        if (text.trim() === "")
            return;
        const cmd = ["todo", "add", text.trim()];
        if (due !== "")
            cmd.push("--due", due);
        if (Config.calendar.todoList !== "")
            cmd.push("--list", Config.calendar.todoList);
        run(cmd);
    }

    function run(cmd: list<string>): void {
        edits = [...edits, cmd];
        if (!edit.running)
            next();
    }

    function next(): void {
        if (edits.length === 0) {
            refresh();
            return;
        }
        const cmd = edits[0];
        edits = edits.slice(1);
        edit.command = [Quickshell.shellDir + "/bin/i-shell-calendar", ...cmd, ...serverArgs()];
        edit.running = true;
    }

    Process {
        id: localListProc

        stdout: StdioCollector {
            onStreamFinished: {
                root.localFiles = text.split(/\r?\n/).map(s => s.trim()).filter(s => s !== "");
            }
        }
    }

    Process {
        id: importProc

        property string src: ""

        onExited: code => {
            if (code === 0) {
                Toast.showNotice("Calendar Imported", src.split("/").pop(), "calendar_month");
                root.refreshLocalFiles();
                root.refresh();
            } else {
                Toast.showWarning("Calendar Import", "File not found or unreadable");
            }
        }
    }

    Process {
        id: removeProc

        onExited: {
            root.refreshLocalFiles();
            root.refresh();
        }
    }

    Process {
        id: googleSync

        onExited: code => {
            if (code !== 0)
                root.error = "Google Calendar sync failed (using cached events)";
            root._runDump();
        }
    }

    Process {
        id: dump

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.apply(JSON.parse(text || "{}"));
                } catch (e) {
                    console.warn("Calendar: bad helper output:", e);
                }
                if (root.queued) {
                    root.queued = false;
                    root.refresh();
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "")
                    console.warn("Calendar:", text.trim());
            }
        }
    }

    Process {
        id: edit

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text || "{}");
                    if (r.ok === false)
                        root.error = r.error ?? "task change failed";
                } catch (e) {
                    console.warn("Calendar: bad helper output:", e);
                }
                root.next();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "")
                    console.warn("Calendar:", text.trim());
            }
        }
    }

    Timer {
        interval: Math.max(1, Config.calendar.refreshMinutes) * 60000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Timer {
        interval: 30000
        running: Config.calendar.notifications
        repeat: true
        onTriggered: root.checkNotifications()
    }

    FileView {
        id: notifiedFile

        path: `${root.stateDir}/notified.json`
        printErrors: false
        onLoaded: {
            try {
                const data = JSON.parse(text());
                const tKey = root.dayKey(new Date());
                if (data && data.day === tKey && data.keys && typeof data.keys === "object") {
                    root._notifiedDay = tKey;
                    root._notified = data.keys;
                }
            } catch (e) {}
        }
    }

    onDirChanged: {
        refreshLocalFiles();
        refresh();
    }
    Component.onCompleted: {
        refreshLocalFiles();
        refresh();
    }

    Connections {
        target: Config.calendar

        function onUrlChanged(): void {
            root.refresh();
        }
        function onUsernameChanged(): void {
            root.refresh();
        }
        function onCollectionsChanged(): void {
            root.refresh();
        }
        function onGoogleIcsUrlChanged(): void {
            root.refresh();
        }
        function onGoogleIcsUrlsChanged(): void {
            root.refresh();
        }
    }

    IpcHandler {
        target: "calendar"

        function refresh(): void {
            root.refresh();
        }

        function sync(): void {
            root.refresh();
        }

        function count(): int {
            return root.events.length;
        }

        function status(): string {
            if (!root.server)
                return `local only: ${root.events.length} events`;
            return (root.error === "" ? "ok" : `error: ${root.error}${root.cached ? " (showing the cached copy)" : ""}`) + ` · ${root.events.length} events, ${root.todos.length} tasks, synced ${root.synced || "never"}`;
        }

        function setDir(path: string): void {
            root.dirOverride = path;
        }

        function getDir(): string {
            return root.dir;
        }
    }

    IpcHandler {
        target: "todo"

        function items(): string {
            return root.todos.map(t => `${t.done ? "[x]" : "[ ]"} ${t.id}  ${t.title}${t.due ? "  (" + t.due + ")" : ""}`).join("\n");
        }

        function count(): int {
            return root.openTodos;
        }

        function toggle(id: string): void {
            root.toggleTodo(id);
        }

        function add(text: string): void {
            root.addTodo(text, "");
        }
    }
}
