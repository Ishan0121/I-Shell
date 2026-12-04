pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// Holds back notification popups and reduces shell motion when enabled.
Singleton {
    id: root

    readonly property string flag: `${Quickshell.env("XDG_RUNTIME_DIR")}/i-shell/gamemode`
    property bool enabled: false

    function set(on: bool): void {
        enabled = on;
        Quickshell.execDetached(["sh", "-c", on ? 'mkdir -p "$(dirname "$1")" && touch -- "$1"' : 'rm -f -- "$1"', "sh", flag]);
        if (Config.appearance.syncWmBorders) {
            if (on)
                Compositor.setConfig("animation.workspaces.enabled", "false");
            else
                Compositor.unsetConfig("animation.workspaces.enabled");
        }
        Toast.showNotice("Game Mode", on ? "Notification popups silenced" : "Normal mode restored", "sports_esports");
    }

    function toggle(): void {
        set(!enabled);
    }

    Process {
        running: true
        command: ["test", "-e", root.flag]
        onExited: code => root.enabled = code === 0
    }

    IpcHandler {
        target: "gameMode"

        function toggle(): void {
            root.toggle();
        }

        function enable(): void {
            root.set(true);
        }

        function disable(): void {
            root.set(false);
        }

        function isEnabled(): bool {
            return root.enabled;
        }
    }
}
