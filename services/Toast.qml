pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Ephemeral shell feedback toasts (inspired by Noctalia's ToastService).
Singleton {
    id: root

    property bool shown: false
    property string titleText: ""
    property string descText: ""
    property string iconName: "info"
    property string kind: "notice"

    function show(title: string, description = "", icon = "info", k = "notice", duration = 3000): void {
        titleText = title;
        descText = description;
        iconName = icon || (k === "error" ? "error" : k === "warning" ? "warning" : "info");
        kind = k || "notice";
        shown = true;
        hideTimer.interval = Math.max(1200, duration || 3000);
        hideTimer.restart();
        if (kind === "error" || kind === "warning")
            Sound.playAction(kind);
    }

    function showNotice(title: string, description = "", icon = "info", duration = 3000): void {
        show(title, description, icon, "notice", duration);
    }

    function showWarning(title: string, description = "", duration = 4000): void {
        show(title, description, "warning", "warning", duration);
    }

    function showError(title: string, description = "", duration = 6000): void {
        show(title, description, "error", "error", duration);
    }

    function dismissToast(): void {
        hideTimer.stop();
        shown = false;
    }

    Timer {
        id: hideTimer

        onTriggered: root.shown = false
    }

    IpcHandler {
        target: "toast"

        function send(title: string, body: string, kind: string): void {
            const k = (kind || "notice").toLowerCase();
            if (k === "warning")
                root.showWarning(title, body);
            else if (k === "error")
                root.showError(title, body);
            else
                root.showNotice(title, body);
        }

        function dismiss(): void {
            root.dismissToast();
        }
    }
}
