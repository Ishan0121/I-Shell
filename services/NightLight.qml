pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// Blue-light filter using wlsunset, hyprsunset, or gammastep when installed.
Singleton {
    id: root

    property string backend: ""   // "" | "wlsunset" | "hyprsunset" | "gammastep"
    readonly property bool available: backend !== ""
    readonly property bool enabled: Config.nightLight.enabled
    readonly property int temp: Config.nightLight.temp

    function toggle(): void {
        if (!available) {
            Toast.showWarning("Night Light unavailable", "Install wlsunset, hyprsunset, or gammastep");
            return;
        }
        const next = !enabled;
        Config.setValue("nightLight", "enabled", next);
        Toast.showNotice("Night Light", next ? `${temp}K enabled` : "Disabled", next ? "nightlight" : "light_mode");
    }

    function setTemp(k: int): void {
        Config.setValue("nightLight", "temp", Math.max(2500, Math.min(6500, k)));
    }

    function apply(): void {
        if (!available)
            return;
        proc.running = false;
        if (!enabled)
            return;
        if (backend === "wlsunset")
            proc.command = ["wlsunset", "-T", String(temp + 1), "-t", String(temp)];
        else if (backend === "hyprsunset")
            proc.command = ["hyprsunset", "-t", String(temp)];
        else if (backend === "gammastep")
            proc.command = ["gammastep", "-O", String(temp)];
        proc.running = true;
    }

    onEnabledChanged: apply()
    onTempChanged: {
        if (enabled)
            reapply.restart();
    }

    Timer {
        id: reapply

        interval: 250
        onTriggered: root.apply()
    }

    Process {
        id: probe

        running: true
        command: ["sh", "-c", "for b in wlsunset hyprsunset gammastep; do command -v $b >/dev/null && { echo $b; exit 0; }; done; exit 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.backend = text.trim();
                if (root.available && root.enabled)
                    root.apply();
            }
        }
    }

    Process {
        id: proc
    }

    IpcHandler {
        target: "nightLight"

        function toggle(): void {
            root.toggle();
        }

        function enable(): void {
            if (!root.enabled)
                root.toggle();
        }

        function disable(): void {
            if (root.enabled)
                root.toggle();
        }

        function setTemp(kelvin: int): void {
            root.setTemp(kelvin);
        }
    }
}
