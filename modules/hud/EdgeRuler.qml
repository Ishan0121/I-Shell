import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// Screen-edge blueprint ruler: 100 ticks with 10..100 labels for battery %
// plus optional time readout and/or 4x4 BCD binary-dot clock.
PanelWindow {
    id: root

    readonly property var monitor: Compositor.monitors.find(m => m.name === (root.screen?.name ?? "")) ?? null
    readonly property bool isActiveDisplay: root.monitor?.focused ?? false
    readonly property bool hasFullscreen: onScreen.workspace?.hasFullscreen ?? false
    readonly property string side: Config.edgeRuler.side || "right"
    readonly property bool isRight: side === "right"
    readonly property int edgeMargin: Theme.frame ? Config.borderThickness : 0
    readonly property real batFrac: Battery.laptop ? Math.max(0, Math.min(1, Battery.percent / 100)) : 0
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

    visible: Config.edgeRuler.enabled && isActiveDisplay && !hasFullscreen
    WlrLayershell.namespace: "i-shell-edgeruler"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {}

    anchors {
        top: true
        bottom: true
        left: !isRight
        right: isRight
    }

    margins {
        top: edgeMargin + 8
        bottom: edgeMargin + 8
        left: !isRight ? edgeMargin : 0
        right: isRight ? edgeMargin : 0
    }

    implicitWidth: 34

    Column {
        anchors.fill: parent
        spacing: 8

        // Optional digital time badge at top of ruler
        Rectangle {
            visible: Config.edgeRuler.showTime
            anchors.horizontalCenter: parent.horizontalCenter
            width: 30
            height: timeCol.implicitHeight + 8
            color: Tokens.alpha(Tokens.inv, 0.88)

            Rectangle {
                width: parent.width
                height: 2
                color: Tokens.accent
            }

            Column {
                id: timeCol

                anchors.centerIn: parent
                spacing: 0

                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String(Config.formatHour(clock.hours)).padStart(2, "0")
                    color: Tokens.invFg
                    font.family: Tokens.mono
                    font.weight: Tokens.bold
                    font.pixelSize: 10
                }
                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String(clock.minutes).padStart(2, "0")
                    color: Tokens.invMute
                    font.family: Tokens.mono
                    font.weight: Tokens.bold
                    font.pixelSize: 10
                }
            }
        }

        // Optional 4x4 BCD Binary-Dot Clock (H1 H2 M1 M2, 8-4-2-1 top-to-bottom)
        Item {
            visible: Config.edgeRuler.binaryClock
            anchors.horizontalCenter: parent.horizontalCenter
            width: 28
            height: 28

            readonly property var digits: [
                Math.floor(Config.formatHour(clock.hours) / 10),
                Config.formatHour(clock.hours) % 10,
                Math.floor(clock.minutes / 10),
                clock.minutes % 10
            ]

            Grid {
                anchors.centerIn: parent
                columns: 4
                columnSpacing: 3
                rowSpacing: 3

                Repeater {
                    model: 16

                    Rectangle {
                        required property int index
                        readonly property int col: index % 4
                        readonly property int bit: 3 - Math.floor(index / 4)
                        readonly property bool on: ((parent.parent.digits[col] >> bit) & 1) === 1

                        width: 4
                        height: 4
                        color: on ? Tokens.accent : Tokens.alpha(Tokens.fg, 0.18)
                    }
                }
            }
        }

        // 100-tick Battery Ruler (0 at bottom -> 100 at top)
        Item {
            id: rulerArea

            visible: Config.edgeRuler.showBattery && Battery.laptop
            width: parent.width
            height: Math.max(120, parent.height - (Config.edgeRuler.showTime ? 44 : 0) - (Config.edgeRuler.binaryClock ? 36 : 0))

            Canvas {
                id: rulerCanvas

                anchors.fill: parent
                readonly property real frac: root.batFrac
                readonly property bool chg: root.charging
                readonly property bool low: root.batLow
                readonly property bool rightSide: root.isRight
                readonly property color cFg: Tokens.fg
                readonly property color cDim: Tokens.alpha(Tokens.fg, 0.24)
                readonly property color cAcc: Tokens.accent
                readonly property color cWarn: Tokens.warn
                readonly property color cMute: Tokens.mute

                onFracChanged: requestPaint()
                onChgChanged: requestPaint()
                onLowChanged: requestPaint()
                onRightSideChanged: requestPaint()
                onHeightChanged: requestPaint()
                Component.onCompleted: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const padY = 6;
                    const span = Math.max(10, height - padY * 2);
                    const activeColor = low ? cWarn : (chg ? cAcc : cFg);

                    ctx.font = "bold 8px monospace";
                    ctx.textBaseline = "middle";
                    ctx.textAlign = rightSide ? "right" : "left";

                    for (let i = 0; i <= 100; i += 2) {
                        const y = height - padY - (i / 100) * span;
                        const major = i % 10 === 0;
                        const mid = i % 5 === 0;
                        const len = major ? 12 : mid ? 7 : 4;
                        const lit = (i / 100) <= frac + 0.005;

                        ctx.fillStyle = lit ? activeColor : cDim;
                        const x = rightSide ? (width - len) : 0;
                        ctx.fillRect(x, Math.round(y), len, major ? 1.5 : 1);

                        if (major && i > 0 && i < 100) {
                            ctx.fillStyle = lit ? activeColor : cMute;
                            ctx.fillText(String(i), rightSide ? width - 15 : 15, Math.round(y));
                        }
                    }
                }
            }
        }
    }
}
