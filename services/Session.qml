pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // the shell's own lock answers this; hyprlock only covers a shell that is gone
    signal lockRequested

    function lock(): void {
        root.lockRequested();
    }

    function suspend(): void {
        Quickshell.execDetached(["systemctl", "suspend"]);
    }

    function logout(): void {
        if (Compositor.isHyprland)
            Quickshell.execDetached(["hyprctl", "dispatch", "exit"]);
        else if (Compositor.isNiri)
            Quickshell.execDetached(["niri", "msg", "action", "quit", "--skip-confirmation"]);
        else if (Compositor.isUmbriel)
            Quickshell.execDetached(["umbriel", "msg", "session-quit", "skip-confirmation"]);
        else
            Quickshell.execDetached(["loginctl", "terminate-session", Quickshell.env("XDG_SESSION_ID") || "self"]);
    }

    function reboot(): void {
        Quickshell.execDetached(["systemctl", "reboot"]);
    }

    function shutdown(): void {
        Quickshell.execDetached(["systemctl", "poweroff"]);
    }

    IpcHandler {
        target: "session"

        function lock(): void {
            root.lock();
        }

        function suspend(): void {
            root.suspend();
        }

        function logout(): void {
            root.logout();
        }

        function reboot(): void {
            root.reboot();
        }

        function shutdown(): void {
            root.shutdown();
        }
    }
}
