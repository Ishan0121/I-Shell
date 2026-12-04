import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// Voxtype dictation OSD matching Osd.qml's minimal / normal / large presets.
Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
        id: root

        required property ShellScreen modelData
        readonly property string osdSize: Config.osd.size || "normal"   // minimal | normal | large
        readonly property bool isMinimal: osdSize === "minimal"
        readonly property bool isNormal: osdSize === "normal"
        readonly property bool isLarge: osdSize === "large"
        readonly property string focusedScreen: (Compositor.focusedMonitor?.name ?? "") || ShellState.activeScreen
        readonly property string targetPref: Config.osd.displayTarget || "active"
        readonly property bool focused: targetPref === "all"
            || (targetPref === "active"
                ? (focusedScreen !== "" ? ((modelData?.name ?? "") === focusedScreen) : (Compositor.monitorFor(modelData)?.focused ?? false))
                : (modelData?.name ?? "") === targetPref)
        readonly property bool showHere: focused && Voxtype.active
        readonly property bool isTranscribing: Voxtype.state === "transcribing"
        readonly property string position: Config.osd.position || "bottom-center"
        readonly property bool atTop: position.startsWith("top")
        readonly property bool atLeft: position.endsWith("left")
        readonly property bool atRight: position.endsWith("right")
        readonly property bool barPinned: ShellState.barPinned || !Config.bar.autoHide
        readonly property bool osdCollision: !atTop && !atLeft && !atRight && ShellState.osdActive
        readonly property int segments: isMinimal ? 14 : isNormal ? 28 : 50

        property real nowMs: Date.now()
        property real pulsePhase: 0

        function clockText(): string {
            const start = Voxtype.session?.started_at_ms ?? 0;
            if (!start || !Voxtype.recording)
                return "···";
            const secs = Math.max(0, Math.floor((nowMs - start) / 1000));
            const m = Math.floor(secs / 60);
            const s = secs % 60;
            return `${String(m).padStart(2, "0")}:${s < 10 ? "0" : ""}${s}`;
        }

        screen: modelData
        visible: showHere || panel.hiding
        WlrLayershell.namespace: "i-shell-osd"
        WlrLayershell.layer: Config.osd.overlayLayer ? WlrLayer.Overlay : WlrLayer.Top
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"
        mask: Region {}

        anchors {
            top: atTop
            bottom: !atTop
            left: atLeft
            right: atRight
        }

        margins {
            top: atTop ? 24 + (Theme.barTop && barPinned ? Config.barWidth : 0) : 0
            bottom: !atTop ? (48 + (osdCollision ? ShellState.osdHeight + 12 : 0)) : 0
            left: atLeft ? 20 + (!Theme.barTop && !Theme.barRight && barPinned ? Config.barWidth : 0) : 0
            right: atRight ? 20 + (Theme.barRight && barPinned ? Config.barWidth : 0) : 0
        }

        implicitWidth: root.isMinimal ? 272 : root.isNormal ? 416 : 600
        implicitHeight: root.isMinimal ? 44 : root.isNormal ? 68 : 106

        onShowHereChanged: {
            if (showHere) {
                if (!panel.shown || panel.hiding)
                    panel.show(200);
            } else if (panel.shown) {
                panel.hide(160);
            }
        }

        Timer {
            interval: 250
            repeat: true
            running: root.showHere && Voxtype.recording
            triggeredOnStart: true
            onTriggered: root.nowMs = Date.now()
        }

        NumberAnimation on pulsePhase {
            running: root.showHere && root.isTranscribing
            loops: Animation.Infinite
            from: 0
            to: 1
            duration: 900
        }

        Wipe {
            id: panel

            dir: root.atTop ? "down" : "up"
            progress: 0
            anchors.fill: parent

            Rectangle {
                anchors.fill: parent
                color: Tokens.surface
                border.width: 1
                border.color: Tokens.line2

                Corners {
                    color: Tokens.accent
                }
            }

            Rectangle {
                id: iconBlock

                width: root.isMinimal ? 44 : root.isNormal ? 54 : 72
                height: parent.height
                color: Voxtype.recording ? Tokens.inv : Tokens.surface2

                Icon {
                    anchors.centerIn: parent
                    text: root.isTranscribing ? "graphic_eq" : "mic"
                    color: Voxtype.recording ? (Voxtype.vad ? Tokens.accent : Tokens.invFg) : Tokens.fg
                    font.pixelSize: root.isMinimal ? 19 : root.isNormal ? 23 : 28
                }
            }

            Item {
                id: middle

                x: iconBlock.width + (root.isMinimal ? 12 : root.isNormal ? 14 : 18)
                width: parent.width - iconBlock.width - number.width - (root.isMinimal ? 24 : root.isNormal ? 28 : 36)
                height: parent.height

                Row {
                    visible: !root.isMinimal
                    y: root.isNormal ? 9 : 13
                    spacing: 10

                    Tag {
                        text: Voxtype.state === "streaming" ? "STREAMING" : root.isTranscribing ? "TRANSCRIBING" : "DICTATION"
                        accent: Voxtype.recording
                    }

                    Txt {
                        visible: Tokens.zh && root.isLarge
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.isTranscribing ? "轉錄" : "語音"
                        color: Tokens.mute
                        font.family: Tokens.cjk
                        font.pixelSize: 11
                    }
                }

                Lbl {
                    visible: !root.isMinimal
                    anchors.right: parent.right
                    y: root.isNormal ? 13 : 17
                    width: Math.min(implicitWidth, Math.max(40, parent.width - (root.isNormal ? 110 : 170)))
                    elide: Text.ElideRight
                    text: {
                        const mod = (Voxtype.session?.model ?? "").toUpperCase();
                        return mod ? `VOXTYPE · ${mod}` : "VOXTYPE · INPUT";
                    }
                }

                // Segmented level meter
                Row {
                    y: root.isMinimal ? Math.round((parent.height - 10) / 2) : root.isNormal ? 38 : 44
                    spacing: root.isMinimal ? 2 : 3

                    Repeater {
                        model: root.segments

                        Rectangle {
                            required property int index
                            readonly property int litCount: Math.round(Math.max(0.06, Voxtype.peak) * root.segments)
                            readonly property int sweepPos: Math.floor(root.pulsePhase * root.segments)
                            readonly property bool lit: root.isTranscribing ? Math.abs(index - sweepPos) <= 2 : index < litCount
                            readonly property real segGap: root.isMinimal ? 2 : 3

                            width: Math.max(2, (middle.width - (root.segments - 1) * segGap) / root.segments)
                            height: root.isMinimal ? 10 : root.isNormal ? 16 : 22
                            color: lit
                                ? (root.isTranscribing ? Tokens.accent : (index === litCount - 1 ? Tokens.accent : (index >= Math.round(root.segments * 0.84) ? Tokens.warn : Tokens.fg)))
                                : Tokens.line2
                        }
                    }
                }

                Repeater {
                    model: root.isLarge ? 5 : 0

                    Lbl {
                        required property int index

                        x: index * (middle.width / 4) - (index === 4 ? implicitWidth : index === 0 ? 0 : implicitWidth / 2)
                        y: 74
                        text: root.isTranscribing ? ["··", "25", "50", "75", "··"][index] : String(index * 25)
                        size: 9
                    }
                }
            }

            Rectangle {
                x: number.x
                width: 1
                height: parent.height
                color: Tokens.line2
            }

            Item {
                id: number

                anchors.right: parent.right
                width: root.isMinimal ? 62 : root.isNormal ? 92 : 140
                height: parent.height

                Txt {
                    anchors.centerIn: parent
                    text: root.clockText()
                    font.family: Tokens.display
                    font.weight: Tokens.heavy
                    font.pixelSize: root.isMinimal ? 14 : root.isNormal ? 22 : (root.isTranscribing ? 38 : 34)
                    color: Voxtype.recording ? Tokens.fg : Tokens.mute
                }
            }
        }
    }
}
