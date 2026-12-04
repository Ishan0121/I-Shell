import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// Ephemeral bottom-center shell feedback toast (click-through).
Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
        id: root

        required property ShellScreen modelData
        readonly property string activeScreenName: (Compositor.focusedMonitor?.name ?? "") || ShellState.activeScreen
        readonly property string targetPref: Config.osd.displayTarget || "active"
        readonly property bool targetMonitor: targetPref === "all"
            || (targetPref === "active"
                ? (activeScreenName !== "" ? (modelData?.name ?? "") === activeScreenName : (Compositor.monitorFor(modelData)?.focused ?? false))
                : (modelData?.name ?? "") === targetPref)
        readonly property bool isWarn: Toast.kind === "warning" || Toast.kind === "error"
        readonly property bool active: targetMonitor && Toast.shown
        readonly property bool osdCollision: (Config.osd.position || "bottom-center") === "bottom-center" && ShellState.osdActive

        screen: modelData
        visible: targetMonitor && (Toast.shown || box.opacity > 0.01)
        WlrLayershell.namespace: "i-shell-toast"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"
        mask: Region {}

        anchors {
            bottom: true
        }
        margins {
            bottom: 42 + (osdCollision ? ShellState.osdHeight + 12 : 0)
        }

        implicitWidth: Math.min(540, Math.max(260, row.implicitWidth + 36))
        implicitHeight: Math.max(48, row.implicitHeight + 24)

        Rectangle {
            id: box

            anchors.fill: parent
            anchors.margins: 4
            color: root.isWarn ? Tokens.warnBg : Tokens.inv
            border.width: 1
            border.color: root.isWarn ? Tokens.warn : Tokens.line3
            opacity: root.active ? 1 : 0
            transform: Translate {
                y: root.active ? 0 : 14
                Behavior on y {
                    NumberAnimation {
                        duration: Tokens.ms(200)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.ease
                    }
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Tokens.ms(160)
                }
            }

            Rectangle {
                width: 4
                height: parent.height
                color: root.isWarn ? Tokens.warn : Tokens.accent
            }

            Corners {
                inset: -3
                len: 8
                color: root.isWarn ? Tokens.warn : Tokens.accent
            }

            RowLayout {
                id: row

                anchors.centerIn: parent
                width: parent.width - 28
                spacing: 12

                Icon {
                    text: Toast.iconName
                    color: root.isWarn ? Tokens.warn : Tokens.accent
                    font.pixelSize: 20
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Txt {
                        Layout.fillWidth: true
                        text: Toast.titleText
                        color: root.isWarn ? Tokens.warnFg : Tokens.invFg
                        font.family: Tokens.display
                        font.weight: Tokens.bold
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }

                    Lbl {
                        Layout.fillWidth: true
                        visible: Toast.descText !== ""
                        text: Toast.descText
                        color: root.isWarn ? Tokens.alpha(Tokens.warnFg, 0.7) : Tokens.invMute
                        elide: Text.ElideRight
                        size: 10
                    }
                }
            }
        }
    }
}
