pragma Singleton

import QtQuick
import QtQml.Models
import Quickshell
import Quickshell.Io
import "../config"

// Polls /sys/class/leds/input*::*lock/brightness when Lock Keys OSD is enabled.
// Aggregates across multiple keyboards so Caps/Num/Scroll state stays clean.
Singleton {
    id: root

    property list<var> ledDefs: []   // [{ path, kind }]
    property var ledStates: ({})     // path -> bool
    property bool capsLockOn: false
    property bool numLockOn: false
    property bool scrollLockOn: false

    readonly property bool active: Config.osd.enabled && Config.osd.lockKeys

    signal capsLockChanged(bool on)
    signal numLockChanged(bool on)
    signal scrollLockChanged(bool on)

    function _applyLed(path: string, kind: string, on: bool, emitSignal: bool): void {
        if (ledStates[path] === on && !emitSignal)
            return;
        const next = Object.assign({}, ledStates);
        next[path] = on;
        ledStates = next;

        const anyOn = ledDefs.some(d => d.kind === kind && !!next[d.path]);
        if (kind === "capslock") {
            if (emitSignal && capsLockOn !== anyOn) {
                capsLockOn = anyOn;
                capsLockChanged(anyOn);
            } else {
                capsLockOn = anyOn;
            }
        } else if (kind === "numlock") {
            if (emitSignal && numLockOn !== anyOn) {
                numLockOn = anyOn;
                numLockChanged(anyOn);
            } else {
                numLockOn = anyOn;
            }
        } else if (kind === "scrolllock") {
            if (emitSignal && scrollLockOn !== anyOn) {
                scrollLockOn = anyOn;
                scrollLockChanged(anyOn);
            } else {
                scrollLockOn = anyOn;
            }
        }
    }

    onActiveChanged: {
        if (active && ledDefs.length === 0 && !discoverProc.running)
            discoverProc.running = true;
    }

    Component.onCompleted: {
        if (active)
            discoverProc.running = true;
    }

    Process {
        id: discoverProc

        command: ["sh", "-c", 'for d in /sys/class/leds/input*::capslock /sys/class/leds/input*::numlock /sys/class/leds/input*::scrolllock; do [ -r "$d/brightness" ] && printf "%s\\n" "$d/brightness"; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const raw of text.split("\n")) {
                    const p = raw.trim();
                    if (!p)
                        continue;
                    const kind = p.includes("::capslock/") ? "capslock" : p.includes("::numlock/") ? "numlock" : "scrolllock";
                    out.push({ path: p, kind });
                }
                root.ledDefs = out;
            }
        }
    }

    Instantiator {
        model: root.ledDefs

        QtObject {
            id: watcher

            required property var modelData
            property bool seeded: false

            property FileView fileView: FileView {
                path: watcher.modelData.path
                printErrors: false
                watchChanges: false
                onLoaded: {
                    const raw = text().trim();
                    if (!/^\d+$/.test(raw))
                        return;
                    const on = parseInt(raw, 10) !== 0;
                    if (!watcher.seeded) {
                        watcher.seeded = true;
                        root._applyLed(watcher.modelData.path, watcher.modelData.kind, on, false);
                    } else {
                        root._applyLed(watcher.modelData.path, watcher.modelData.kind, on, true);
                    }
                }
            }

            property Timer pollTimer: Timer {
                interval: 220
                repeat: true
                running: root.active
                onTriggered: watcher.fileView.reload()
            }
        }
    }
}
