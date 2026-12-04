import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "../../../config"
import "../../../services"
import "../../../ui"

// Bluetooth as a radar: connected devices on the inner ring, paired ones on
// the middle, discovered ones outside; the bearing comes from the address.
// Discovery runs only while SCAN is on and stops with the page.
Item {
    id: root

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property list<var> devs: Bluetooth.devices.values.filter(d => d.paired || d.bonded || d.connected || adapter?.discovering).sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
    property string pick: ""
    readonly property var cur: devs.find(d => d.address === pick) ?? devs[0] ?? null

    function bearing(addr: string): real {
        let h = 2166136261;
        for (let i = 0; i < addr.length; i++)
            h = Math.imul(h ^ addr.charCodeAt(i), 16777619) >>> 0;
        return (h % 3600) / 10;
    }

    function iconFor(d): string {
        const c = d?.icon ?? "";
        return c.includes("gaming") ? "sports_esports" : c.includes("keyboard") ? "keyboard" : c.includes("mouse") ? "mouse" : c.includes("audio") || c.includes("headset") ? "headphones" : c.includes("phone") ? "smartphone" : c.includes("computer") ? "computer" : "bluetooth";
    }

    function ring(d): int {
        return d.connected ? 0 : d.paired ? 1 : 2;
    }

    function stateName(d): string {
        if (!d)
            return "";
        if (d.pairing)
            return "PAIRING";
        return ({ [BluetoothDeviceState.Connected]: "CONNECTED", [BluetoothDeviceState.Connecting]: "CONNECTING", [BluetoothDeviceState.Disconnecting]: "DISCONNECTING" })[d.state] ?? (d.paired ? "PAIRED" : "DISCOVERED");
    }

    Component.onDestruction: {
        if (adapter?.discovering)
            adapter.discovering = false;
    }

    Item {
        id: radar

        readonly property real cx: width / 2
        readonly property real cy: height / 2
        readonly property real rMax: Math.min(width, height) / 2 - 60
        readonly property list<real> rings: [rMax * 0.34, rMax * 0.66, rMax]

        width: Math.min(parent.width * 0.58, parent.height)
        height: parent.height

        Repeater {
            model: 3

            Rectangle {
                required property int index
                readonly property real r: radar.rings[index]

                x: radar.cx - r
                y: radar.cy - r
                width: r * 2
                height: r * 2
                radius: r
                color: "transparent"
                border.width: 1
                border.color: index === 0 ? Tokens.line3 : Tokens.line2

                Lbl {
                    x: parent.width / 2 + 8
                    y: -14
                    text: ["CONNECTED", "PAIRED", "IN RANGE"][parent.index]
                    size: 9
                }
            }
        }
        Rectangle {
            x: radar.cx - radar.rMax
            y: radar.cy
            width: radar.rMax * 2
            height: 1
            color: Tokens.line
        }
        Rectangle {
            x: radar.cx
            y: radar.cy - radar.rMax
            width: 1
            height: radar.rMax * 2
            color: Tokens.line
        }

        // the sweep, only while discovering
        Item {
            visible: root.adapter?.discovering ?? false
            x: radar.cx
            y: radar.cy

            Rectangle {
                y: -radar.rMax
                width: 2
                height: radar.rMax
                color: Tokens.fg
                antialiasing: true
            }
            RotationAnimation on rotation {
                running: root.adapter?.discovering ?? false
                from: 0
                to: 360
                duration: 2400
                loops: Animation.Infinite
            }
        }

        Rectangle {
            x: radar.cx - width / 2
            y: radar.cy - height / 2
            width: 150
            height: 56
            color: Tokens.inv

            Column {
                anchors.centerIn: parent
                spacing: 3

                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: (root.adapter?.name ?? "NO ADAPTER").toUpperCase()
                    color: Tokens.invFg
                    font.family: Tokens.display
                    font.weight: Tokens.heavy
                    font.pixelSize: 16
                }
                Lbl {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.adapter ? (root.adapter.enabled ? root.adapter.adapterId : "POWERED OFF") : "—"
                    color: Tokens.invMute
                    size: 9
                }
            }
        }

        Repeater {
            model: root.devs

            Item {
                id: blip

                required property var modelData
                readonly property real a: root.bearing(modelData.address) * Math.PI / 180
                readonly property real r: radar.rings[root.ring(modelData)]
                readonly property bool sel: modelData === root.cur

                x: radar.cx + r * Math.sin(a)
                y: radar.cy - r * Math.cos(a)

                Behavior on x {
                    NumberAnimation {
                        duration: Tokens.ms(420)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.ease
                    }
                }
                Behavior on y {
                    NumberAnimation {
                        duration: Tokens.ms(420)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.ease
                    }
                }

                Rectangle {
                    x: -width / 2
                    y: -height / 2
                    width: 40
                    height: 40
                    color: blip.modelData.connected ? Tokens.inv : Tokens.surface
                    border.width: 1
                    border.color: blip.sel ? Tokens.fg : Tokens.line3

                    Icon {
                        anchors.centerIn: parent
                        text: root.iconFor(blip.modelData)
                        color: blip.modelData.connected ? Tokens.invFg : Tokens.fg
                        font.pixelSize: 20
                    }
                    Rectangle {
                        visible: blip.modelData.connected
                        anchors.right: parent.right
                        width: 8
                        height: 8
                        color: Tokens.accent
                    }
                }
                Corners {
                    visible: blip.sel
                    x: -28
                    y: -28
                    width: 56
                    height: 56
                    len: 8
                }
                Column {
                    x: blip.x > radar.cx ? 30 : -30 - width
                    y: -16
                    width: 220

                    Txt {
                        width: parent.width
                        horizontalAlignment: blip.x > radar.cx ? Text.AlignLeft : Text.AlignRight
                        text: blip.modelData.name || blip.modelData.address
                        font.family: Tokens.display
                        font.weight: Tokens.bold
                        font.pixelSize: 13
                    }
                    Lbl {
                        width: parent.width
                        horizontalAlignment: blip.x > radar.cx ? Text.AlignLeft : Text.AlignRight
                        text: root.stateName(blip.modelData) + (blip.modelData.batteryAvailable ? ` · ${Math.round(blip.modelData.battery * 100)}%` : "")
                        size: 9
                    }
                }
                MouseArea {
                    x: -22
                    y: -22
                    width: 44
                    height: 44
                    onClicked: root.pick = blip.modelData.address
                }
            }
        }

        Lbl {
            text: `${root.devs.length} DEVICES · ${root.adapter?.discovering ? "DISCOVERING" : "IDLE"}`
        }
        Btn {
            anchors.right: parent.right
            enabled: root.adapter?.enabled ?? false
            text: root.adapter?.discovering ? "STOP" : "SCAN"
            icon: "radar"
            picked: root.adapter?.discovering ?? false
            onClicked: root.adapter.discovering = !root.adapter.discovering
        }
    }

    Column {
        x: radar.width + 48
        width: parent.width - x

        Check {
            width: parent.width
            title: "BLUETOOTH"
            zh: "藍牙"
            note: root.adapter ? root.adapter.adapterId : "NO ADAPTER"
            on: root.adapter?.enabled ?? false
            onToggled: if (root.adapter) root.adapter.enabled = !root.adapter.enabled
        }
        Check {
            width: parent.width
            enabled: root.adapter?.enabled ?? false
            title: "DISCOVERABLE"
            zh: "可被偵測"
            note: "OTHER DEVICES SEE THIS MACHINE"
            on: root.adapter?.discoverable ?? false
            onToggled: root.adapter.discoverable = !root.adapter.discoverable
        }

        Item {
            width: 1
            height: 18
        }
        Sub {
            width: parent.width
            en: "DEVICES"
            zh: "裝置"
            extra: `${root.devs.filter(d => d.connected).length} CONNECTED · ${root.devs.filter(d => d.paired).length} PAIRED`
        }
        Repeater {
            model: root.devs.slice(0, 8)

            Rectangle {
                id: row

                required property var modelData
                readonly property bool sel: modelData === root.cur

                width: root.width - radar.width - 48
                height: 44
                color: sel ? Tokens.inv : rowHov.hovered ? Tokens.surface2 : "transparent"

                Rectangle {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    color: row.modelData.connected ? Tokens.accent : row.modelData.paired ? (row.sel ? Tokens.invFg : Tokens.fg) : "transparent"
                    border.width: 1
                    border.color: row.sel ? Tokens.invFg : Tokens.fg
                }
                Txt {
                    x: 36
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 220
                    text: row.modelData.name || row.modelData.address
                    color: row.sel ? Tokens.invFg : Tokens.fg
                    font.family: Tokens.display
                    font.weight: Tokens.bold
                }
                Lbl {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.stateName(row.modelData)
                    color: row.sel ? Tokens.invMute : Tokens.mute
                }
                HoverHandler {
                    id: rowHov
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.pick = row.modelData.address
                }
            }
        }

        Item {
            width: 1
            height: 18
        }
        Rectangle {
            visible: root.cur !== null
            width: parent.width
            height: 300
            color: Tokens.surface
            border.width: 1
            border.color: Tokens.line2

            Tag {
                x: 18
                y: 16
                text: root.stateName(root.cur)
                accent: root.cur?.connected ?? false
            }
            Txt {
                x: 18
                y: 46
                width: parent.width - 36
                text: root.cur?.name ?? ""
                font.family: Tokens.display
                font.weight: Tokens.heavy
                font.pixelSize: 34
            }
            Column {
                x: 18
                y: 98
                width: parent.width - 36

                KV {
                    width: parent.width
                    k: "ADDRESS"
                    v: root.cur?.address ?? ""
                }
                KV {
                    width: parent.width
                    k: "CLASS"
                    v: (root.cur?.icon ?? "").toUpperCase() || "—"
                }
                KV {
                    width: parent.width
                    k: "TRUST · BOND"
                    v: `${root.cur?.trusted ? "TRUSTED" : "UNTRUSTED"} · ${root.cur?.bonded ? "BONDED" : "—"}`
                }
                KV {
                    width: parent.width
                    k: "BATTERY"
                    v: root.cur?.batteryAvailable ? `${Math.round(root.cur.battery * 100)} %` : "—"
                }
            }
            Row {
                x: 18
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 16
                spacing: 8

                Btn {
                    visible: root.cur?.paired ?? false
                    text: root.cur?.connected ? "DISCONNECT" : "CONNECT"
                    primary: !(root.cur?.connected ?? false)
                    onClicked: root.cur.connected ? root.cur.disconnect() : root.cur.connect()
                }
                Btn {
                    visible: !(root.cur?.paired ?? true)
                    text: root.cur?.pairing ? "CANCEL" : "PAIR"
                    primary: true
                    onClicked: root.cur.pairing ? root.cur.cancelPair() : root.cur.pair()
                }
                Btn {
                    visible: root.cur?.paired ?? false
                    text: "FORGET"
                    onClicked: root.cur.forget()
                }
                Btn {
                    visible: root.cur?.paired ?? false
                    text: root.cur?.trusted ? "UNTRUST" : "TRUST"
                    onClicked: root.cur.trusted = !root.cur.trusted
                }
            }
        }
    }
}
