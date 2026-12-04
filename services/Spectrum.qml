pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Live audio spectrum via `cava` (runs only when watchers > 0 and media is playing).
Singleton {
    id: root

    property int watchers: 0
    property bool hasCava: false
    property var values: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    readonly property int bars: 18
    readonly property bool active: hasCava && watchers > 0 && (Players.active?.isPlaying ?? false)

    onActiveChanged: {
        if (!active)
            values = new Array(bars).fill(0);
    }

    Process {
        running: true
        command: ["sh", "-c", "command -v cava >/dev/null && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: root.hasCava = text.trim() === "1"
        }
    }

    Process {
        id: cavaProc

        running: root.active
        command: [
            "sh", "-c",
            "cfg=\"${XDG_RUNTIME_DIR:-/tmp}/i-shell-cava.conf\"; " +
            "printf '[general]\\nframerate=30\\nbars=%d\\n[output]\\nmethod=raw\\nraw_target=/dev/stdout\\ndata_format=ascii\\nascii_max_range=100\\n' \"$1\" > \"$cfg\"; " +
            "exec cava -p \"$cfg\"",
            "_", String(root.bars)
        ]
        stdout: SplitParser {
            onRead: line => {
                const parts = line.trim().split(";").filter(s => s !== "");
                if (parts.length >= root.bars) {
                    const out = [];
                    for (let i = 0; i < root.bars; i++)
                        out.push(Math.max(0, Math.min(1, (parseInt(parts[i]) || 0) / 100)));
                    root.values = out;
                }
            }
        }
    }
}
