pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Singleton {
    id: root

    readonly property string dir: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/wallpaper`
    property string path: ""
    property var perMonitor: ({})
    property var list: []
    readonly property list<color> palette: quantizer.colors
    readonly property string suggestedAccent: pickAccent(quantizer.colors)

    function colorToHex(c: color): string {
        const ch = v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, "0");
        return "#" + ch(c.r) + ch(c.g) + ch(c.b);
    }

    function pickAccent(colors: list<color>): string {
        if (!colors || colors.length === 0)
            return "";
        let best = colors[0];
        let bestScore = -1e9;
        for (let i = 0; i < colors.length; i++) {
            const c = colors[i];
            const s = c.hslSaturation;
            const l = c.hslLightness;
            let score = s * 2.2 - Math.abs(l - 0.55) * 1.4;
            if (l < 0.15 || l > 0.88)
                score -= 2.0;
            if (s < 0.12)
                score -= 1.0;
            if (score > bestScore) {
                bestScore = score;
                best = c;
            }
        }
        return colorToHex(best);
    }

    function applyWallpaperAccent(): void {
        if (suggestedAccent !== "")
            Config.setValue("appearance", "accent", suggestedAccent);
    }

    function pathFor(screenName: string): string {
        if (screenName && perMonitor && perMonitor[screenName])
            return perMonitor[screenName];
        return root.path;
    }

    function apply(p: string): void {
        if (!p)
            return;
        root.path = p;
        if (Object.keys(perMonitor).length > 0) {
            perMonitor = ({});
            Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "{}" > "$1/monitors.json"', "_", root.dir]);
        }
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "%s" "$2" > "$1/path.txt"', "_", root.dir, p]);
        if (Config.appearance.wallpaperMode !== "image")
            Config.setValue("appearance", "wallpaperMode", "image");
    }

    function applyFor(p: string, screenName = ""): void {
        if (!p)
            return;
        if (!screenName) {
            apply(p);
            return;
        }
        const next = Object.assign({}, perMonitor, { [screenName]: p });
        perMonitor = next;
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "%s" "$2" > "$1/monitors.json"', "_", root.dir, JSON.stringify(next)]);
        if (Config.appearance.wallpaperMode !== "image")
            Config.setValue("appearance", "wallpaperMode", "image");
    }

    function clearFor(screenName: string): void {
        if (!screenName || !perMonitor || !perMonitor[screenName])
            return;
        const next = Object.assign({}, perMonitor);
        delete next[screenName];
        perMonitor = next;
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "%s" "$2" > "$1/monitors.json"', "_", root.dir, JSON.stringify(next)]);
    }

    function refreshList(): void {
        if (!scanProc.running)
            scanProc.running = true;
    }

    function next(): void {
        if (!list.length)
            return;
        const idx = list.indexOf(path);
        const target = list[(idx + 1) % list.length];
        apply(target);
        Toast.showNotice("Wallpaper", target.split("/").pop(), "wallpaper");
    }

    function prev(): void {
        if (!list.length)
            return;
        const idx = list.indexOf(path);
        const target = list[(idx - 1 + list.length) % list.length];
        apply(target);
        Toast.showNotice("Wallpaper", target.split("/").pop(), "wallpaper");
    }

    IpcHandler {
        target: "wallpaper"

        function set(path: string): void {
            root.apply(path);
        }

        function setFor(screenName: string, path: string): void {
            root.applyFor(path, screenName);
        }

        function clearFor(screenName: string): void {
            root.clearFor(screenName);
        }

        function get(): string {
            return root.path;
        }

        function next(): void {
            root.next();
        }

        function prev(): void {
            root.prev();
        }
    }

    // see Colours: the directory must exist before the watcher is armed
    Process {
        command: ["mkdir", "-p", root.dir]
        running: true
        onExited: {
            file.path = root.dir + "/path.txt";
            monFile.path = root.dir + "/monitors.json";
            root.refreshList();
        }
    }

    Connections {
        target: Config.appearance

        function onWallpaperDirChanged(): void {
            root.refreshList();
        }

        function onAutoWallpaperAccentChanged(): void {
            if (Config.appearance.autoWallpaperAccent && root.path !== "")
                root.applyWallpaperAccent();
        }
    }

    ColorQuantizer {
        id: quantizer

        source: Config.appearance.autoWallpaperAccent && root.path ? (root.path.startsWith("/") ? "file://" + root.path : root.path) : ""
        depth: 3
        rescaleSize: 64
        onColorsChanged: {
            if (Config.appearance.autoWallpaperAccent && root.path !== "" && colors.length > 0)
                root.applyWallpaperAccent();
        }
    }

    Process {
        id: scanProc

        command: [
            "sh", "-c",
            'custom="$1"; ' +
            'if [ -n "$custom" ]; then ' +
            '  case "$custom" in "~") custom="$HOME";; "~/"*) custom="$HOME/${custom#~/}";; esac; ' +
            '  [ -d "$custom" ] && find "$custom" -maxdepth 5 -type f \\( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \\) 2>/dev/null | head -n 200; ' +
            'else ' +
            '  for d in "$HOME/Pictures/Wallpapers" "$HOME/Pictures/wallpapers" "$HOME/Pictures/WallHaven" "$HOME/Pictures"; do ' +
            '    [ -d "$d" ] && find "$d" -maxdepth 5 -type f \\( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \\) 2>/dev/null; ' +
            '  done | awk \'!seen[$0]++\' | head -n 200; ' +
            'fi',
            "_", Config.appearance.wallpaperDir || ""
        ]
        stdout: StdioCollector {
            onStreamFinished: root.list = text.split("\n").map(s => s.trim()).filter(s => s !== "")
        }
    }

    FileView {
        id: file

        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.path = text().trim()
    }

    FileView {
        id: monFile

        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (parsed && typeof parsed === "object")
                    root.perMonitor = parsed;
            } catch (e) {}
        }
    }
}
