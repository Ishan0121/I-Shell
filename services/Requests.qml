pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// IPC entry points and modal overlay coordination across the shell.
Singleton {
    id: root

    property string targetScreen: ""
    property bool dashboardOpen: false
    property bool settingsOpen: false
    property string settingsSection: ""
    property bool playerOpen: false
    property bool deckOpen: false

    signal popout(string id)
    signal closePopouts()
    signal session()
    signal osd(string label, string icon, real value)
    signal previewStartup()

    function _resolveScreen(screenName = ""): string {
        return screenName || (Compositor.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "");
    }

    function closeOverlays(except = ""): void {
        if (except !== "launcher" && Launcher.open)
            Launcher.hide();
        if (except !== "clipboard" && Clipboard.open)
            Clipboard.hide();
        if (except !== "dashboard")
            dashboardOpen = false;
        if (except !== "settings")
            settingsOpen = false;
        if (except !== "player")
            playerOpen = false;
        if (except !== "deck")
            deckOpen = false;
        if (except !== "summon" && Summon.open)
            Summon.hide();
        if (except !== "localsend" && LocalSend.open)
            LocalSend.hide();
    }

    function openDashboard(screenName = ""): void {
        targetScreen = _resolveScreen(screenName);
        closeOverlays("dashboard");
        dashboardOpen = true;
    }

    function toggleDashboard(screenName = ""): void {
        if (dashboardOpen)
            dashboardOpen = false;
        else
            openDashboard(screenName);
    }

    function openSettings(screenName = "", section = ""): void {
        targetScreen = _resolveScreen(screenName);
        closeOverlays("settings");
        if (section) {
            settingsSection = "";
            settingsSection = section;
        }
        settingsOpen = true;
    }

    function toggleSettings(screenName = ""): void {
        if (settingsOpen)
            settingsOpen = false;
        else
            openSettings(screenName);
    }

    function openPlayer(screenName = ""): void {
        targetScreen = _resolveScreen(screenName);
        closeOverlays("player");
        playerOpen = true;
    }

    function togglePlayer(screenName = ""): void {
        if (playerOpen)
            playerOpen = false;
        else
            openPlayer(screenName);
    }

    function openDeck(screenName = ""): void {
        targetScreen = _resolveScreen(screenName);
        closeOverlays("deck");
        deckOpen = true;
    }

    function toggleDeck(screenName = ""): void {
        if (deckOpen)
            deckOpen = false;
        else
            openDeck(screenName);
    }

    // Compatibility router for any legacy `deck` callers
    function deckOn(view: string, screenName = ""): void {
        const v = view || "";
        if (v === "") {
            closeOverlays("");
            return;
        }
        const isToggle = v.startsWith("toggle:");
        const target = isToggle ? v.slice(7) : v;
        if (target === "dashboard")
            isToggle ? toggleDashboard(screenName) : openDashboard(screenName);
        else if (target === "settings")
            isToggle ? toggleSettings(screenName) : openSettings(screenName);
        else if (target === "player")
            isToggle ? togglePlayer(screenName) : openPlayer(screenName);
        else if (target === "deck")
            isToggle ? toggleDeck(screenName) : openDeck(screenName);
        else
            isToggle ? Launcher.toggle(screenName) : Launcher.show(screenName);
    }

    IpcHandler {
        target: "dashboard"

        function toggle(): void {
            root.toggleDashboard();
        }

        function open(): void {
            root.openDashboard();
        }

        function close(): void {
            root.dashboardOpen = false;
        }
    }

    IpcHandler {
        target: "settings"

        function toggle(): void {
            root.toggleSettings();
        }

        function open(): void {
            root.openSettings();
        }

        function openSection(section: string): void {
            root.openSettings("", section);
        }

        function close(): void {
            root.settingsOpen = false;
        }
    }

    IpcHandler {
        target: "player"

        function toggle(): void {
            root.togglePlayer();
        }

        function open(): void {
            root.openPlayer();
        }

        function close(): void {
            root.playerOpen = false;
        }
    }

    IpcHandler {
        target: "deck"

        function open(view: string): void {
            root.deckOn(view || "deck");
        }

        function toggle(view: string): void {
            root.deckOn("toggle:" + (view || "deck"));
        }

        function close(): void {
            root.closeOverlays("");
        }
    }

    IpcHandler {
        target: "osd"

        function display(label: string, icon: string, value: real): void {
            root.osd(label, icon, value);
        }
    }

    IpcHandler {
        target: "popout"

        function open(id: string): void {
            root.popout(id);
        }

        function close(): void {
            root.closePopouts();
        }

        function session(): void {
            root.session();
        }
    }

    IpcHandler {
        target: "screenshot"

        function region(): void {
            Picker.start("save");
        }

        function regionCopy(): void {
            Picker.start("copy");
        }

        function fullscreen(): void {
            Picker.fullscreen();
        }

        function full(): void {
            Picker.fullscreen();
        }

        function color(): void {
            Picker.pickColor();
        }

        function pickColor(): void {
            Picker.pickColor();
        }

        function cancel(): void {
            Picker.cancel();
        }

        function capture(mode: string, x: int, y: int, w: int, h: int): void {
            Picker.mode = mode === "copy" ? "copy" : "save";
            Picker.captureLive(x, y, w, h);
        }
    }
}
