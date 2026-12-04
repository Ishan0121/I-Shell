pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Singleton {
    id: root

    readonly property string dir: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/wallpaper`
    property string path: ""
    property var list: []

    function apply(p: string): void {
        if (!p)
            return;
        root.path = p;
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "%s" "$2" > "$1/path.txt"', "_", root.dir, p]);
        if (Config.appearance.wallpaperMode !== "image")
            Config.setValue("appearance", "wallpaperMode", "image");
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
            root.refreshList();
        }
    }

    Connections {
        target: Config.appearance

        function onWallpaperDirChanged(): void {
            root.refreshList();
        }
    }

    Process {
        id: scanProc

        command: [
            "sh", "-c",
            'custom="$1"; ' +
            'if [ -n "$custom" ]; then ' +
            '  case "$custom" in "~") custom="$HOME";; "~/"*) custom="$HOME/${custom#~/}";; esac; ' +
            '  [ -d "$custom" ] && find "$custom" -maxdepth 3 -type f \\( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \\) 2>/dev/null | head -n 80; ' +
            'else ' +
            '  for d in "$HOME/Pictures/Wallpapers" "$HOME/Pictures/wallpapers" "$HOME/Pictures/WallHaven" "$HOME/Pictures"; do ' +
            '    [ -d "$d" ] && find "$d" -maxdepth 2 -type f \\( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \\) 2>/dev/null; ' +
            '  done | awk \'!seen[$0]++\' | head -n 60; ' +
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
}
