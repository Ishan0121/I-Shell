import QtQuick
import Quickshell
import Quickshell.Networking
import "../../../config"
import "../../../services"
import "../../../ui"

// Wi-Fi as a web: this machine in the middle, every network a node, nearer
// the stronger it is, its bearing fixed by its name. A radar pass reveals the
// nodes and draws the threads. The scanner runs only while the page exists.
Item {
    id: root

    readonly property list<var> nets: Net.wifiNetworks
    property string pick: ""
    readonly property var cur: nets.find(n => n.name === pick) ?? Net.activeWifi ?? nets[0] ?? null
    property real sweep: 1   // 0..1 of the radar pass
    property string hot: ""

    function bearing(name: string): real {
        let h = 2166136261;
        for (let i = 0; i < name.length; i++)
            h = Math.imul(h ^ name.charCodeAt(i), 16777619) >>> 0;
        return (h % 3600) / 10;
    }

    function secName(s): string {
        return ({ [WifiSecurityType.Open]: "OPEN", [WifiSecurityType.Owe]: "OWE", [WifiSecurityType.Sae]: "WPA3 · SAE", [WifiSecurityType.Wpa3SuiteB192]: "WPA3 · 192", [WifiSecurityType.Wpa2Psk]: "WPA2 · PSK", [WifiSecurityType.Wpa2Eap]: "WPA2 · EAP", [WifiSecurityType.WpaPsk]: "WPA · PSK", [WifiSecurityType.WpaEap]: "WPA · EAP", [WifiSecurityType.StaticWep]: "WEP", [WifiSecurityType.DynamicWep]: "WEP" })[s] ?? "UNKNOWN";
    }

    function scan(): void {
        sweepAnim.restart();
    }

    Component.onCompleted: {
        Net.setScanning(true);
        Net.refreshAddresses();
        Vpn.refresh();
        scan();
    }
    Component.onDestruction: Net.setScanning(false)

    NumberAnimation {
        id: sweepAnim

        target: root
        property: "sweep"
        from: 0
        to: 1
        duration: Tokens.ms(1700)
    }

    // ── the web ──
    Item {
        id: web

        readonly property real cx: width / 2
        readonly property real cy: height / 2
        readonly property real rMax: Math.min(width, height) / 2 - 50

        function place(n): var {
            const th = root.bearing(n.name);
            const r = 90 + (1 - n.signalStrength) * (rMax - 90);
            const a = th * Math.PI / 180;
            return { x: cx + r * Math.sin(a), y: cy - r * Math.cos(a), th };
        }

        readonly property list<var> pts: root.nets.map(n => Object.assign({ n }, place(n)))
        // threads: each node to its two nearest, saved and connected ones to the centre
        readonly property list<var> edges: {
            const out = [];
            const seen = {};
            pts.forEach((p, i) => {
                pts.map((q, j) => ({ j, d: Math.hypot(p.x - q.x, p.y - q.y) })).filter(o => o.j !== i).sort((a, b) => a.d - b.d).slice(0, 2).forEach(({ j }) => {
                    const key = Math.min(i, j) + "-" + Math.max(i, j);
                    if (!seen[key]) {
                        seen[key] = true;
                        out.push({ i, j, kind: "mesh" });
                    }
                });
                if (p.n.connected || p.n.known)
                    out.push({ i, j: -1, kind: p.n.connected ? "link" : "saved" });
            });
            return out;
        }

        width: Math.min(parent.width * 0.58, parent.height)
        height: parent.height

        Canvas {
            id: canvas

            anchors.fill: parent
            renderStrategy: Canvas.Cooperative

            Connections {
                target: root

                function onSweepChanged(): void {
                    canvas.requestPaint();
                }

                function onHotChanged(): void {
                    canvas.requestPaint();
                }
            }
            Connections {
                target: web

                function onEdgesChanged(): void {
                    canvas.requestPaint();
                }
            }
            Connections {
                target: Tokens

                function onFgChanged(): void {
                    canvas.requestPaint();
                }

                function onAccentChanged(): void {
                    canvas.requestPaint();
                }
            }

            onPaint: {
                const c = getContext("2d");
                const cx = web.cx, cy = web.cy, R = web.rMax;
                c.reset();
                c.lineWidth = 1;
                // range rings and their labels
                c.font = `10px "${Tokens.mono}"`;
                [1, 0.75, 0.5, 0.25].forEach(s => {
                    const r = 90 + (1 - s) * (R - 90);
                    c.strokeStyle = Tokens.line2;
                    c.beginPath();
                    c.arc(cx, cy, r, 0, Math.PI * 2);
                    c.stroke();
                    c.fillStyle = Tokens.mute;
                    c.fillText(`${Math.round(s * 100)}%`, cx + 6, cy - r - 6);
                });
                // bearing ticks
                c.strokeStyle = Tokens.line3;
                for (let d = 0; d < 360; d += 5) {
                    const a = d * Math.PI / 180, r1 = R + 12, r2 = d % 30 === 0 ? R + 28 : R + 20;
                    c.beginPath();
                    c.moveTo(cx + r1 * Math.sin(a), cy - r1 * Math.cos(a));
                    c.lineTo(cx + r2 * Math.sin(a), cy - r2 * Math.cos(a));
                    c.stroke();
                }
                c.strokeStyle = Tokens.line;
                c.beginPath();
                c.moveTo(cx - R, cy);
                c.lineTo(cx + R, cy);
                c.moveTo(cx, cy - R);
                c.lineTo(cx, cy + R);
                c.stroke();
                // threads, drawn out as the sweep passes both ends
                const at = root.sweep * 360 / 0.92;
                for (const e of web.edges) {
                    const a = web.pts[e.i], b = e.j < 0 ? { x: cx, y: cy, th: 0 } : web.pts[e.j];
                    if (!a || !b)
                        continue;
                    const t = Math.max(a.th, b.th);
                    const k = Math.max(0, Math.min(1, (at - t) / 40));
                    if (k <= 0)
                        continue;
                    const hot = root.hot !== "" && (a.n.name === root.hot || (b.n && b.n.name === root.hot));
                    c.strokeStyle = e.kind === "link" ? Tokens.accent : hot ? Tokens.fg : e.kind === "saved" ? Tokens.line3 : Tokens.line2;
                    c.lineWidth = e.kind === "link" ? 3 : hot ? 2 : 1;
                    c.setLineDash(e.kind === "saved" ? [6, 5] : []);
                    c.beginPath();
                    c.moveTo(a.x, a.y);
                    c.lineTo(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k);
                    c.stroke();
                }
                c.setLineDash([]);
                // the sweep arm and its wedge
                if (root.sweep < 1) {
                    const a = Math.min(360, at) * Math.PI / 180;
                    c.fillStyle = Tokens.alpha(Tokens.fg, 0.06);
                    c.beginPath();
                    c.moveTo(cx, cy);
                    c.arc(cx, cy, R, a - Math.PI / 2 - 0.7, a - Math.PI / 2);
                    c.closePath();
                    c.fill();
                    c.strokeStyle = Tokens.fg;
                    c.lineWidth = 2;
                    c.beginPath();
                    c.moveTo(cx, cy);
                    c.lineTo(cx + R * Math.sin(a), cy - R * Math.cos(a));
                    c.stroke();
                }
            }
        }

        // this machine
        Rectangle {
            x: web.cx - width / 2
            y: web.cy - height / 2
            width: Math.max(150, hostSub.implicitWidth + 28)
            height: 56
            color: Tokens.inv

            Column {
                anchors.centerIn: parent
                spacing: 3

                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Sys.host.toUpperCase()
                    color: Tokens.invFg
                    font.family: Tokens.display
                    font.weight: Tokens.heavy
                    font.pixelSize: 16
                }
                Lbl {
                    id: hostSub

                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Net.wifi ? `${Net.wifi.name} · ${Net.addressOf(Net.wifi) || "NO ADDRESS"}` : "NO WI-FI RADIO"
                    color: Tokens.invMute
                    size: 9
                }
            }
        }

        // the networks
        Repeater {
            model: web.pts

            Item {
                id: node

                required property var modelData
                readonly property var n: modelData.n
                readonly property bool sel: n.name === root.cur?.name
                readonly property bool shown: root.sweep * 360 / 0.92 >= modelData.th

                x: modelData.x
                y: modelData.y
                opacity: shown ? 1 : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: Tokens.ms(160)
                    }
                }

                Rectangle {
                    x: -width / 2
                    y: -height / 2
                    width: node.n.connected ? 18 : 12
                    height: width
                    color: node.n.connected ? Tokens.accent : node.sel || root.hot === node.n.name ? Tokens.fg : Net.secured(node.n) ? Tokens.inv : Tokens.surface
                    border.width: 1
                    border.color: Tokens.fg
                    scale: node.shown ? 1 : 2.2

                    Behavior on scale {
                        NumberAnimation {
                            duration: Tokens.ms(360)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.ease
                        }
                    }
                }
                Corners {
                    visible: node.sel
                    x: -14
                    y: -14
                    width: 28
                    height: 28
                    len: 7
                }
                Column {
                    x: node.modelData.x > web.cx ? 16 : -16 - width
                    y: -14
                    width: 220

                    Txt {
                        width: parent.width
                        horizontalAlignment: node.modelData.x > web.cx ? Text.AlignLeft : Text.AlignRight
                        text: node.n.name
                        font.family: Tokens.display
                        font.weight: node.sel || node.n.connected ? Tokens.heavy : Tokens.bold
                        font.pixelSize: 13
                    }
                    Lbl {
                        width: parent.width
                        horizontalAlignment: node.modelData.x > web.cx ? Text.AlignLeft : Text.AlignRight
                        text: `${Math.round(node.n.signalStrength * 100)}% · ${node.n.connected ? "LINKED" : node.n.known ? "SAVED" : Net.secured(node.n) ? "SECURED" : "OPEN"}`
                        size: 9
                    }
                }
                HoverHandler {
                    margin: 14
                    onHoveredChanged: root.hot = hovered ? node.n.name : (root.hot === node.n.name ? "" : root.hot)
                }
                MouseArea {
                    x: -16
                    y: -16
                    width: 32
                    height: 32
                    onClicked: root.pick = node.n.name
                }
            }
        }

        Lbl {
            x: 0
            y: 0
            text: `${root.nets.length} NETWORKS · ${root.sweep < 1 ? "SCANNING" : "SWEEP COMPLETE"}`
        }
        Btn {
            anchors.right: parent.right
            text: "RESCAN"
            icon: "radar"
            onClicked: root.scan()
        }
    }

    // ── list, detail, wire ──
    Column {
        x: web.width + 48
        width: parent.width - x

        Check {
            width: parent.width
            title: "WI-FI"
            zh: "無線網路"
            note: Net.wifi ? Net.wifi.name : "NO RADIO"
            on: Networking.wifiEnabled
            onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
        }

        Item {
            width: parent.width
            height: 290
            clip: true

            Column {
                width: parent.width

                Repeater {
                    model: root.nets.slice(0, 7)

                    Rectangle {
                        id: row

                        required property var modelData
                        readonly property bool sel: modelData.name === root.cur?.name

                        width: root.width - (web.width + 48)
                        height: 40
                        color: sel ? Tokens.inv : root.hot === modelData.name ? Tokens.surface2 : "transparent"

                        Rectangle {
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: 8
                            height: 8
                            color: row.modelData.connected ? Tokens.accent : row.sel ? Tokens.invFg : Tokens.fg
                        }
                        Txt {
                            x: 36
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 280
                            text: row.modelData.name
                            color: row.sel ? Tokens.invFg : Tokens.fg
                            font.family: Tokens.display
                            font.weight: Tokens.bold
                        }
                        Lbl {
                            anchors.right: parent.right
                            anchors.rightMargin: 130
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.secName(row.modelData.security)
                            color: row.sel ? Tokens.invMute : Tokens.mute
                        }
                        Row {
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Repeater {
                                model: 10

                                Rectangle {
                                    required property int index

                                    anchors.bottom: parent.bottom
                                    width: 8
                                    height: 4 + index * 1.4
                                    color: index < Math.round(row.modelData.signalStrength * 10) ? (row.sel ? Tokens.invFg : Tokens.fg) : (row.sel ? Tokens.alpha(Tokens.invFg, 0.2) : Tokens.line2)
                                }
                            }
                        }
                        HoverHandler {
                            onHoveredChanged: root.hot = hovered ? row.modelData.name : (root.hot === row.modelData.name ? "" : root.hot)
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.pick = row.modelData.name
                        }
                    }
                }
            }
        }

        // the picked network
        Rectangle {
            width: parent.width
            height: 256
            color: Tokens.surface
            border.width: 1
            border.color: Tokens.line2
            visible: root.cur !== null

            Row {
                x: 18
                y: 16
                spacing: 10

                Tag {
                    text: root.cur?.connected ? "CONNECTED" : root.cur?.known ? "SAVED" : Net.secured(root.cur) ? "SECURED" : "OPEN"
                    accent: root.cur?.connected ?? false
                }
                Lbl {
                    y: 4
                    text: root.cur?.stateChanging ? "ASSOCIATING…" : ""
                }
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
                    k: "SIGNAL"
                    v: `${Math.round((root.cur?.signalStrength ?? 0) * 100)} %`
                }
                KV {
                    width: parent.width
                    k: "SECURITY"
                    v: root.secName(root.cur?.security)
                }
                KV {
                    width: parent.width
                    k: "BEARING"
                    v: root.cur ? `${root.bearing(root.cur.name).toFixed(1)}° · BY NAME` : ""
                }
            }
            Row {
                x: 18
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 16
                spacing: 8

                Btn {
                    text: root.cur?.connected ? "DISCONNECT" : "CONNECT"
                    primary: !(root.cur?.connected ?? false)
                    onClicked: {
                        const n = root.cur;
                        if (n.connected)
                            n.disconnect();
                        else if (n.known || !Net.secured(n))
                            n.connect();
                        else
                            Launcher.run(["nm-connection-editor"]);
                    }
                }
                Btn {
                    visible: root.cur?.known ?? false
                    text: "FORGET"
                    onClicked: root.cur.forget()
                }
                Lbl {
                    y: 10
                    visible: root.cur && !root.cur.known && Net.secured(root.cur)
                    text: "NEW SECURED NETWORKS OPEN NETWORKMANAGER"
                }
            }
        }

        Item {
            width: 1
            height: 24
        }
        Sub {
            width: parent.width
            en: "ETHERNET"
            zh: "有線"
            extra: Net.wired ? (Net.wired.connected ? "LINK UP" : "NO LINK") : "NO DEVICE"
        }
        // the wire, hop by hop
        Row {
            visible: Net.wired !== null
            topPadding: 18
            bottomPadding: 10
            spacing: 0

            Repeater {
                model: [["computer", Sys.host.toUpperCase(), Net.wired?.name ?? ""], ["settings_ethernet", Net.wired?.linkSpeed ? `${Net.wired.linkSpeed >= 1000 ? (Net.wired.linkSpeed / 1000) + " GBPS" : Net.wired.linkSpeed + " MBPS"}` : "LINK", Net.addressOf(Net.wired) || "—"], ["public", Net.connected ? "ONLINE" : "OFFLINE", Networking.connectivity === NetworkConnectivity.Full ? "CONNECTIVITY FULL" : "CHECK OFF"]]

                Row {
                    required property var modelData
                    required property int index

                    Column {
                        width: 150
                        spacing: 6

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 54
                            height: 54
                            color: parent.parent.index === 0 ? Tokens.inv : "transparent"
                            border.width: 1
                            border.color: Tokens.line3

                            Icon {
                                anchors.centerIn: parent
                                text: parent.parent.parent.modelData[0]
                                color: parent.parent.parent.index === 0 ? Tokens.invFg : Tokens.fg
                                font.pixelSize: 26
                            }
                        }
                        Txt {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: parent.parent.modelData[1]
                            font.family: Tokens.display
                            font.weight: Tokens.bold
                            font.pixelSize: 13
                        }
                        Lbl {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: parent.parent.modelData[2]
                            size: 9
                        }
                    }
                    Rectangle {
                        visible: parent.index < 2
                        y: 27
                        width: Math.max(20, (root.width - web.width - 48 - 450) / 2)
                        height: 2
                        color: Net.wiredConnected ? Tokens.fg : Tokens.line2

                        Rectangle {
                            anchors.centerIn: parent
                            width: 8
                            height: 8
                            color: Net.wiredConnected ? Tokens.accent : Tokens.line2
                        }
                    }
                }
            }
        }

        Sub {
            width: parent.width
            en: "VPN"
            zh: "虛擬私人網路"
            extra: `${Vpn.active.length} / ${Vpn.connections.length} UP`
        }
        Repeater {
            model: Vpn.connections

            Check {
                required property var modelData

                width: root.width - (web.width + 48)
                title: modelData.name
                note: (modelData.type ?? "").toUpperCase()
                on: modelData.active
                onToggled: Vpn.toggle(modelData)
            }
        }

        Item { width: 1; height: 14 }

        Sub {
            width: parent.width
            en: "NEARBY SHARE"
            zh: "隔空投送"
            extra: Config.transfer.provider.toUpperCase()
        }

        Flow {
            topPadding: 12
            width: parent.width
            spacing: 8

            Btn {
                text: "LOCALSEND"
                icon: "cell_tower"
                picked: Config.transfer.provider === "localsend"
                onClicked: {
                    Config.setValue("transfer", "provider", "localsend");
                    LocalSend.startServer();
                }
            }
            Btn {
                text: "AIRDROP"
                icon: "cell_tower"
                picked: Config.transfer.provider === "airdrop"
                onClicked: Config.setValue("transfer", "provider", "airdrop")
            }
            Btn {
                visible: Config.transfer.provider === "localsend"
                text: "OPEN LOCALSEND"
                icon: "open_in_new"
                onClicked: LocalSend.show()
            }
        }
    }
}
