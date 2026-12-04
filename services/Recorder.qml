pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Screen recording service supporting wf-recorder, wl-screenrec, and gpu-screen-recorder.
Singleton {
    id: root

    property string backend: ""
    readonly property bool available: backend !== ""
    property bool recording: false
    property int elapsed: 0
    property string lastFile: ""

    readonly property string formatted: {
        const m = Math.floor(elapsed / 60);
        const s = elapsed % 60;
        return String(m).padStart(2, "0") + ":" + String(s).padStart(2, "0");
    }

    readonly property string outDir: (Quickshell.env("XDG_VIDEOS_DIR") || (Quickshell.env("HOME") + "/Videos")) + "/Recordings"

    function detect(): void {
        detectProc.running = true;
    }

    function toggle(region = false): void {
        if (recording)
            stop();
        else
            start(region);
    }

    function start(region = false): void {
        if (recording)
            return;
        if (!available) {
            Toast.showWarning("Recorder", "Install wf-recorder, wl-screenrec, or gpu-screen-recorder");
            return;
        }
        const now = new Date();
        const pad = n => String(n).padStart(2, "0");
        const stamp = `${now.getFullYear()}${pad(now.getMonth() + 1)}${pad(now.getDate())}-${pad(now.getHours())}${pad(now.getMinutes())}${pad(now.getSeconds())}`;
        const file = `${outDir}/rec-${stamp}.mp4`;
        lastFile = file;

        let cmd = "";
        const qFile = `'${file.replace(/'/g, "'\\''")}'`;
        const qDir = `'${outDir.replace(/'/g, "'\\''")}'`;

        if (backend === "wf-recorder") {
            cmd = region
                ? `mkdir -p ${qDir} && geom=$(slurp) && [ -n "$geom" ] && exec wf-recorder -g "$geom" -f ${qFile}`
                : `mkdir -p ${qDir} && exec wf-recorder -f ${qFile}`;
        } else if (backend === "wl-screenrec") {
            cmd = region
                ? `mkdir -p ${qDir} && geom=$(slurp) && [ -n "$geom" ] && exec wl-screenrec -g "$geom" -f ${qFile}`
                : `mkdir -p ${qDir} && exec wl-screenrec -f ${qFile}`;
        } else {
            cmd = `mkdir -p ${qDir} && exec gpu-screen-recorder -w screen -f 60 -a default_output -o ${qFile}`;
        }

        recProc.command = ["sh", "-c", cmd];
        elapsed = 0;
        recording = true;
        recProc.running = true;
        Toast.showNotice("Recording Started", `${backend} · ${region ? "Region" : "Fullscreen"}`, "screen_record");
    }

    function stop(): void {
        if (!recording)
            return;
        stopProc.command = ["pkill", "-INT", "-x", backend];
        stopProc.running = true;
    }

    Component.onCompleted: detect()

    Timer {
        interval: 1000
        repeat: true
        running: root.recording
        onTriggered: root.elapsed++
    }

    Process {
        id: detectProc

        command: ["sh", "-c", "for b in wf-recorder wl-screenrec gpu-screen-recorder; do command -v \"$b\" >/dev/null 2>&1 && { echo \"$b\"; exit 0; }; done"]
        stdout: StdioCollector {
            onStreamFinished: root.backend = text.trim()
        }
    }

    Process {
        id: recProc

        onExited: (code, status) => {
            const wasRecording = root.recording;
            root.recording = false;
            if (wasRecording && root.lastFile !== "") {
                const name = root.lastFile.split("/").pop();
                Toast.showNotice("Recording Saved", `${name} (${root.formatted})`, "video_file");
            }
        }
    }

    Process {
        id: stopProc
    }

    IpcHandler {
        target: "recorder"

        function toggle(): void {
            root.toggle(false);
        }

        function toggleRegion(): void {
            root.toggle(true);
        }

        function start(): void {
            root.start(false);
        }

        function stop(): void {
            root.stop();
        }

        function status(): string {
            return root.recording ? `recording (${root.formatted})` : (root.available ? `idle (${root.backend})` : "unavailable");
        }
    }
}
