pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../config"

// cliphist history for the clipboard panel (SUPER+V): the entries sorted
// into kinds, the full text of the selected one, and paste — copy the entry,
// close, and send the paste keys to the window that had focus (Ctrl+Shift+V
// for terminals, Ctrl+V elsewhere).
Singleton {
    id: root

    property bool open: false
    property string targetScreen: ""
    property bool available: false
    property bool watching: false
    property bool hasWtype: false
    // plain JS arrays: a list<var> is converted, every entry, on each read
    property var entries: []   // { id, line, preview, kind, format, w, h, size }
    property string query: ""
    property string filter: "all"    // all | text | link | image
    property int selected: 0
    property string target: ""       // class of the window a paste goes to
    property bool wipeArmed: false
    property string body: ""         // the selected text in full (up to 64 KiB)
    property string bodyId: ""
    readonly property list<string> filters: ["all", "text", "link", "image"]
    readonly property var shown: entries.filter(e => (filter === "all" || e.kind === filter || (filter === "text" && (e.kind === "colour" || e.kind === "file"))) && (query === "" || e.preview.toLowerCase().includes(query.toLowerCase())))
    readonly property var current: shown[Math.min(selected, shown.length - 1)] ?? null
    readonly property string cacheDir: `${Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"}/i-shell/clip`
    readonly property list<string> terminals: ["foot", "footclient", "kitty", "Alacritty", "alacritty", "org.wezfurlong.wezterm", "com.mitchellh.ghostty", "xterm", "konsole", "org.kde.konsole", "org.gnome.Console", "gnome-terminal-server", "org.gnome.Terminal"]

    function show(screenName = ""): void {
        Requests.closeOverlays("clipboard");
        targetScreen = screenName || "";
        query = "";
        filter = "all";
        selected = 0;
        wipeArmed = false;
        // the wayland app id is there at once
        target = ToplevelManager.activeToplevel?.appId || Compositor.activeToplevel?.appId || "";
        if (!available && !probeProc.running)
            probeProc.running = true;
        refresh();
        open = true;
    }

    function hide(): void {
        open = false;
    }

    function toggle(screenName = ""): void {
        if (open)
            hide();
        else
            show(screenName);
    }

    function count(kind: string): int {
        return kind === "all" ? entries.length : entries.filter(e => e.kind === kind || (kind === "text" && (e.kind === "colour" || e.kind === "file"))).length;
    }

    function move(delta: int): void {
        selected = Math.max(0, Math.min(shown.length - 1, selected + delta));
    }

    function nextFilter(delta: int): void {
        const i = filters.indexOf(filter);
        filter = filters[(i + delta + filters.length) % filters.length];
        selected = 0;
    }

    function classify(preview: string): string {
        if (/^\[\[ binary data .* (?:image\/)?(png|jpe?g|webp|bmp|gif|tiff?) /i.test(preview))
            return "image";
        if (/^(https?|ftp):\/\/\S+$/.test(preview.trim()))
            return "link";
        if (/^file:\/\//.test(preview))
            return "file";
        if (/^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(preview.trim()))
            return "colour";
        return "text";
    }

    function imageFile(id: string): string {
        return `${cacheDir}/${id}.img`;
    }

    // decode an image into the cache once; the rename keeps a half-written
    // file from ever being read while another row decodes the same clip
    function decodeCommand(id: string): list<string> {
        return ["sh", "-c", '[ -s "$1" ] || { mkdir -p "$(dirname "$1")" && cliphist decode "$2" > "$1.$$" && mv -f "$1.$$" "$1"; }; echo "$1"', "_", imageFile(id), id];
    }

    // the type a decoded clip is offered as: wl-copy left to guess from the
    // bytes can take a long text for a binary format that nothing will paste
    function mime(format: string): string {
        const f = format.toLowerCase();
        return f === "" ? "text/plain;charset=utf-8" : `image/${f === "jpg" ? "jpeg" : f}`;
    }

    function copy(e): void {
        if (!e)
            return;
        Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy --type "$2"', "_", e.id, mime(e.format)]);
        Sound.playAction("copy");
        Toast.showNotice("Copied to clipboard", e.kind === "image" ? `${e.format} ${e.w}×${e.h}` : e.preview.slice(0, 60), "content_copy");
        hide();
    }

    // closing hands focus back to the window first; the keys follow it
    function paste(e): void {
        if (!e)
            return;
        const keys = terminals.includes(target) ? "-M ctrl -M shift -k v -m shift -m ctrl" : "-M ctrl -k v -m ctrl";
        hide();
        Sound.playAction("copy");
        if (hasWtype)
            Quickshell.execDetached(["sh", "-c", `cliphist decode "$1" | wl-copy --type "$2" && sleep 0.15 && wtype ${keys}`, "_", e.id, mime(e.format)]);
        else
            Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy --type "$2"', "_", e.id, mime(e.format)]);
    }

    // to the AirDrop target picked in the AirDrop panel
    function airdrop(e): void {
        if (!e || !AirDrop.available)
            return;
        hide();
        AirDrop.shareClip(e.line);
    }

    function remove(e): void {
        if (!e)
            return;
        Quickshell.execDetached(["sh", "-c", "printf '%s\\n' \"$1\" | cliphist delete", "_", e.line]);
        entries = entries.filter(x => x.id !== e.id);
        selected = Math.min(selected, Math.max(0, shown.length - 1));
    }

    // the whole history, on a second press
    function wipe(): void {
        if (!wipeArmed) {
            wipeArmed = true;
            disarm.restart();
            return;
        }
        wipeArmed = false;
        Quickshell.execDetached(["cliphist", "wipe"]);
        entries = [];
        body = "";
        bodyId = "";
        Sound.playAction("wipe");
        Toast.showNotice("Clipboard cleared", "All history entries removed", "delete_sweep");
    }

    onQueryChanged: selected = 0
    onCurrentChanged: {
        if (!current || current.kind === "image") {
            body = "";
            bodyId = "";
            return;
        }
        if (current.id !== bodyId) {
            body = "";
            bodyId = current.id;
            fetch.command = ["sh", "-c", 'cliphist decode "$1" | head -c 65536', "_", current.id];
            fetch.running = true;
        }
    }

    function refresh(): void {
        if (available && !list.running)
            list.running = true;
    }

    Component.onCompleted: probeProc.running = true

    Timer {
        id: disarm

        interval: 3000
        onTriggered: root.wipeArmed = false
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.open && root.available
        onTriggered: root.refresh()
    }

    Process {
        id: probeProc

        command: ["sh", "-c", "command -v cliphist >/dev/null && command -v wl-paste >/dev/null && echo 1 || echo 0; command -v wtype >/dev/null && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                root.available = lines[0]?.trim() === "1";
                root.hasWtype = lines[1]?.trim() === "1";
                if (root.available) {
                    root.watching = true;
                    if (!watchText.running)
                        watchText.running = true;
                    if (!watchImage.running)
                        watchImage.running = true;
                    seedProc.running = true;
                    root.refresh();
                }
            }
        }
    }

    // Seed current clipboard into cliphist once if DB is empty or newly started
    Process {
        id: seedProc

        command: ["sh", "-c", "wl-paste --no-newline 2>/dev/null | cliphist store 2>/dev/null || true"]
        onExited: root.refresh()
    }

    Process {
        id: watchText

        command: ["wl-paste", "--type", "text", "--watch", "sh", "-c", "cliphist store && echo 1"]
        stdout: SplitParser {
            onRead: root.refresh()
        }
        onExited: {
            if (root.watching)
                restartTextWatch.restart();
        }
    }

    Timer {
        id: restartTextWatch

        interval: 1500
        onTriggered: {
            if (root.watching && !watchText.running)
                watchText.running = true;
        }
    }

    Process {
        id: watchImage

        command: ["wl-paste", "--type", "image", "--watch", "sh", "-c", "cliphist store && echo 1"]
        stdout: SplitParser {
            onRead: root.refresh()
        }
        onExited: {
            if (root.watching)
                restartImageWatch.restart();
        }
    }

    Timer {
        id: restartImageWatch

        interval: 1500
        onTriggered: {
            if (root.watching && !watchImage.running)
                watchImage.running = true;
        }
    }

    Process {
        id: list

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
                        if (nullCount > preview.length * 0.2)
                            continue;
                        if (preview.toLowerCase().startsWith("<meta http-equiv="))
                            continue;
                    }
                    out.push({
                        id: line.slice(0, tab),
                        line,
                        preview: img ? `${img[2].toUpperCase()} ${img[3]}×${img[4]}` : preview,
                        kind: img ? "image" : root.classify(preview),
                        format: img ? img[2].toUpperCase() : "",
                        size: img ? img[1].toUpperCase() : "",
                        w: img ? +img[3] : 0,
                        h: img ? +img[4] : 0
                    });
                }
                root.entries = out;
            }
        }
    }

    Process {
        id: fetch

        stdout: StdioCollector {
            onStreamFinished: root.body = text
        }
    }

    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            root.toggle();
        }

        function open(): void {
            root.show();
        }

        function close(): void {
            root.hide();
        }
    }
}
