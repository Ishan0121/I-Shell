pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Voxtype daemon state & live audio-bridge watcher.
// Watches $XDG_RUNTIME_DIR/voxtype/state, osd_suppressed, and recording.json.
Singleton {
    id: root

    readonly property string runtimeDir: `${Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/1000"}/voxtype`
    property string state: "idle"   // idle | recording | streaming | transcribing
    property bool osdSuppressed: false
    property var session: null
    property real peak: 0
    property real rms: 0
    property bool vad: false
    property bool hasBridge: false

    readonly property bool active: state !== "idle" && state !== "" && !osdSuppressed
    readonly property bool recording: state === "recording" || state === "streaming"

    onRecordingChanged: {
        if (!recording) {
            peak = 0;
            rms = 0;
            vad = false;
        }
    }

    FileView {
        id: stateView

        path: root.runtimeDir + "/state"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const next = (text() || "").trim();
            if (next.length > 0 && next !== root.state)
                root.state = next;
        }
        onLoadFailed: root.state = "idle"
    }

    FileView {
        id: suppressedView

        path: root.runtimeDir + "/osd_suppressed"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.osdSuppressed = true
        onLoadFailed: root.osdSuppressed = false
    }

    FileView {
        id: sessionView

        path: root.runtimeDir + "/recording.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text() || "null");
                root.session = parsed && typeof parsed === "object" ? parsed : null;
            } catch (e) {
                root.session = null;
            }
        }
        onLoadFailed: root.session = null
    }

    Timer {
        interval: 250
        repeat: true
        running: root.active
        onTriggered: {
            stateView.reload();
            if (!root.session)
                sessionView.reload();
        }
    }

    Process {
        running: true
        command: ["sh", "-c", "command -v voxtype-audio-bridge >/dev/null && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: root.hasBridge = text.trim() === "1"
        }
    }

    Process {
        id: bridge

        running: root.hasBridge && root.recording
        command: ["voxtype-audio-bridge"]
        stdout: SplitParser {
            onRead: line => {
                if (!line.trim())
                    return;
                try {
                    const msg = JSON.parse(line);
                    if (typeof msg.peak === "number") {
                        root.peak = Math.max(0, Math.min(1, msg.peak));
                        root.rms = typeof msg.rms === "number" ? Math.max(0, Math.min(1, msg.rms)) : root.peak;
                        root.vad = !!msg.vad;
                    }
                } catch (e) {}
            }
        }
    }
}
