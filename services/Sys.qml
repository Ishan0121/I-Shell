pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Host facts the shell prints as decoration: every one of them is real.
Singleton {
    id: root

    readonly property string user: Quickshell.env("USER") ?? ""
    readonly property string host: hostFile.text().trim()
    readonly property string kernel: kernelFile.text().trim()
    property real uptimeSec: 0
    readonly property string uptime: {
        const s = Math.floor(uptimeSec);
        const p = n => String(n).padStart(2, "0");
        return `${p(Math.floor(s / 3600))}:${p(Math.floor(s / 60) % 60)}`;
    }

    FileView {
        id: hostFile

        path: "/etc/hostname"
    }

    FileView {
        id: kernelFile

        path: "/proc/sys/kernel/osrelease"
    }

    FileView {
        id: uptimeFile

        path: "/proc/uptime"
        onLoaded: root.uptimeSec = parseFloat(text().split(" ")[0]) || 0
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: uptimeFile.reload()
    }
}
