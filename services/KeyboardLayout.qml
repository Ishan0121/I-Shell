pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Active keyboard layout tracker for Compositor and Niri.
Singleton {
    id: root

    property list<string> layouts: []
    property int currentIndex: 0
    readonly property string current: layouts[currentIndex] ?? ""
    readonly property string shortName: {
        const c = current;
        if (!c)
            return "";
        const paren = c.match(/\(([^)]+)\)/);
        if (paren && paren[1].length <= 4)
            return paren[1].toUpperCase();
        if (c.toLowerCase().includes("english"))
            return "US";
        return c.slice(0, 3).toUpperCase();
    }

    function refresh(): void {
        if (!probe.running && (Compositor.isHyprland || Compositor.isUmbriel || Compositor.isNiri))
            probe.running = true;
    }

    function switchNext(): void {
        if (Compositor.isHyprland)
            Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]);
        else if (Compositor.isNiri)
            Quickshell.execDetached(["niri", "msg", "action", "switch-layout", "next"]);
        else if (Compositor.isUmbriel)
            Quickshell.execDetached(["umbriel", "msg", "keyboard-layout-next"]);
        Qt.callLater(refresh);
    }

    Component.onCompleted: refresh()

    Connections {
        target: Compositor

        function onRawEvent(ev): void {
            if (ev?.event === "keyboard_layout" || ev?.event === "activelayout" || ev?.KeyboardLayoutsChanged || ev?.KeyboardLayoutSwitched)
                root.refresh();
        }
    }

    Process {
        id: probe

        command: Compositor.isHyprland ? ["hyprctl", "-j", "devices"] : Compositor.isNiri ? ["niri", "msg", "-j", "keyboard-layouts"] : ["umbriel", "keyboard-layouts"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (Compositor.isHyprland) {
                    try {
                        const data = JSON.parse(text);
                        const kbs = data?.keyboards ?? [];
                        const main = kbs.find(k => k.main) ?? kbs[0];
                        if (main?.active_keymap) {
                            root.layouts = [main.active_keymap];
                            root.currentIndex = 0;
                        }
                    } catch (e) {}
                    return;
                }
                if (Compositor.isNiri) {
                    try {
                        const data = JSON.parse(text);
                        root.layouts = data?.names ?? [];
                        root.currentIndex = data?.current_idx ?? 0;
                    } catch (e) {}
                    return;
                }
                const list = [];
                let cur = 0;
                for (const raw of text.split("\n")) {
                    const line = raw.trim();
                    if (!line)
                        continue;
                    if (line.startsWith("*")) {
                        cur = list.length;
                        list.push(line.slice(1).trim());
                    } else {
                        list.push(line);
                    }
                }
                root.layouts = list;
                root.currentIndex = cur;
            }
        }
    }
}
