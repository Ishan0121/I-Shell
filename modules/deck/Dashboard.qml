import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../../config"
import "../../services"
import "../../ui"

// The west station: an archive of the machine. Each column opens with an ink
// tile carrying a cropped word. Everything samples only while it is open.
Item {
    id: root

    property real k: 1
    signal closeRequested()

    readonly property real sideW: Math.round(Math.min(360, Math.max(260, width * 0.2)))
    readonly property real cw: width - 48 - 48 - sideW - 48
    readonly property real gap: 32
    readonly property real colA: Math.round(cw * 0.315)
    readonly property int clockPx: Math.min(220, Math.floor(colA / 3.05))
    readonly property real colB: Math.round((cw - colA - 2 * gap) / 2)
    property var cpuHist: []
    property var rxHist: []
    property var txHist: []
    property var procs: []
    readonly property var disk: Resources.disks.find(d => d.mount === "/") ?? null
    property int packages: 0

    function p2(n: int): string {
        return String(n).padStart(2, "0");
    }

    function bytes(n: real): string {
        if (n >= 1073741824)
            return (n / 1073741824).toFixed(1) + "G";
        if (n >= 1048576)
            return (n / 1048576).toFixed(1) + "M";
        return Math.round(n / 1024) + "K";
    }

    function key(e): bool {
        return false;
    }

    opacity: k
    visible: k > 0

    Component.onCompleted: {
        Resources.watchers++;
        Net.refreshAddresses();
        Calendar.refresh();
        pkgProc.running = true;
        psProc.running = true;
    }
    Component.onDestruction: Resources.watchers--

    Timer {
        interval: 1500
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const push = (a, v) => a.concat([v]).slice(-60);
            root.cpuHist = push(root.cpuHist, Resources.cpu);
            root.rxHist = push(root.rxHist, Resources.netRx);
            root.txHist = push(root.txHist, Resources.netTx);
        }
    }

    Timer {
        interval: 3000
        running: root.visible
        repeat: true
        onTriggered: psProc.running = true
    }

    Process {
        id: psProc

        command: ["ps", "-eo", "comm,pcpu,rss", "--sort=-pcpu", "--no-headers"]
        stdout: StdioCollector {
            onStreamFinished: root.procs = text.trim().split("\n").slice(0, 6).map(l => {
                const f = l.trim().split(/\s+/);
                return { name: f[0], cpu: parseFloat(f[1]) || 0, rss: (parseInt(f[2]) || 0) * 1024 };
            })
        }
    }

    Process {
        id: pkgProc

        command: ["sh", "-c", "pacman -Qq 2>/dev/null | wc -l"]
        stdout: StdioCollector {
            onStreamFinished: root.packages = parseInt(text) || 0
        }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    // ── header ──
    Item {
        x: 48
        y: 48 - 40 * (1 - root.k)
        width: root.cw - 32
        height: 44

        Row {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, parent.width - closeDashBtn.width - 16)
            spacing: 12

            Tag {
                id: dashTag

                anchors.verticalCenter: parent.verticalCenter
                text: "DASHBOARD"
            }
            Txt {
                id: dashZh

                visible: Tokens.zh
                anchors.verticalCenter: parent.verticalCenter
                text: "儀表板"
                color: Tokens.mute
                font.family: Tokens.cjk
                font.pixelSize: 11
            }
            Lbl {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, parent.width - dashTag.width - (dashZh.visible ? dashZh.width + 24 : 12))
                elide: Text.ElideRight
                text: `${Sys.host.toUpperCase()} · ${Sys.kernel.toUpperCase()} · UP ${Sys.uptime}`
            }
        }
        Btn {
            id: closeDashBtn

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "ESC · CLOSE"
            icon: "close"
            onClicked: root.closeRequested()
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Tokens.line3

            Rectangle {
                width: 320
                height: 3
                y: -1
                color: Tokens.fg
            }
        }
    }

    Flickable {
        id: dashScroll

        x: 0
        y: 108
        width: root.width
        height: Math.max(0, root.height - y)
        contentWidth: width
        contentHeight: Math.max(colACol.implicitHeight, colBCol.implicitHeight, colCCol.implicitHeight, sideCol.implicitHeight) + 48
        clip: true
        flickableDirection: Flickable.VerticalFlick

    // ── column A: time, agenda, tasks ──
    Column {
        id: colACol

        x: 48 - 60 * (1 - root.k)
        y: 12
        width: root.colA
        spacing: 16

        Item {
            width: parent.width
            height: root.clockPx + 168

            Row {
                Roll {
                    value: root.p2(Config.formatHour(clock.hours))
                    family: Tokens.display
                    weight: Tokens.thin
                    pixelSize: root.clockPx
                }
                Txt {
                    text: ":"
                    color: Tokens.mute
                    font.family: Tokens.display
                    font.weight: Tokens.thin
                    font.pixelSize: root.clockPx
                }
                Roll {
                    value: root.p2(clock.minutes)
                    family: Tokens.display
                    weight: Tokens.thin
                    pixelSize: root.clockPx
                }
            }
            Row {
                x: 8
                y: root.clockPx + 42
                spacing: 12

                Rectangle {
                    y: 5
                    width: 6
                    height: 6
                    color: Tokens.accent
                }
                Lbl {
                    strong: true
                    size: 15
                    text: {
                        const d = clock.date;
                        return `${["SUNDAY", "MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY"][d.getDay()]} · ${d.getFullYear()}.${root.p2(d.getMonth() + 1)}.${root.p2(d.getDate())}`;
                    }
                }
            }
            Item {
                x: 8
                y: root.clockPx + 80
                width: parent.width - 8
                height: 30

                readonly property date d: clock.date
                readonly property int year: d.getFullYear()
                readonly property bool leap: (year % 4 === 0 && year % 100 !== 0) || (year % 400 === 0)
                readonly property int daysInYear: leap ? 366 : 365
                readonly property int day: Math.floor((d - new Date(year, 0, 1)) / 86400000) + 1
                readonly property int week: Math.ceil(day / 7)

                Lbl {
                    text: `WEEK ${root.p2(parent.week)} · DAY ${String(parent.day).padStart(3, "0")} / ${parent.daysInYear}`
                }
                Row {
                    y: 18
                    spacing: 2

                    Repeater {
                        model: 52

                        Rectangle {
                            required property int index

                            width: (root.colA - 8 - 51 * 2) / 52
                            height: 12
                            color: index + 1 < parent.parent.week ? Tokens.fg2 : index + 1 === parent.parent.week ? Tokens.accent : Tokens.line2
                        }
                    }
                }
            }
            Row {
                x: 8
                y: root.clockPx + 132
                spacing: 30

                Repeater {
                    model: ["UTC", "TYO", "LON"]

                    Row {
                        required property string modelData

                        function tzOffsetHours(d, code: string): int {
                            if (code === "TYO")
                                return 9;
                            if (code !== "LON")
                                return 0;
                            const y = d.getUTCFullYear();
                            const lastSun = m => {
                                const last = new Date(Date.UTC(y, m + 1, 0, 1, 0, 0));
                                return new Date(Date.UTC(y, m + 1, 0 - last.getUTCDay(), 1, 0, 0));
                            };
                            return (d >= lastSun(2) && d < lastSun(9)) ? 1 : 0;
                        }

                        function tzText(d, code: string): string {
                            const t = new Date(d.getTime() + tzOffsetHours(d, code) * 3600000);
                            const h24 = t.getUTCHours();
                            const m = root.p2(t.getUTCMinutes());
                            if (!Config.appearance.use12Hour)
                                return `${root.p2(h24)}:${m}`;
                            return `${root.p2(Config.formatHour(h24))}:${m} ${h24 >= 12 ? "PM" : "AM"}`;
                        }

                        spacing: 10

                        Lbl {
                            y: 6
                            text: parent.modelData
                        }
                        Txt {
                            text: parent.tzText(clock.date, parent.modelData)
                            font.family: Tokens.display
                            font.weight: Tokens.bold
                            font.pixelSize: 20
                        }
                    }
                }
            }
        }

        Tile {
            word: "CAL"
            no: "01"
            en: "AGENDA"
            zh: "行程"
        }

        // all-day events
        Flow {
            readonly property list<var> allDayEvents: Calendar.eventsOn(clock.date).filter(ev => ev.allDay)

            visible: allDayEvents.length > 0
            width: parent.width
            spacing: 6

            Repeater {
                model: parent.allDayEvents

                Rectangle {
                    required property var modelData

                    width: Math.min(parent.width, allDayLbl.implicitWidth + 16)
                    height: 24
                    color: Tokens.surface2
                    border.width: 1
                    border.color: Tokens.accent

                    Lbl {
                        id: allDayLbl

                        anchors.centerIn: parent
                        width: parent.width - 12
                        elide: Text.ElideRight
                        strong: true
                        text: `ALL DAY · ${parent.modelData.title}`
                    }
                }
            }
        }

        // today from 08:00 to midnight
        Item {
            id: agenda

            readonly property list<var> today: Calendar.eventsOn(clock.date)
            readonly property real hours: 16

            width: parent.width
            height: 360

            Repeater {
                model: 17

                Item {
                    required property int index

                    y: index * agenda.height / agenda.hours
                    width: agenda.width
                    height: 1

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Tokens.line
                    }
                    Lbl {
                        visible: parent.index % 2 === 0
                        y: 3
                        text: root.p2(8 + parent.index)
                        size: 9
                    }
                }
            }
            Repeater {
                model: agenda.today.filter(ev => !ev.allDay)

                Rectangle {
                    required property var modelData
                    readonly property real from: Math.max(8, modelData.s.getHours() + modelData.s.getMinutes() / 60)
                    readonly property real to: Math.min(24, Math.max(from + 0.5, modelData.e.getHours() + modelData.e.getMinutes() / 60 || 24))

                    x: 64
                    y: (from - 8) / agenda.hours * agenda.height
                    width: agenda.width - 64
                    height: Math.max(24, (to - from) / agenda.hours * agenda.height)
                    color: Tokens.surface2
                    border.width: 1
                    border.color: Tokens.line2
                    clip: true

                    Rectangle {
                        width: 3
                        height: parent.height
                        color: Tokens.fg
                    }
                    Txt {
                        x: 12
                        y: 4
                        width: parent.width - 20
                        text: parent.modelData.title
                        font.family: Tokens.display
                        font.weight: Tokens.bold
                        font.pixelSize: 13
                    }
                }
            }
            Rectangle {
                readonly property real h: clock.date.getHours() + clock.date.getMinutes() / 60

                visible: h >= 8
                y: (h - 8) / agenda.hours * agenda.height
                width: agenda.width
                height: 1
                color: Tokens.accent

                Rectangle {
                    x: 52
                    y: -4
                    width: 9
                    height: 9
                    color: Tokens.accent
                }
                Lbl {
                    anchors.right: parent.right
                    y: -16
                    strong: true
                    text: `NOW ${Config.formatTime(clock.date)}`
                }
            }
            Lbl {
                visible: agenda.today.length === 0
                anchors.centerIn: parent
                text: Tokens.bi("NOTHING TODAY", "今日無行程")
            }
        }

        Column {
            width: parent.width

            SectionLine {
                en: "TODO"
                zh: "待辦"
                extra: Calendar.server ? "CALDAV · VTODO" : "LOCAL"
            }
            Lbl {
                visible: Calendar.todos.length === 0
                topPadding: 12
                text: Tokens.bi("NO TASKS", "沒有待辦")
            }
            Repeater {
                model: Calendar.todos.slice(0, 5)

                Item {
                    required property var modelData

                    width: root.colA
                    height: 38

                    Rectangle {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14
                        height: 14
                        color: parent.modelData.done ? Tokens.accent : "transparent"
                        border.width: parent.modelData.done ? 0 : 1
                        border.color: Tokens.fg
                    }
                    Txt {
                        x: 38
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 48
                        text: parent.modelData.title
                        color: parent.modelData.done ? Tokens.mute : Tokens.fg
                        font.strikeout: parent.modelData.done
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: Calendar.toggleTodo(parent.modelData.id)
                    }
                }
            }
        }
    }

    // ── column B: telemetry ──
    Column {
        id: colBCol

        x: 48 + root.colA + root.gap - 60 * (1 - root.k)
        y: 12
        width: root.colB
        spacing: 16

        Tile {
            word: "SYS"
            no: "02"
            en: "TELEMETRY"
            zh: "系統遙測"
        }

        Card {
            height: 244

            CardHead {
                en: "CPU"
                note: `${Math.round(Resources.cpuTemp)}°C · ${root.cpuHist.length * 1.5 | 0}S`
                value: Math.round(Resources.cpu * 100)
            }
            Bars {
                y: 62
                values: root.cpuHist
                max: 1
                height: 150
            }
        }

        Card {
            height: 164
            visible: Resources.gpu !== null

            CardHead {
                en: "GPU"
                note: Resources.gpu ? `${Math.round(Resources.gpu.temp)}°C` : ""
                value: Math.round((Resources.gpu?.util ?? 0) * 100)
            }
            Meter {
                y: 70
                label: "VRAM"
                ratio: Resources.gpu ? Resources.gpu.memUsed / Resources.gpu.memTotal : 0
                text: Resources.gpu ? `${root.bytes(Resources.gpu.memUsed)} / ${root.bytes(Resources.gpu.memTotal)}` : ""
            }
            Meter {
                y: 110
                label: "UTIL"
                ratio: Resources.gpu?.util ?? 0
                text: `${Math.round((Resources.gpu?.util ?? 0) * 100)}%`
            }
        }

        Card {
            height: 150

            Meter {
                y: 20
                label: "MEM"
                ratio: Resources.memRatio
                text: `${root.bytes(Resources.memUsed)} / ${root.bytes(Resources.memTotal)}`
            }
            Meter {
                y: 60
                label: "SWAP"
                ratio: Resources.swapTotal > 0 ? Resources.swapUsed / Resources.swapTotal : 0
                text: `${root.bytes(Resources.swapUsed)} / ${root.bytes(Resources.swapTotal)}`
            }
            Meter {
                y: 100
                label: "ROOT"
                ratio: root.disk ? root.disk.used / root.disk.size : 0
                text: root.disk ? `${root.bytes(root.disk.used)} / ${root.bytes(root.disk.size)}` : ""
            }
        }

        Column {
            width: parent.width

            SectionLine {
                en: "TOP"
                zh: "程序"
                extra: "BY CPU"
            }
            Repeater {
                model: root.procs

                Item {
                    required property var modelData
                    required property int index

                    width: root.colB
                    height: 34

                    Lbl {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.p2(parent.index + 1)
                    }
                    Txt {
                        x: 48
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, parent.width - 220)
                        elide: Text.ElideRight
                        text: parent.modelData.name
                        font.family: Tokens.display
                        font.weight: Tokens.bold
                    }
                    Lbl {
                        anchors.right: parent.right
                        anchors.rightMargin: 90
                        anchors.verticalCenter: parent.verticalCenter
                        strong: true
                        text: `${parent.modelData.cpu.toFixed(1)}%`
                    }
                    Lbl {
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.bytes(parent.modelData.rss)
                    }
                }
            }
        }
    }

    // ── column C: network, log, media ──
    Column {
        id: colCCol

        x: 48 + root.colA + root.colB + 2 * root.gap - 60 * (1 - root.k)
        y: 12
        width: root.colB
        spacing: 16

        Tile {
            word: "NET"
            no: "03"
            en: "NETWORK"
            zh: "網路"
        }

        Card {
            height: 300

            CardHead {
                en: Net.wired ? (Net.wired.name ?? "WIRED").toUpperCase() : "WI-FI"
                note: `↓ ${root.bytes(Resources.netRx)}/S · ↑ ${root.bytes(Resources.netTx)}/S`
                value: -1
            }
            Bars {
                y: 62
                values: root.rxHist
                max: Math.max(1, ...root.rxHist, ...root.txHist)
                height: 120
                lead: root.txHist
            }
            Column {
                x: 16
                y: 196
                width: parent.width - 32

                Repeater {
                    model: [
                        ["WIRED", Net.wiredConnected ? `${Net.addressOf(Net.wired) || "UP"}` : "DOWN"],
                        ["WI-FI", Net.activeWifi ? `${Net.activeWifi.name} · ${Math.round(Net.activeWifi.signalStrength * 100)}%` : (Net.wifiEnabled ? "NOT CONNECTED" : "OFF")],
                        ["VPN", Vpn.active.length ? Vpn.active.map(c => c.name).join(" · ") : "NONE"]
                    ]

                    Item {
                        required property var modelData

                        width: parent.width
                        height: 28

                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            strong: true
                            text: parent.modelData[0]
                        }
                        Lbl {
                            x: 110
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 110
                            elide: Text.ElideRight
                            text: parent.modelData[1]
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: Tokens.line
                        }
                    }
                }
            }
        }

        Tile {
            word: "LOG"
            no: "04"
            en: "TRANSMISSIONS"
            zh: "通知"
        }

        Column {
            width: parent.width

            Repeater {
                model: Notifs.list.slice(0, 6)

                Item {
                    required property var modelData

                    width: root.colB
                    height: 36

                    Lbl {
                        x: 4
                        anchors.verticalCenter: parent.verticalCenter
                        text: Config.formatTime(new Date(parent.modelData.time))
                    }
                    Lbl {
                        x: 60
                        anchors.verticalCenter: parent.verticalCenter
                        width: 110
                        elide: Text.ElideRight
                        strong: true
                        text: parent.modelData.appName || "—"
                    }
                    Txt {
                        x: 180
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, parent.width - 184)
                        elide: Text.ElideRight
                        text: parent.modelData.summary
                        font.pixelSize: 13
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Tokens.line
                    }
                }
            }
            Lbl {
                visible: Notifs.list.length === 0
                topPadding: 10
                text: "NO TRANSMISSIONS"
            }
        }
    }

    // ── right of the columns: node info + now playing ──
    Column {
        id: sideCol

        x: root.width - 48 - root.sideW + 60 * (1 - root.k)
        y: 12
        width: root.sideW
        spacing: 0

        Lbl {
            text: "NODE"
        }
        Txt {
            width: parent.width
            topPadding: 8
            bottomPadding: 10
            text: Sys.host.toUpperCase()
            font.family: Tokens.display
            font.weight: Tokens.heavy
            font.pixelSize: 54
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 24
            elide: Text.ElideRight
        }
        Lbl {
            bottomPadding: 22
            strong: true
            text: Sys.user.toUpperCase()
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Tokens.line3
        }
        Repeater {
            model: [["KERNEL", Sys.kernel], ["COMPOSITOR", Compositor.compositor.toUpperCase()], ["SHELL", "QUICKSHELL · I-SHELL"], ["PACKAGES", root.packages > 0 ? String(root.packages) : "—"], ["UPTIME", Sys.uptime], ["DISPLAYS", Array.from(Quickshell.screens).map(s => s.name).join(" + ")]]

            Item {
                required property var modelData

                width: root.sideW
                height: 42

                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[0]
                }
                Txt {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, parent.width - 108)
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: parent.modelData[1]
                    font.family: Tokens.mono
                    font.pixelSize: 13
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tokens.line
                }
            }
        }
        Item {
            width: 1
            height: 24
        }

        // what plays, opening the player
        Rectangle {
            visible: Players.active !== null
            width: root.sideW
            height: 150
            color: Tokens.surface
            border.width: 1
            border.color: mediaHov.hovered ? Tokens.fg : Tokens.line2

            Rectangle {
                id: mart

                x: 14
                y: 14
                width: 122
                height: 122
                color: Tokens.inv

                Image {
                    anchors.fill: parent
                    source: Players.active?.trackArtUrl ?? ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(244, 244)
                }
            }
            Column {
                x: mart.x + mart.width + 16
                y: 18
                width: parent.width - x - 14
                spacing: 6

                Lbl {
                    text: "NOW PLAYING · CLICK"
                }
                Txt {
                    width: parent.width
                    text: Players.active?.trackTitle ?? ""
                    font.family: Tokens.display
                    font.weight: Tokens.bold
                    font.pixelSize: 20
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }
                Lbl {
                    width: parent.width
                    elide: Text.ElideRight
                    text: Players.active?.trackArtist ?? ""
                }
            }
            HoverHandler {
                id: mediaHov
            }
            MouseArea {
                anchors.fill: parent
                onClicked: Requests.openPlayer()
            }
        }
    }
    }

    // ── parts ──
    component Tile: Rectangle {
        property string word
        property string no
        property string en
        property string zh

        width: parent ? parent.width : 0
        height: 120
        color: Tokens.inv
        clip: true

        Txt {
            x: 10
            y: -14
            text: parent.word
            color: Tokens.invFg
            font.family: Tokens.display
            font.weight: Tokens.heavy
            font.pixelSize: 190
            font.letterSpacing: -3.8
        }
        Rectangle {
            width: 12
            height: 12
            color: Tokens.accent
        }
        Column {
            anchors.right: parent.right
            anchors.rightMargin: 18
            y: 16
            spacing: 5

            Lbl {
                anchors.right: parent.right
                text: parent.parent.no
                color: Tokens.invMute
            }
            Txt {
                anchors.right: parent.right
                text: parent.parent.en
                color: Tokens.invFg
                font.family: Tokens.display
                font.weight: Tokens.bold
                font.pixelSize: 16
                font.letterSpacing: 1.9
            }
            Txt {
                visible: Tokens.zh
                anchors.right: parent.right
                text: parent.parent.zh
                color: Tokens.invMute
                font.family: Tokens.cjk
                font.pixelSize: 11
            }
        }
    }

    component Card: Rectangle {
        width: parent ? parent.width : 0
        color: Tokens.alpha(Tokens.surface, 0.7)
        border.width: 1
        border.color: Tokens.line2
    }

    component CardHead: Item {
        property string en
        property string note
        property int value: -1

        x: 16
        y: 14
        width: parent ? parent.width - 32 : 0
        height: 40

        Lbl {
            y: 18
            strong: true
            text: parent.en
        }
        Lbl {
            x: 90
            y: 18
            text: parent.note
        }
        Row {
            visible: parent.value >= 0
            anchors.right: parent.right

            Roll {
                value: String(Math.max(0, parent.parent.value)).padStart(2, "0")
                family: Tokens.display
                weight: Tokens.heavy
                pixelSize: 40
            }
            Lbl {
                y: 22
                text: "%"
            }
        }
    }

    component Meter: Item {
        property string label
        property real ratio
        property string text

        x: 16
        width: parent ? parent.width - 32 : 0
        height: 30

        Lbl {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.label
        }
        Row {
            x: 64
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Repeater {
                model: 40

                Rectangle {
                    required property int index
                    readonly property int k: Math.round(parent.parent.ratio * 40)

                    width: (parent.parent.width - 64 - 140 - 39 * 2) / 40
                    height: 12
                    color: index < k ? (index === k - 1 ? Tokens.accent : Tokens.fg) : Tokens.line2
                }
            }
        }
        Lbl {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            strong: true
            text: parent.text
        }
    }

    // history as bars; `lead` draws a second series as accent caps
    component Bars: Item {
        property var values: []
        property var lead: []
        property real max: 1

        x: 16
        width: parent ? parent.width - 32 : 0

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Tokens.line3
        }
        Row {
            anchors.bottom: parent.bottom
            spacing: 2
            layoutDirection: Qt.RightToLeft
            width: parent.width

            Repeater {
                model: 60

                Item {
                    required property int index
                    readonly property var bars: parent.parent
                    readonly property real v: bars.values[bars.values.length - 1 - index] ?? 0
                    readonly property real l: bars.lead[bars.lead.length - 1 - index] ?? -1

                    width: (bars.width - 59 * 2) / 60
                    height: bars.height

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: Math.max(1, parent.v / parent.bars.max * parent.height)
                        color: Tokens.fg2
                    }
                    Rectangle {
                        visible: parent.l >= 0
                        y: parent.height - Math.max(2, parent.l / parent.bars.max * parent.height)
                        width: parent.width
                        height: 2
                        color: Tokens.accent
                    }
                }
            }
        }
    }

    component SectionLine: Item {
        property string en
        property string zh
        property string extra

        width: parent ? parent.width : 0
        height: 36

        Row {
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
        Lbl {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: parent.extra
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Tokens.line2
        }
    }
}
