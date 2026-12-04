pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// A deck summoned at the screen centre by IPC / keybind.
Singleton {
    id: root

    property bool open: false
    property bool centered: true
    property real x: 0
    property real y: 0

    function show(center: bool): void {
        Requests.closeOverlays("summon");
        centered = true;
        open = true;
    }

    function hide(): void {
        open = false;
    }

    function toggle(center: bool): void {
        if (open)
            hide();
        else
            show(center);
    }

    IpcHandler {
        target: "summon"

        function toggle(): void {
            root.toggle(true);
        }

        function open(): void {
            root.show(true);
        }

        function center(): void {
            root.toggle(true);
        }

        function hide(): void {
            root.hide();
        }
    }
}
