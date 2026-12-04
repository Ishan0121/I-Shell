pragma Singleton

import QtQuick
import Quickshell

// HDR state of HDR-capable monitors, read from Compositor's output list and
// toggled via `umbriel config set output.<name>.hdr <on|off>`.
Singleton {
    id: root

    readonly property list<var> monitors: Compositor.monitors.filter(o => o.hdr).map(o => ({
                name: o.name,
                description: o.description ?? "",
                on: !!o.hdrActive
            }))
    readonly property string activeName: Compositor.focusedMonitor?.name ?? ""
    readonly property var active: monitors.find(m => m.name === activeName) ?? null

    function toggle(name: string): void {
        const mon = monitors.find(m => m.name === name);
        const next = mon?.on ? "off" : "on";
        Compositor.setConfig(`output.${name}.hdr`, next);
        settle.restart();
    }

    Timer {
        id: settle

        interval: 400
        onTriggered: Compositor.refreshOutputs()
    }
}
