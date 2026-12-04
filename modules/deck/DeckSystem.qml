import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "../../config"
import "../../services"
import "../../ui"

// the west region: the time, live status, telemetry and what comes next
Item {
    id: root

    readonly property list<var> next: Calendar.upcoming(2).slice(0, 3)
    readonly property int btOn: Bluetooth.devices.values.filter(d => d.connected).length

    function p2(n: int): string {
        return String(n).padStart(2, "0");
    }

    Component.onCompleted: Resources.watchers++
    Component.onDestruction: Resources.watchers--

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Column {
        width: parent.width
        spacing: 0

        Item {
            readonly property int clockPx: Math.min(114, Math.max(64, Math.floor((root.width - 48) / 3.3)))

            width: parent.width
            height: clockPx + 44

            Row {
                x: 14
                y: 4

                Roll {
                    value: root.p2(Config.formatHour(clock.hours))
                    family: Tokens.display
                    weight: Tokens.thin
                    pixelSize: parent.parent.clockPx
                }
                Txt {
                    text: ":"
                    color: Tokens.mute
                    font.family: Tokens.display
                    font.weight: Tokens.thin
                    font.pixelSize: parent.parent.clockPx
                }
                Roll {
                    value: root.p2(clock.minutes)
                    family: Tokens.display
                    weight: Tokens.thin
                    pixelSize: parent.parent.clockPx
                }
            }
            Lbl {
                x: 14
                y: parent.clockPx + 14
                strong: true
                text: {
                    const d = clock.date;
                    return `${["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"][d.getDay()]} · ${d.getFullYear()}.${root.p2(d.getMonth() + 1)}.${root.p2(d.getDate())} · UP ${Sys.uptime}`;
                }
            }
        }

        Repeater {
            model: [
                ["NETWORK", "網路", Net.wiredConnected ? "WIRED · ONLINE" : Net.activeWifi ? `${Net.activeWifi.name}` : "OFFLINE"],
                ["BLUETOOTH", "藍牙", !(Bluetooth.defaultAdapter?.enabled ?? false) ? "OFF" : root.btOn ? `${root.p2(root.btOn)} CONNECTED` : "ON"],
                ["AUDIO", "音訊", Audio.muted ? "MUTED" : String(Math.round(Audio.volume * 100)).padStart(3, "0")],
                [
                    Config.transfer.provider === "localsend" ? "LOCALSEND" : "AIRDROP",
                    "投送",
                    Config.transfer.provider === "localsend"
                        ? (LocalSend.serving ? (LocalSend.peers.length > 0 ? `${LocalSend.peers.length} PEERS` : "READY") : "OFF")
                        : (!AirDrop.available ? "UNAVAILABLE" : AirDrop.enabled ? (AirDrop.receiving ? "VISIBLE" : "HIDDEN") : "OFF")
                ],
                ["NOTIFY", "通知", Notifs.dnd ? "DND" : Notifs.unread ? `${root.p2(Notifs.unread)} NEW` : "CLEAR"],
                ["VPN", "通道", Vpn.active.length ? Vpn.active.map(c => c.name).join(" · ") : "NONE"]
            ]

            Item {
                required property var modelData
                required property int index

                width: root.width
                height: 44

                Lbl {
                    x: 20
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.p2(parent.index + 1)
                }
                Txt {
                    x: 54
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[0]
                    font.family: Tokens.display
                    font.weight: Tokens.bold
                    font.pixelSize: 14
                    font.letterSpacing: 1.1
                }
                Txt {
                    visible: Tokens.zh
                    x: 172
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[1]
                    color: Tokens.mute
                    font.family: Tokens.cjk
                    font.pixelSize: 11
                }
                Lbl {
                    anchors.right: parent.right
                    anchors.rightMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width - 240)
                    elide: Text.ElideRight
                    strong: true
                    text: parent.modelData[2]
                    size: 12
                }
            }
        }

        Section {
            en: "TELEMETRY"
            zh: "遙測"
        }

        Repeater {
            model: [
                ["CPU", Resources.cpu, `${Math.round(Resources.cpuTemp)}°C`],
                ["GPU", Resources.gpu?.util ?? 0, Resources.gpu ? `${Resources.gpu.temp}°C` : ""],
                ["MEM", Resources.memRatio, `${(Resources.memUsed / 1073741824).toFixed(1)}G`],
                ["VRAM", Resources.gpu ? Resources.gpu.memUsed / Resources.gpu.memTotal : 0, Resources.gpu ? `${(Resources.gpu.memUsed / 1073741824).toFixed(1)}G` : ""]
            ]

            Item {
                required property var modelData

                width: root.width
                height: 30

                Lbl {
                    x: 20
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[0]
                }
                Row {
                    x: 74
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Repeater {
                        model: 24

                        Rectangle {
                            required property int index
                            readonly property int k: Math.round(parent.parent.modelData[1] * 24)

                            width: Math.max(3, Math.floor((root.width - 74 - 136 - 23 * 2) / 24))
                            height: 10
                            color: index < k ? (index === k - 1 ? Tokens.accent : Tokens.fg) : Tokens.line2
                        }
                    }
                }
                Lbl {
                    anchors.right: parent.right
                    anchors.rightMargin: 84
                    anchors.verticalCenter: parent.verticalCenter
                    strong: true
                    text: `${Math.round(parent.modelData[1] * 100)}%`
                }
                Lbl {
                    anchors.right: parent.right
                    anchors.rightMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[2]
                }
            }
        }

        Section {
            en: "NEXT"
            zh: "行程"
        }

        Repeater {
            model: root.next

            Item {
                required property var modelData

                width: root.width
                height: 40

                Lbl {
                    x: 20
                    anchors.verticalCenter: parent.verticalCenter
                    text: Config.formatTime(parent.modelData.s)
                }
                Txt {
                    x: 80
                    width: parent.width - 100
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData.title
                }
            }
        }
        Lbl {
            visible: root.next.length === 0
            x: 20
            topPadding: 12
            text: "NOTHING SCHEDULED"
        }
    }

    component Section: Item {
        property string en
        property string zh

        width: parent ? parent.width : 0
        height: 40

        Row {
            x: 20
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            Lbl {
                strong: true
                text: parent.parent.en
            }
            Txt {
                visible: Tokens.zh
                y: -1
                text: parent.parent.zh
                color: Tokens.mute
                font.family: Tokens.cjk
                font.pixelSize: 11
            }
        }
        Rectangle {
            x: 140
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 160
            height: 1
            color: Tokens.line2
        }
    }
}
