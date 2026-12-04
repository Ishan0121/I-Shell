import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// Left-edge compact micro-notch showing time (text and/or BCD dots) and battery %.
// Automatically hides when the Rail is pinned/peeked or a fullscreen window is active.
PanelWindow {
    id: root

    readonly property var monitor: Compositor.monitors.find(m => m.name === (root.screen?.name ?? "")) ?? null
    readonly property bool isActiveDisplay: root.monitor?.focused ?? false
    readonly property bool hasFullscreen: onScreen.workspace?.hasFullscreen ?? false
    readonly property bool railOpen: ShellState.barPinned || ShellState.barPeek
    readonly property int edgeMargin: Theme.frame ? Config.borderThickness : 0
    readonly property bool charging: Battery.device?.state === 1
    readonly property bool batLow: Battery.laptop && !charging && Battery.percent <= 15

    MonitorWorkspace {
        id: onScreen

        monitor: root.monitor
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    visible: Config.notch.enabled && isActiveDisplay && !hasFullscreen && !railOpen && (Config.notch.showTime || Config.notch.binaryClock || (Config.notch.showBattery && Battery.laptop))
    WlrLayershell.namespace: "i-shell-notch"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {}

    anchors {
        left: !Theme.barRight
        right: Theme.barRight
        top: true
    }

    margins {
        top: edgeMargin + 64
        left: !Theme.barRight ? edgeMargin : 0
        right: Theme.barRight ? edgeMargin : 0
    }

    implicitWidth: notchBox.implicitWidth
    implicitHeight: notchBox.implicitHeight

    Rectangle {
        id: notchBox

        implicitWidth: 30
        implicitHeight: col.implicitHeight + 14
        color: Tokens.alpha(Tokens.surface, 0.88)
        border.width: 1
        border.color: Tokens.line2

        Rectangle {
            width: 3
            height: parent.height
            anchors.left: !Theme.barRight ? parent.left : undefined
            anchors.right: Theme.barRight ? parent.right : undefined
            color: Tokens.accent
        }

        Column {
            id: col

            anchors.centerIn: parent
            spacing: 6

            Column {
                visible: Config.notch.showTime
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 0

                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String(Config.formatHour(clock.hours)).padStart(2, "0")
                    color: Tokens.fg
                    font.family: Tokens.mono
                    font.weight: Tokens.bold
                    font.pixelSize: 11
                }
                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String(clock.minutes).padStart(2, "0")
                    color: Tokens.fg2
                    font.family: Tokens.mono
                    font.weight: Tokens.bold
                    font.pixelSize: 11
                }
            }

            Grid {
                visible: Config.notch.binaryClock
                anchors.horizontalCenter: parent.horizontalCenter
                columns: 4
                columnSpacing: 2
                rowSpacing: 2

                readonly property var digits: [
                    Math.floor(Config.formatHour(clock.hours) / 10),
                    Config.formatHour(clock.hours) % 10,
                    Math.floor(clock.minutes / 10),
                    clock.minutes % 10
                ]

                Repeater {
                    model: 16

                    Rectangle {
                        required property int index
                        readonly property int colIdx: index % 4
                        readonly property int bit: 3 - Math.floor(index / 4)
                        readonly property bool on: ((parent.digits[colIdx] >> bit) & 1) === 1

                        width: 4
                        height: 4
                        color: on ? Tokens.accent : Tokens.alpha(Tokens.fg, 0.18)
                    }
                }
            }

            Rectangle {
                visible: (Config.notch.showTime || Config.notch.binaryClock) && Config.notch.showBattery && Battery.laptop
                anchors.horizontalCenter: parent.horizontalCenter
                width: 14
                height: 1
                color: Tokens.line2
            }

            Column {
                visible: Config.notch.showBattery && Battery.laptop
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 1

                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: `${Battery.percent}`
                    color: root.batLow ? Tokens.warn : (root.charging ? Tokens.accentText : Tokens.fg)
                    font.family: Tokens.mono
                    font.weight: Tokens.bold
                    font.pixelSize: 10
                }
                Lbl {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.charging ? "CHG" : "%"
                    color: Tokens.mute
                    size: 8
                }
            }
        }
    }
}
