import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import "../../config"
import "../../services"
import "../../ui"

// the east region: toggles that act at once, levels, and the look
Item {
    id: root

    required property string screenName

    readonly property list<var> tiles: [
        { icon: "wifi", en: "WI-FI", zh: "無線", on: Networking.wifiEnabled, state: Net.activeWifi?.name ?? (Networking.wifiEnabled ? "ON" : "OFF"), act: () => Networking.wifiEnabled = !Networking.wifiEnabled },
        { icon: "bluetooth", en: "BLUETOOTH", zh: "藍牙", on: Bluetooth.defaultAdapter?.enabled ?? false, state: (Bluetooth.defaultAdapter?.enabled ?? false) ? `${Bluetooth.devices.values.filter(d => d.connected).length} CONNECTED` : "OFF", act: () => {
                if (Bluetooth.defaultAdapter)
                    Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled;
            } },
        { icon: "do_not_disturb_on", en: "DO NOT DISTURB", zh: "勿擾", on: ShellState.dnd, state: ShellState.dnd ? "ON" : "OFF", act: () => ShellState.toggle("dnd") },
        { icon: "coffee", en: "KEEP AWAKE", zh: "保持喚醒", on: ShellState.keepAwake, state: ShellState.keepAwake ? "INHIBITED" : "IDLE", act: () => Idle.toggle() },
        { icon: "hdr_on", en: "HDR", zh: "高動態", on: Hdr.active?.on ?? false, state: Hdr.active ? (Hdr.active.on ? "HDR" : "SDR") : "N/A", act: () => {
                if (Hdr.active)
                    Hdr.toggle(Hdr.activeName);
            } },
        { icon: "sports_esports", en: "GAME MODE", zh: "遊戲模式", on: GameMode.enabled, state: GameMode.enabled ? "ANIM OFF" : "OFF", act: () => GameMode.toggle() },
        {
            icon: "cell_tower",
            en: Config.transfer.provider === "localsend" ? "LOCALSEND" : "AIRDROP",
            zh: "隔空投送",
            on: Config.transfer.provider === "localsend" ? LocalSend.serving : AirDrop.enabled,
            state: Config.transfer.provider === "localsend" ? (LocalSend.serving ? `${LocalSend.peers.length} PEERS` : "OFF") : (!AirDrop.available ? "N/A" : AirDrop.enabled ? "VISIBLE" : "OFF"),
            act: () => Config.transfer.provider === "localsend" ? LocalSend.toggle(root.screenName) : AirDrop.setEnabled(!AirDrop.enabled)
        },
        { icon: "schedule", en: "DESK CLOCK", zh: "桌面時鐘", on: ShellState.desktopClock, state: ShellState.desktopClock ? "SHOWN" : "HIDDEN", act: () => ShellState.toggle("desktopClock") }
    ]

    Column {
        width: parent.width
        spacing: 0

        Grid {
            x: 16
            topPadding: 16
            columns: 2
            spacing: 8

            Repeater {
                model: root.tiles

                Rectangle {
                    required property var modelData

                    width: (root.width - 40) / 2
                    height: 104
                    color: modelData.on ? Tokens.inv : "transparent"
                    border.width: modelData.on ? 0 : 1
                    border.color: tileHov.hovered ? Tokens.fg : Tokens.line2

                    Icon {
                        x: 12
                        y: 12
                        text: parent.modelData.icon
                        color: parent.modelData.on ? Tokens.invFg : Tokens.fg
                        font.pixelSize: 22
                    }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        y: 14
                        width: 6
                        height: 6
                        color: parent.modelData.on ? Tokens.accent : "transparent"
                        border.width: parent.modelData.on ? 0 : 1
                        border.color: Tokens.fg
                    }
                    Row {
                        x: 12
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 30
                        spacing: 8

                        Txt {
                            text: parent.parent.modelData.en
                            color: parent.parent.modelData.on ? Tokens.invFg : Tokens.fg
                            font.family: Tokens.display
                            font.weight: Tokens.bold
                            font.pixelSize: 14
                            font.letterSpacing: 0.8
                        }
                        Txt {
                            visible: Tokens.zh
                            y: 2
                            text: parent.parent.modelData.zh
                            color: parent.parent.modelData.on ? Tokens.invMute : Tokens.mute
                            font.family: Tokens.cjk
                            font.pixelSize: 10
                        }
                    }
                    Lbl {
                        x: 12
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 12
                        width: parent.width - 24
                        elide: Text.ElideRight
                        text: parent.modelData.state
                        color: parent.modelData.on ? Tokens.invMute : Tokens.mute
                    }
                    Flash {
                        id: tileFlash
                    }
                    HoverHandler {
                        id: tileHov
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            tileFlash.cut(2);
                            parent.modelData.act();
                        }
                    }
                }
            }
        }

        Level {
            width: root.width
            title: "VOLUME"
            zh: "音量"
            value: Audio.muted ? 0 : Audio.volume
            onPicked: v => Audio.setVolume(Audio.sink, v)
        }

        Repeater {
            model: Brightness.monitors

            Level {
                required property var modelData

                width: root.width
                title: `BRIGHTNESS · ${modelData.name}`
                zh: "亮度"
                value: modelData.value
                onPicked: v => Brightness.set(modelData.name, v)
            }
        }

        Item {
            width: root.width
            height: appFlow.y + appFlow.implicitHeight + 12

            Row {
                x: 16
                y: 14
                spacing: 10

                Lbl {
                    strong: true
                    text: "APPEARANCE"
                }
                Txt {
                    visible: Tokens.zh
                    y: -1
                    text: "外觀"
                    color: Tokens.mute
                    font.family: Tokens.cjk
                    font.pixelSize: 11
                }
            }
            Flow {
                id: appFlow

                x: 16
                y: 42
                width: parent.width - 32
                spacing: 8

                Row {
                    Repeater {
                        model: ["paper", "ink"]

                        Rectangle {
                            required property string modelData
                            readonly property bool cur: Config.appearance.mode === modelData

                            width: 72
                            height: 28
                            color: cur ? Tokens.inv : "transparent"
                            border.width: 1
                            border.color: Tokens.line2

                            Lbl {
                                anchors.centerIn: parent
                                text: parent.modelData
                                color: parent.cur ? Tokens.invFg : Tokens.fg
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: Config.setAppearance("mode", parent.modelData, ["paper", "ink"])
                            }
                        }
                    }
                }
                Repeater {
                    model: Object.keys(Tokens.accents)

                    Rectangle {
                        required property string modelData
                        readonly property bool cur: Config.appearance.accent === modelData

                        width: 30
                        height: 28
                        color: "transparent"
                        border.width: cur ? 2 : 1
                        border.color: cur ? Tokens.fg : Tokens.line2

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 5
                            color: Tokens.accents[parent.modelData]
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: Config.setAppearance("accent", parent.modelData, Object.keys(Tokens.accents))
                        }
                    }
                }
            }
        }
    }

    // a segmented level the pointer sets directly
}
