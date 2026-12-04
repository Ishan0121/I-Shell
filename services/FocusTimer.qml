pragma Singleton

import QtQuick
import Quickshell

// Lightweight focus / Pomodoro countdown timer with sound & notification on completion.
Singleton {
    id: root

    property int remainingSecs: 0
    property int totalSecs: 0
    property bool running: false

    readonly property string formatted: {
        const m = Math.floor(remainingSecs / 60);
        const s = remainingSecs % 60;
        return `${String(m).padStart(2, "0")}:${s < 10 ? "0" : ""}${s}`;
    }

    function startMinutes(mins: int): void {
        totalSecs = mins * 60;
        remainingSecs = totalSecs;
        running = true;
        Toast.showNotice("Focus Timer", `${mins}m started`, "timer");
    }

    function togglePause(): void {
        if (remainingSecs > 0)
            running = !running;
    }

    function stop(): void {
        running = false;
        remainingSecs = 0;
        totalSecs = 0;
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.running && root.remainingSecs > 0
        onTriggered: {
            root.remainingSecs--;
            if (root.remainingSecs <= 0) {
                root.running = false;
                Sound.playAction("action");
                Toast.showNotice("Focus Timer", "Session complete!", "alarm");
                Quickshell.execDetached(["notify-send", "-a", "I-Shell", "-i", "alarm", "Focus Timer", "Your focus session is complete."]);
            }
        }
    }
}
