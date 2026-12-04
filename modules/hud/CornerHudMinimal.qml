import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// Minimal click-through corner telemetry HUD in I-Shell's lab design language:
// sits flush in any corner, follows the focused display, and hides on empty
// desktops or fullscreen windows.
PanelWindow {
    id: root

    property ShellScreen targetScreen: null
    readonly property var monitor: Compositor.monitors.find(m => m.name === ((targetScreen ?? root.screen)?.name ?? "")) ?? null
    readonly property bool isActiveDisplay: root.monitor?.focused ?? false
    readonly property bool hasFullscreen: onScreen.workspace?.hasFullscreen ?? false
    property bool hasWindows: false
    readonly property list<string> items: Config.hud.items
    property bool faded: false
    property bool peekActive: true
    readonly property bool shown: Config.hud.enabled && isActiveDisplay && !hasFullscreen && items.length > 0 && (!Config.hud.hideOnEmptyDesktop || hasWindows) && ((Config.hud.autoHideSeconds ?? 0) <= 0 || peekActive)
    readonly property string pos: Config.hud.position || "top-right"
    readonly property bool isTop: pos.startsWith("top")
    readonly property bool isLeft: pos.endsWith("left")
    readonly property bool isRight: pos.endsWith("right")
    readonly property real op: Math.max(0, Math.min(1, Config.hud.opacity ?? 0.72))
    readonly property int margin: Theme.frame ? Config.borderThickness : 0
    property bool watching: false

    function refreshWindows(): void {
        hasWindows = root.monitor ? Compositor.workspaceHasWindows(root.monitor, onScreen.workspace) : false;
    }

    function syncWatch(): void {
        if (shown && !watching) {
            watching = true;
            Resources.watchers++;
        } else if (!shown && watching) {
            watching = false;
            Resources.watchers--;
        }
    }

    onMonitorChanged: Qt.callLater(refreshWindows)
    onShownChanged: syncWatch()
    Component.onCompleted: {
        syncWatch();
        Qt.callLater(refreshWindows);
    }
    Component.onDestruction: {
        if (watching) {
            watching = false;
            Resources.watchers--;
        }
    }

    Connections {
        target: Compositor
        function onToplevelsChanged(): void { Qt.callLater(root.refreshWindows); }
        function onMonitorsChanged(): void { Qt.callLater(root.refreshWindows); }
        function onWorkspacesChanged(): void { Qt.callLater(root.refreshWindows); }
    }

    Connections {
        target: onScreen
        function onWorkspaceChanged(): void {
            Qt.callLater(root.refreshWindows);
            root.triggerPeek();
        }
    }

    onIsActiveDisplayChanged: {
        if (isActiveDisplay)
            triggerPeek();
    }

    function triggerPeek(): void {
        if ((Config.hud.autoHideSeconds ?? 0) > 0) {
            peekActive = true;
            peekTimer.restart();
        }
    }

    Timer {
        id: peekTimer

        interval: Math.max(1000, (Config.hud.autoHideSeconds ?? 0) * 1000)
        onTriggered: root.peekActive = false
    }

    Timer {
        id: fadeTimer

        interval: 1800
        onTriggered: root.faded = false
    }

    Region {
        id: emptyMask
    }

    MonitorWorkspace {
        id: onScreen

        monitor: root.monitor
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    visible: shown || strip.opacity > 0.01
    WlrLayershell.namespace: "i-shell-hud"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    mask: (!Config.hud.fadeOnHover || root.faded) ? emptyMask : null

    anchors {
        top: isTop
        bottom: !isTop
        left: isLeft
        right: isRight
    }

    margins {
        top: isTop ? margin : 0
        bottom: !isTop ? margin : 0
        left: isLeft ? margin : 0
        right: isRight ? margin : 0
    }

    implicitWidth: strip.implicitWidth
    implicitHeight: strip.implicitHeight

    Rectangle {
        id: strip

        y: root.shown ? 0 : (root.isTop ? -8 : 8)
        opacity: !root.shown ? 0 : (root.faded ? 0.08 : 1)
        implicitWidth: row.implicitWidth + 20
        implicitHeight: 30
        color: Tokens.alpha(Tokens.surface, root.op)
        border.width: root.op > 0.04 ? 1 : 0
        border.color: Tokens.alpha(Tokens.line2, Math.min(1, root.op + 0.18))

        HoverHandler {
            enabled: Config.hud.fadeOnHover && root.shown && !root.faded
            onHoveredChanged: {
                if (hovered) {
                    root.faded = true;
                    fadeTimer.restart();
                }
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Tokens.ms(200)
                easing.type: Easing.OutCubic
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: Tokens.ms(200)
                easing.type: Easing.OutCubic
            }
        }

        Corners {
            visible: root.op > 0.04
            inset: 0
            len: 6
        }

        Row {
            id: row

            anchors.centerIn: parent
            spacing: 10

            // Live accent pip
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 5
                height: 5
                color: Tokens.accent
            }

            // Workspace
            Row {
                visible: root.items.includes("ws") && onScreen.name !== ""
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "WS"
                    color: Tokens.mute
                    size: 9
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Compositor.workspaceLabel(root.monitor, onScreen.workspace)
                    color: Tokens.fg
                    font.family: Tokens.mono
                    font.weight: Tokens.bold
                    font.pixelSize: 11
                }
            }

            // CPU
            Row {
                visible: root.items.includes("cpu")
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Rectangle {
                    visible: root.items.includes("ws") && onScreen.name !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: Tokens.line2
                }
                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "CPU"
                    color: Tokens.mute
                    size: 9
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${String(Math.round(Resources.cpu * 100)).padStart(2, "0")}%`
                    color: Resources.cpu > 0.85 ? Tokens.warn : Tokens.fg
                    font.family: Tokens.mono
                    font.weight: Tokens.bold
                    font.pixelSize: 11
                }
            }

            // Temp
            Row {
                visible: root.items.includes("temp") && Resources.cpuTemp > 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Rectangle {
                    visible: root.items.includes("cpu") || (root.items.includes("ws") && onScreen.name !== "")
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: Tokens.line2
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${Math.round(Resources.cpuTemp)}°C`
                    color: Resources.cpuTemp >= 80 ? Tokens.warn : Tokens.accentText
                    font.family: Tokens.mono
                    font.weight: Tokens.bold
                    font.pixelSize: 11
                }
            }

            // RAM
            Row {
                visible: root.items.includes("mem")
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Rectangle {
                    visible: (root.items.includes("temp") && Resources.cpuTemp > 0) || root.items.includes("cpu") || (root.items.includes("ws") && onScreen.name !== "")
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: Tokens.line2
                }
                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "RAM"
                    color: Tokens.mute
                    size: 9
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${String(Math.round(Resources.memRatio * 100)).padStart(2, "0")}%`
                    color: Resources.memRatio > 0.85 ? Tokens.warn : Tokens.fg
                    font.family: Tokens.mono
                    font.weight: Tokens.bold
                    font.pixelSize: 11
                }
            }

            // Net
            Row {
                visible: root.items.includes("net")
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Rectangle {
                    visible: root.items.includes("mem") || (root.items.includes("temp") && Resources.cpuTemp > 0) || root.items.includes("cpu") || (root.items.includes("ws") && onScreen.name !== "")
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: Tokens.line2
                }
                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "NET"
                    color: Tokens.mute
                    size: 9
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Net.wiredConnected ? "LAN" : Net.activeWifi ? `${Math.round(Net.activeWifi.signalStrength * 100)}%` : "OFF"
                    color: (Net.wiredConnected || Net.activeWifi) ? Tokens.fg : Tokens.mute
                    font.family: Tokens.mono
                    font.weight: Tokens.bold
                    font.pixelSize: 11
                }
            }

            // Net Speed (Download / Upload)
            Row {
                visible: root.items.includes("netspeed")
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Rectangle {
                    visible: root.items.includes("net") || root.items.includes("mem") || (root.items.includes("temp") && Resources.cpuTemp > 0) || root.items.includes("cpu") || (root.items.includes("ws") && onScreen.name !== "")
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: Tokens.line2
                }
                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "SPD"
                    color: Tokens.mute
                    size: 9
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: `↓${Resources.formatSpeed(Resources.netRx)}/s ↑${Resources.formatSpeed(Resources.netTx)}/s`
                    color: Tokens.fg
                    font.family: Tokens.mono
                    font.weight: Tokens.bold
                    font.pixelSize: 11
                }
            }

            // Vol
            Row {
                visible: root.items.includes("vol")
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Rectangle {
                    visible: root.items.includes("net") || root.items.includes("mem") || (root.items.includes("temp") && Resources.cpuTemp > 0) || root.items.includes("cpu") || (root.items.includes("ws") && onScreen.name !== "")
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: Tokens.line2
                }
                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "VOL"
                    color: Tokens.mute
                    size: 9
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Audio.muted ? "MUTE" : `${String(Math.round(Audio.volume * 100)).padStart(2, "0")}%`
                    color: Audio.muted ? Tokens.mute : Tokens.fg
                    font.family: Tokens.mono
                    font.weight: Tokens.bold
                    font.pixelSize: 11
                }
            }

            // Battery
            Row {
                visible: root.items.includes("battery") && Battery.laptop
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Rectangle {
                    visible: root.items.includes("vol") || root.items.includes("net") || root.items.includes("mem") || (root.items.includes("temp") && Resources.cpuTemp > 0) || root.items.includes("cpu") || (root.items.includes("ws") && onScreen.name !== "")
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: Tokens.line2
                }
                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Battery.device?.state === 1 ? "CHG" : "BAT"
                    color: Battery.device?.state === 1 ? Tokens.accentText : Tokens.mute
                    size: 9
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${Battery.percent}%`
                    color: Battery.percent <= 15 && Battery.device?.state !== 1 ? Tokens.warn : Tokens.fg
                    font.family: Tokens.mono
                    font.weight: Tokens.bold
                    font.pixelSize: 11
                }
            }

            // Time (inverted accent badge)
            Row {
                visible: root.items.includes("time")
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    height: 20
                    width: timeLbl.implicitWidth + 12
                    color: Tokens.inv

                    Rectangle {
                        width: 3
                        height: parent.height
                        color: Tokens.accent
                    }

                    Txt {
                        id: timeLbl

                        anchors.centerIn: parent
                        text: Config.formatTime(clock.date)
                        color: Tokens.invFg
                        font.family: Tokens.mono
                        font.weight: Tokens.bold
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
