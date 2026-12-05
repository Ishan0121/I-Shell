import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../../../config"
import "../../../services"
import "../../../ui"

// Outputs and inputs as lists to pick the default from, then a mixing desk:
// one vertical strip per application stream.
Item {
    id: root

    PwObjectTracker {
        objects: [...Audio.sinks, ...Audio.sources, ...Audio.streams]
    }

    Row {
        id: top

        width: parent.width
        spacing: 48

        Repeater {
            model: [["OUTPUT", "輸出", Audio.sinks, Audio.sink], ["INPUT", "輸入", Audio.sources, Audio.source]]

            Column {
                id: col

                required property var modelData
                required property int index
                readonly property bool out: index === 0

                width: (root.width - 48) / 2

                Sub {
                    width: parent.width
                    en: col.modelData[0]
                    zh: col.modelData[1]
                    extra: `${col.modelData[2].length} ${col.out ? "SINKS" : "SOURCES"}`
                }
                Repeater {
                    model: col.modelData[2]

                    Rectangle {
                        id: dev

                        required property PwNode modelData
                        readonly property bool cur: modelData === col.modelData[3]

                        width: col.width
                        height: 58
                        color: cur ? Tokens.inv : devHov.hovered ? Tokens.surface2 : "transparent"

                        Rectangle {
                            visible: dev.cur
                            width: 6
                            height: parent.height
                            color: Tokens.accent
                        }
                        Icon {
                            x: 22
                            anchors.verticalCenter: parent.verticalCenter
                            text: Audio.iconFor(dev.modelData)
                            color: dev.cur ? Tokens.invFg : Tokens.fg
                            font.pixelSize: 22
                        }
                        Column {
                            x: 62
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 180

                            Txt {
                                width: parent.width
                                text: Audio.displayName(dev.modelData)
                                color: dev.cur ? Tokens.invFg : Tokens.fg
                                font.family: Tokens.display
                                font.weight: Tokens.bold
                            }
                            Lbl {
                                width: parent.width
                                elide: Text.ElideMiddle
                                text: dev.modelData.name
                                color: dev.cur ? Tokens.invMute : Tokens.mute
                                size: 9
                            }
                        }
                        Lbl {
                            anchors.right: parent.right
                            anchors.rightMargin: 16
                            anchors.verticalCenter: parent.verticalCenter
                            strong: true
                            text: dev.cur ? "DEFAULT" : `${Math.round((dev.modelData.audio?.volume ?? 0) * 100)}`
                            color: dev.cur ? Tokens.accent : Tokens.fg
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: Tokens.line
                        }
                        HoverHandler {
                            id: devHov
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: col.out ? Audio.setSink(dev.modelData) : Audio.setSource(dev.modelData)
                        }
                    }
                }
                Level {
                    readonly property real cap: col.out ? Audio.maxVolume : 1.0

                    width: col.width
                    title: col.out ? "MASTER" : "GAIN"
                    zh: col.out ? "主音量" : "收音"
                    muted: col.out ? Audio.muted : Audio.sourceMuted
                    value: Math.max(0, Math.min(1, (col.out ? Audio.volume : Audio.sourceVolume) / cap))
                    readout: String(Math.round((col.out ? Audio.volume : Audio.sourceVolume) * 100)).padStart(3, "0")
                    onPicked: v => Audio.setVolume(col.modelData[3], v * cap)
                }
                Flow {
                    x: 16
                    width: col.width - 32
                    spacing: 8

                    Btn {
                        text: (col.out ? Audio.muted : Audio.sourceMuted) ? "UNMUTE" : "MUTE"
                        icon: col.out ? "volume_off" : "mic_off"
                        picked: col.out ? Audio.muted : Audio.sourceMuted
                        onClicked: Audio.toggleMute(col.modelData[3])
                    }
                    Btn {
                        visible: col.out
                        text: Config.audio.volumeOverdrive ? "OVERDRIVE 150%" : "OVERDRIVE OFF"
                        icon: "volume_up"
                        picked: Config.audio.volumeOverdrive
                        onClicked: Config.setValue("audio", "volumeOverdrive", !Config.audio.volumeOverdrive)
                    }
                    Btn {
                        visible: col.out
                        text: Config.sounds.volumeFeedback ? "SOUND FEEDBACK ON" : "SOUND FEEDBACK OFF"
                        icon: Config.sounds.volumeFeedback ? "music_note" : "music_off"
                        picked: Config.sounds.volumeFeedback
                        onClicked: Config.setValue("sounds", "volumeFeedback", !Config.sounds.volumeFeedback)
                    }
                    Btn {
                        visible: !col.out
                        text: Config.sounds.actions ? "ACTION SOUNDS ON" : "ACTION SOUNDS OFF"
                        icon: Config.sounds.actions ? "graphic_eq" : "volume_off"
                        picked: Config.sounds.actions
                        onClicked: Config.setValue("sounds", "actions", !Config.sounds.actions)
                    }
                    Btn {
                        visible: !col.out
                        text: Config.sounds.muteInDnd ? "DND MUTES SOUNDS" : "SOUNDS IN DND"
                        icon: Config.sounds.muteInDnd ? "notifications_off" : "notifications_active"
                        picked: Config.sounds.muteInDnd
                        onClicked: Config.setValue("sounds", "muteInDnd", !Config.sounds.muteInDnd)
                    }
                }
                Level {
                    visible: col.out
                    width: col.width - 32
                    x: 16
                    title: "VOLUME STEP"
                    zh: "音量步進"
                    readout: `${Config.audio.step}%`
                    segments: 14
                    value: Math.max(0, Math.min(1, (Config.audio.step - 1) / 14))
                    defaultValue: (5 - 1) / 14
                    onPicked: v => Config.setValue("audio", "step", Math.round(1 + v * 14))
                }
            }
        }
    }

    // ── the desk ──
    Item {
        id: desk

        y: top.height + 40
        width: parent.width
        height: Math.max(360, parent.height - y)

        Sub {
            width: parent.width
            en: "MIXER"
            zh: "混音台"
            extra: `${Audio.streams.length} STREAMS · PIPEWIRE`
        }
        Lbl {
            visible: Audio.streams.length === 0
            y: 70
            text: Tokens.bi("NO APPLICATION IS PLAYING", "目前沒有應用程式在出聲")
        }
        Flickable {
            y: 60
            width: parent.width
            height: desk.height - 70
            contentWidth: mixerRow.implicitWidth
            contentHeight: height
            clip: true
            flickableDirection: Flickable.HorizontalFlick

            Row {
                id: mixerRow

                spacing: 14

                Repeater {
                    model: Audio.streams

                    Item {
                        id: strip

                        required property PwNode modelData
                        required property int index
                        readonly property real v: modelData.audio?.volume ?? 0
                        readonly property bool mute: modelData.audio?.muted ?? false
                        readonly property int n: 30

                        width: 132
                        height: desk.height - 70

                        Rectangle {
                            anchors.fill: parent
                            color: "transparent"
                            border.width: 1
                            border.color: Tokens.line2
                        }
                        Lbl {
                            x: 12
                            y: 12
                            text: `CH ${String(strip.index + 1).padStart(2, "0")}`
                        }
                        Txt {
                            x: 12
                            y: 30
                            width: parent.width - 24
                            text: strip.modelData.properties["application.name"] ?? strip.modelData.description ?? strip.modelData.name
                            font.family: Tokens.display
                            font.weight: Tokens.bold
                            font.pixelSize: 13
                        }
                        Lbl {
                            x: 12
                            y: 50
                            width: parent.width - 24
                            elide: Text.ElideRight
                            text: strip.modelData.properties["media.name"] ?? ""
                            size: 9
                        }
                        Column {
                            id: fader

                            x: 36
                            y: 82
                            spacing: 3

                            Repeater {
                                model: strip.n

                                Rectangle {
                                    required property int index
                                    readonly property int lit: Math.round(Math.min(1, strip.v / Audio.maxVolume) * strip.n)
                                    readonly property bool on: strip.n - 1 - index < lit

                                    width: 60
                                    height: (strip.height - 82 - 120 - (strip.n - 1) * 3) / strip.n
                                    color: on ? (strip.mute ? Tokens.line3 : strip.n - 1 - index === lit - 1 ? Tokens.accent : Tokens.fg) : Tokens.line2
                                }
                            }
                        }
                        MouseArea {
                            anchors.fill: fader
                            anchors.margins: -6
                            onPressed: m => set(m)
                            onPositionChanged: m => set(m)
                            onWheel: w => {
                                const step = (w.angleDelta.y > 0 ? 1 : -1) * 0.05;
                                Audio.setVolume(strip.modelData, Math.max(0, Math.min(Audio.maxVolume, strip.v + step)));
                            }

                            function set(m): void {
                                Audio.setVolume(strip.modelData, Math.max(0, Math.min(1, 1 - (m.y - 6) / fader.height)) * Audio.maxVolume);
                            }
                        }
                        Roll {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: strip.height - 104
                            value: strip.mute ? "MUTE" : String(Math.round(strip.v * 100)).padStart(3, "0")
                            family: Tokens.display
                            weight: Tokens.heavy
                            pixelSize: 24
                            color: strip.mute ? Tokens.mute : Tokens.fg
                        }
                        Btn {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 14
                            width: parent.width - 24
                            text: strip.mute ? "MUTED" : "MUTE"
                            picked: strip.mute
                            onClicked: Audio.toggleMute(strip.modelData)
                        }
                    }
                }
            }
        }
    }
}
