import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// Keybind Cheatsheet overlay: filterable reference of I-Shell, Hyprland, and Compositor shortcuts.
// Toggled via `qs ipc call cheatsheet toggle` (SUPER + /).
Scope {
    id: root

    property bool open: false
    property string targetScreen: ""
    property string query: ""

    readonly property var entries: [
        // Launcher & Panels
        { cat: "LAUNCHER & PANELS", key: "SUPER + Space", desc: "Toggle App Launcher" },
        { cat: "LAUNCHER & PANELS", key: "SUPER + V", desc: "Clipboard History" },
        { cat: "LAUNCHER & PANELS", key: "ALT + Tab", desc: "Window Switcher (Launcher @)" },
        { cat: "LAUNCHER & PANELS", key: "SUPER + S", desc: "Control Center" },
        { cat: "LAUNCHER & PANELS", key: "SUPER + SHIFT + S", desc: "Open Settings" },
        { cat: "LAUNCHER & PANELS", key: "SUPER + D", desc: "Toggle Dashboard" },
        { cat: "LAUNCHER & PANELS", key: "SUPER + W", desc: "Wallpaper Picker (>wall)" },
        { cat: "LAUNCHER & PANELS", key: "SUPER + SHIFT + W", desc: "Next Wallpaper" },
        { cat: "LAUNCHER & PANELS", key: "SUPER + CTRL + W", desc: "Previous Wallpaper" },
        { cat: "LAUNCHER & PANELS", key: "SUPER + / · K", desc: "Toggle Keybind Cheatsheet" },
        { cat: "LAUNCHER & PANELS", key: "SUPER + H", desc: "Toggle VoxType Dictation" },

        // Window & Workspace Management
        { cat: "WINDOW & WORKSPACE", key: "SUPER + Return", desc: "Open Terminal" },
        { cat: "WINDOW & WORKSPACE", key: "SUPER + Q", desc: "Close Active Window" },
        { cat: "WINDOW & WORKSPACE", key: "SUPER + F", desc: "Toggle Fullscreen" },
        { cat: "WINDOW & WORKSPACE", key: "SUPER + T", desc: "Toggle Floating" },
        { cat: "WINDOW & WORKSPACE", key: "SUPER + Arrows", desc: "Move Focus" },
        { cat: "WINDOW & WORKSPACE", key: "SUPER + SHIFT + Arrows", desc: "Move Window" },
        { cat: "WINDOW & WORKSPACE", key: "SUPER + 1..0", desc: "Switch Workspace" },
        { cat: "WINDOW & WORKSPACE", key: "SUPER + SHIFT + 1..0", desc: "Move Window to Workspace" },

        // Notifications
        { cat: "NOTIFICATIONS", key: "SUPER + N", desc: "Dismiss Active / All Notifications" },
        { cat: "NOTIFICATIONS", key: "SUPER + ALT + N", desc: "Open Notification Center" },
        { cat: "NOTIFICATIONS", key: "SUPER + SHIFT + N", desc: "Toggle Do Not Disturb" },

        // Session & Power
        { cat: "SESSION & POWER", key: "SUPER + L / ALT+L", desc: "Lock Screen" },
        { cat: "SESSION & POWER", key: "SUPER + ALT + S", desc: "Suspend System" },
        { cat: "SESSION & POWER", key: "SUPER + ALT + R", desc: "Reboot System" },
        { cat: "SESSION & POWER", key: "SUPER + ALT + P", desc: "Power Off / Shutdown" },
        { cat: "SESSION & POWER", key: "SUPER + ALT + Q", desc: "Log Out" },
        { cat: "SESSION & POWER", key: "SUPER + X / Esc", desc: "Session Menu Popout" },

        // System Toggles
        { cat: "SYSTEM TOGGLES", key: "SUPER + ALT + W", desc: "Toggle Wi-Fi" },
        { cat: "SYSTEM TOGGLES", key: "SUPER + ALT + B", desc: "Toggle Bluetooth" },
        { cat: "SYSTEM TOGGLES", key: "SUPER + ALT + M", desc: "Toggle Microphone Mute" },
        { cat: "SYSTEM TOGGLES", key: "SUPER + ALT + V", desc: "Toggle Output Volume Mute" },
        { cat: "SYSTEM TOGGLES", key: "SUPER + ALT + T", desc: "Toggle Ink (Dark) / Paper (Light)" },
        { cat: "SYSTEM TOGGLES", key: "SUPER + ALT + I", desc: "Toggle Night Light" },
        { cat: "SYSTEM TOGGLES", key: "SUPER + ALT + C", desc: "Toggle Keep Awake (Caffeine)" },
        { cat: "SYSTEM TOGGLES", key: "SUPER + ALT + D", desc: "Toggle Pinned Side Rail" },
        { cat: "SYSTEM TOGGLES", key: "SUPER + SHIFT + D", desc: "Toggle Desktop Clock" },
        { cat: "SYSTEM TOGGLES", key: "SUPER + ALT + G", desc: "Toggle Screen Recorder" },

        // Screenshots & Media
        { cat: "SCREENSHOTS & MEDIA", key: "Print", desc: "Fullscreen Screenshot" },
        { cat: "SCREENSHOTS & MEDIA", key: "SUPER + Print", desc: "Region Screenshot (Save)" },
        { cat: "SCREENSHOTS & MEDIA", key: "SUPER + CTRL+SHIFT+S", desc: "Region Screenshot (Copy)" },
        { cat: "SCREENSHOTS & MEDIA", key: "XF86AudioRaise / Lower", desc: "Volume Up / Down" },
        { cat: "SCREENSHOTS & MEDIA", key: "XF86MonBrightnessUp/Dn", desc: "Brightness Up / Down" },
        { cat: "SCREENSHOTS & MEDIA", key: "XF86AudioPlay/Next/Prev", desc: "Media Playback Controls" }
    ]

    readonly property var filtered: {
        const q = query.trim().toLowerCase();
        if (!q)
            return entries;
        return entries.filter(e => e.cat.toLowerCase().includes(q) || e.key.toLowerCase().includes(q) || e.desc.toLowerCase().includes(q));
    }

    function toggle(): void {
        if (open) {
            open = false;
        } else {
            Requests.closeOverlays("cheatsheet");
            targetScreen = Compositor.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
            query = "";
            open = true;
        }
    }

    IpcHandler {
        target: "cheatsheet"

        function toggle(): void {
            root.toggle();
        }

        function open(): void {
            if (!root.open)
                root.toggle();
        }

        function close(): void {
            root.open = false;
        }
    }

    Variants {
        model: root.open ? Quickshell.screens : []

        delegate: PanelWindow {
            id: win

            required property ShellScreen modelData
            readonly property bool onScreen: root.targetScreen !== "" ? (modelData?.name ?? "") === root.targetScreen : (Compositor.monitorFor(modelData)?.focused ?? false)
            readonly property bool isActive: root.open && onScreen

            screen: modelData
            visible: isActive
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            WlrLayershell.namespace: "i-shell-cheatsheet"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: isActive ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            WlrLayershell.exclusionMode: ExclusionMode.Ignore

            onIsActiveChanged: {
                if (isActive) {
                    ShellState.touchScreen(modelData.name);
                    searchInput.forceActiveFocus();
                }
            }

            Shortcut {
                sequences: ["Escape"]
                enabled: win.isActive && !searchInput.activeFocus
                onActivated: root.open = false
            }

            Rectangle {
                anchors.fill: parent
                color: Tokens.alpha(Tokens.bg, 0.72)

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.open = false
                }
            }

            Rectangle {
                id: card

                readonly property real cardW: Math.min(1040, Math.max(520, win.width - 120))
                readonly property real cardH: Math.min(760, Math.max(400, win.height - 120))

                anchors.centerIn: parent
                width: cardW
                height: cardH
                color: Tokens.surface
                border.width: 1
                border.color: Tokens.line3

                MouseArea { anchors.fill: parent }

                Column {
                    anchors.fill: parent
                    anchors.margins: 28
                    spacing: 16

                    // Header
                    Item {
                        width: parent.width
                        height: 36

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 12

                            Tag { anchors.verticalCenter: parent.verticalCenter; text: "KEYBINDS" }
                            Txt {
                                anchors.verticalCenter: parent.verticalCenter
                                text: `I-SHELL · ${Compositor.compositor.toUpperCase()}`
                                color: Tokens.fg
                                font.family: Tokens.display
                                font.weight: Tokens.bold
                                font.pixelSize: 18
                                font.letterSpacing: 1.5
                            }
                        }

                        Btn {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: "ESC · CLOSE"
                            icon: "close"
                            onClicked: root.open = false
                        }
                    }

                    // Filter bar
                    Rectangle {
                        width: parent.width
                        height: 38
                        color: Tokens.surface2
                        border.width: 1
                        border.color: searchInput.activeFocus ? Tokens.accent : Tokens.line2

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "search"
                                font.pixelSize: 17
                                color: searchInput.activeFocus ? Tokens.accent : Tokens.mute
                            }

                            TextInput {
                                id: searchInput

                                width: parent.width - 90
                                height: parent.height
                                verticalAlignment: TextInput.AlignVCenter
                                color: Tokens.fg
                                font.family: Tokens.mono
                                font.pixelSize: 12
                                text: root.query
                                onTextChanged: root.query = text

                                Keys.onEscapePressed: {
                                    if (root.query !== "")
                                        root.query = "";
                                    else
                                        root.open = false;
                                }

                                Lbl {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    visible: !searchInput.text
                                    text: "FILTER BY KEY, CATEGORY, OR ACTION..."
                                    color: Tokens.mute
                                    size: 10
                                }
                            }

                            Lbl {
                                anchors.verticalCenter: parent.verticalCenter
                                text: `${root.filtered.length} BINDS`
                                color: Tokens.mute
                                size: 10
                            }
                        }
                    }

                    // 2-column scrollable grid of keybinds
                    Flickable {
                        width: parent.width
                        height: parent.height - 110
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: grid.implicitHeight + 16

                        Flow {
                            id: grid

                            width: parent.width
                            spacing: 10

                            Repeater {
                                model: root.filtered

                                Rectangle {
                                    required property var modelData

                                    width: Math.max(240, Math.floor((grid.width - 10) / 2))
                                    height: 44
                                    color: Tokens.surface2
                                    border.width: 1
                                    border.color: Tokens.line

                                    Row {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 12

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: Math.min(180, keyLbl.implicitWidth + 14)
                                            height: 24
                                            color: Tokens.alpha(Tokens.accent, 0.14)
                                            border.width: 1
                                            border.color: Tokens.alpha(Tokens.accent, 0.5)

                                            Lbl {
                                                id: keyLbl

                                                anchors.centerIn: parent
                                                width: parent.width - 8
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                                text: modelData.key
                                                color: Tokens.accent
                                                size: 10
                                            }
                                        }

                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: Math.max(0, parent.width - 196)
                                            spacing: 1

                                            Txt {
                                                width: parent.width
                                                elide: Text.ElideRight
                                                text: modelData.desc
                                                color: Tokens.fg
                                                font.family: Tokens.body
                                                font.pixelSize: 12
                                            }
                                            Lbl {
                                                width: parent.width
                                                elide: Text.ElideRight
                                                text: modelData.cat
                                                color: Tokens.mute
                                                size: 8
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
