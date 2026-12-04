pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// Region screenshot, fullscreen capture, and color picker.
Singleton {
    id: root

    property bool active: false
    property string mode: "save"   // "save" | "copy"
    property bool busy: false
    property string pendingGeometry: ""
    property bool hasSatty: false
    property bool hasSlurpGrim: false

    function start(m: string): void {
        mode = m === "copy" ? "copy" : "save";
        busy = false;
        active = true;
    }

    function toggleMode(): void {
        mode = mode === "copy" ? "save" : "copy";
    }

    function cancel(): void {
        active = false;
        busy = false;
    }

    function fullscreen(): void {
        const dir = `${Quickshell.env("HOME")}/${Config.screenshot.directory}`;
        const ts = Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss");
        const out = `${dir}/Screenshot-${ts}.png`;
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && grim "$2" && wl-copy -t image/png < "$2"', "_", dir, out]);
        Sound.playAction("shutter");
        Toast.showNotice("Screenshot", `Saved to ${Config.screenshot.directory} & copied`, "screenshot_monitor");
    }

    function pickColor(): void {
        if (Compositor.isNiri) {
            niriColorProc.running = true;
            return;
        }
        if (!hasSlurpGrim) {
            Toast.showWarning("Color Picker unavailable", "Install slurp and grim");
            return;
        }
        colorProc.running = true;
    }

    function scratchPath(): string {
        const dir = Quickshell.env("XDG_RUNTIME_DIR") || "/tmp";
        return `${dir}/i-shell-screenshot-${Date.now()}.png`;
    }

    function deliver(path: string): void {
        active = false;
        busy = false;
        Sound.playAction("shutter");
        if (mode === "copy") {
            Quickshell.execDetached(["sh", "-c", 'wl-copy -t image/png < "$1" && rm -f "$1"', "_", path]);
            Toast.showNotice("Screenshot", "Region copied to clipboard", "content_copy");
            return;
        }
        const dir = `${Quickshell.env("HOME")}/${Config.screenshot.directory}`;
        if (hasSatty) {
            Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && satty -f "$2" -o "$1/%Y%m%d-%H%M%S.png" --copy-command wl-copy --early-exit; rm -f "$2"', "_", dir, path]);
        } else {
            const ts = Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss");
            const out = `${dir}/Screenshot-${ts}.png`;
            Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && mv -f "$2" "$3" && wl-copy -t image/png < "$3"', "_", dir, path, out]);
            Toast.showNotice("Screenshot saved", `${Config.screenshot.directory}/Screenshot-${ts}.png`, "screenshot_region");
        }
    }

    function captureLive(x: int, y: int, w: int, h: int): void {
        if (w < 1 || h < 1)
            return;
        pendingGeometry = `${x},${y} ${w}x${h}`;
        active = false;
        busy = false;
        grab.restart();
    }

    Timer {
        id: grab

        interval: 120
        onTriggered: {
            const path = root.scratchPath();
            Quickshell.execDetached(["sh", "-c", 'grim -g "$1" "$2"', "_", root.pendingGeometry, path]);
            deliverLater.path = path;
            deliverLater.restart();
        }
    }

    Timer {
        id: deliverLater

        property string path: ""

        interval: 220
        onTriggered: {
            if (path)
                root.deliver(path);
        }
    }

    Process {
        id: slurpRegionProc

        property string outPath: ""

        onExited: (code, status) => {
            if (code === 0 && outPath !== "")
                root.deliver(outPath);
        }
    }

    Process {
        running: true
        command: ["sh", "-c", "command -v satty >/dev/null && echo 1 || echo 0; command -v slurp >/dev/null && command -v grim >/dev/null && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                root.hasSatty = lines[0]?.trim() === "1";
                root.hasSlurpGrim = lines[1]?.trim() === "1";
            }
        }
    }

    Process {
        id: niriColorProc

        command: ["niri", "msg", "-j", "pick-color"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    const rgb = data?.rgb;
                    if (Array.isArray(rgb) && rgb.length >= 3) {
                        const hex = "#" + rgb.slice(0, 3).map(v => Math.max(0, Math.min(255, Math.round(v * 255))).toString(16).padStart(2, "0")).join("");
                        Quickshell.execDetached(["wl-copy", hex]);
                        Sound.playAction("copy");
                        Toast.showNotice("Color picked", hex.toUpperCase(), "colorize");
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: colorProc

        command: ["sh", "-c", 'pos=$(slurp -p 2>/dev/null) || exit 1; grim -g "$pos" -t ppm - 2>/dev/null | python3 -c "import sys; d=sys.stdin.buffer.read(); h,b=d.split(b\"\\n255\\n\",1); print(\"#%02x%02x%02x\"%(b[0],b[1],b[2]))"']
        stdout: StdioCollector {
            onStreamFinished: {
                const hex = text.trim();
                if (hex) {
                    Quickshell.execDetached(["wl-copy", hex]);
                    Sound.playAction("copy");
                    Toast.showNotice("Color picked", hex.toUpperCase(), "colorize");
                }
            }
        }
    }
}
