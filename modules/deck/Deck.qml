import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// The animated Deck station: pulls the live desktop back into a card in the center
// with System on the left, Quick Controls on the right, and Launch / Now Playing below.
// Navigating to Dashboard, Settings, or Player smoothly animates the desktop card
// into its corner thumbnail (bottom-right for Dashboard, bottom-left for Settings,
// top-right for Player) and slides the station in.
PanelWindow {
    id: root

    readonly property var monitor: Compositor.monitorFor(screen)
    readonly property bool focused: monitor?.focused ?? false
    readonly property bool isTargetScreen: Requests.targetScreen !== "" ? screen.name === Requests.targetScreen : focused
    readonly property string targetView: !isTargetScreen ? "" : Requests.deckOpen ? "deck" : Requests.dashboardOpen ? "dashboard" : Requests.settingsOpen ? "settings" : Requests.playerOpen ? "player" : ""

    property string view: ""     // "" closed | deck | dashboard | settings | player
    property bool up: false
    property bool ready: false
    property bool arrived: false
    property real deskOp: 1
    property real veil: 0

    Behavior on veil { NumberAnimation { duration: Tokens.ms(130) } }

    property real deskX: 0
    property real deskY: 0
    property real deskS: 1
    property real kDeck: view === "deck" && ready && arrived ? 1 : 0
    property real kDash: view === "dashboard" && ready && arrived ? 1 : 0
    property real kSet: view === "settings" && ready && arrived ? 1 : 0
    property real kPlay: view === "player" && ready && arrived ? 1 : 0

    Behavior on kDeck { NumberAnimation { duration: Tokens.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Tokens.ease } }
    Behavior on kDash { NumberAnimation { duration: Tokens.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Tokens.ease } }
    Behavior on kSet { NumberAnimation { duration: Tokens.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Tokens.ease } }
    Behavior on kPlay { NumberAnimation { duration: Tokens.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Tokens.ease } }
    Behavior on deskOp { NumberAnimation { duration: Tokens.ms(220); easing.type: Easing.BezierSpline; easing.bezierCurve: Tokens.ease } }

    readonly property real cardX: Math.round(width / 4)
    readonly property real cardY: Math.round(height * 0.172)
    readonly property real cardW: Math.round(width / 2)
    readonly property real cardH: Math.round(height / 2)
    readonly property real thumbS: 0.2
    readonly property real thumbW: Math.round(width * thumbS)
    readonly property real thumbH: Math.round(height * thumbS)

    readonly property var station: view === "dashboard" ? dashL.item : view === "settings" ? setL.item : view === "player" ? playL.item : null

    MonitorWorkspace {
        id: onScreenWs

        monitor: root.monitor
    }

    function p2(n: int): string {
        return String(n).padStart(2, "0");
    }

    function rectFor(v: string): var {
        switch (v) {
        case "deck":
            return [cardX, cardY, cardW / width];
        case "dashboard":
            return [width - 48 - thumbW, height - 48 - thumbH, thumbS];
        case "settings":
            return [48, height - 48 - thumbH, thumbS];
        case "player":
            return [width - 48 - thumbW, 48, thumbS];
        }
        return [0, 0, 1];
    }

    function aim(v: string, ms: int, curve): void {
        arrived = false;
        if (v !== "") {
            arrive.interval = Math.round(Tokens.ms(ms) * 0.55);
            arrive.restart();
        }
        const r = rectFor(v);
        camX.to = r[0];
        camY.to = r[1];
        camS.to = r[2];
        camX.duration = camY.duration = camS.duration = Tokens.ms(ms);
        camX.easing.bezierCurve = camY.easing.bezierCurve = camS.easing.bezierCurve = curve;
        cam.restart();
    }

    function navigate(v: string): void {
        if (v === "")
            Requests.closeOverlays("");
        else if (v === "deck")
            Requests.openDeck(screen.name);
        else if (v === "dashboard")
            Requests.openDashboard(screen.name);
        else if (v === "settings")
            Requests.openSettings(screen.name);
        else if (v === "player")
            Requests.openPlayer(screen.name);
    }

    function go(v: string): void {
        if (v === view)
            return;
        const was = view;
        view = v;
        unveil.stop();
        if (was === "") {
            cam.stop();
            Compositor.refreshWindows();
            deskX = 0;
            deskY = 0;
            deskS = 1;
            deskOp = 1;
            up = true;
            desk.live = true;
            settle.restart();
        } else if (v === "") {
            settle.stop();
            arrive.stop();
            aim("", 400, Tokens.ease);
            unveil.interval = Math.round(Tokens.ms(400) * 0.6);
            unveil.restart();
        } else {
            aim(v, 500, Tokens.ease);
        }
    }

    onTargetViewChanged: go(targetView)

    visible: up
    WlrLayershell.namespace: "i-shell-deck"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: view !== "" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: view !== "" ? null : passthrough
    color: "transparent"

    Region {
        id: passthrough
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Timer {
        id: settle

        interval: 40
        onTriggered: {
            root.ready = true;
            root.veil = 1;
            root.aim(root.view, 460, Tokens.ease);
        }
    }

    Timer {
        id: unveil

        onTriggered: root.veil = 0
    }

    Timer {
        id: arrive

        onTriggered: root.arrived = true
    }

    ParallelAnimation {
        id: cam

        NumberAnimation {
            id: camX

            target: root
            property: "deskX"
            easing.type: Easing.BezierSpline
        }
        NumberAnimation {
            id: camY

            target: root
            property: "deskY"
            easing.type: Easing.BezierSpline
        }
        NumberAnimation {
            id: camS

            target: root
            property: "deskS"
            easing.type: Easing.BezierSpline
        }
        onFinished: {
            if (root.view === "") {
                root.up = false;
                root.ready = false;
                root.arrived = false;
                desk.live = false;
            }
        }
    }

    Item {
        id: stage

        anchors.fill: parent
        focus: true
        opacity: root.ready ? root.veil : 0

        Keys.onPressed: e => {
            const k = e.key;
            const shift = (e.modifiers & Qt.ShiftModifier) !== 0;
            const arrow = { [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Up]: "up", [Qt.Key_Down]: "down" }[k];
            e.accepted = true;
            if (shift && arrow) {
                const from = { deck: { left: "dashboard", right: "settings", down: "player" }, dashboard: { right: "deck" }, settings: { left: "deck" }, player: { up: "deck" } }[root.view] ?? {};
                if (from[arrow])
                    root.navigate(from[arrow]);
                return;
            }
            if (root.view !== "deck") {
                if (root.station?.key?.(e) ?? false)
                    return;
            }
            if (k === Qt.Key_Escape) {
                root.navigate(root.view === "deck" ? "" : "deck");
                return;
            }
            e.accepted = false;
        }

        // Table under the card
        Rectangle {
            anchors.fill: parent
            color: Tokens.sunk

            Item {
                anchors.fill: parent
                opacity: 1 - Math.max(root.kDash, root.kSet, root.kPlay)
                visible: opacity > 0

                Repeater {
                    model: Math.max(0, Math.ceil(root.width / 160) + 1)

                    Rectangle {
                        required property int index

                        x: index * 160
                        width: 1
                        height: root.height
                        color: Tokens.line
                    }
                }
                Repeater {
                    model: Math.max(0, Math.ceil(root.height / 160) + 1)

                    Rectangle {
                        required property int index

                        y: index * 160
                        width: root.width
                        height: 1
                        color: Tokens.line
                    }
                }
            }
            StationBackdrop {
                readonly property var names: ({ dashboard: ["DASHBOARD", "W"], settings: ["SETTINGS", "E"], player: ["PLAYER", "S"] })

                anchors.fill: parent
                k: Math.max(root.kDash, root.kSet, root.kPlay)
                word: (names[root.view] ?? names[root.kDash > 0 ? "dashboard" : root.kSet > 0 ? "settings" : "player"])[0]
                code: (names[root.view] ?? ["", "—"])[1]
            }
            Lbl {
                anchors.right: parent.right
                anchors.rightMargin: 24
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18
                visible: root.view === "deck"
                text: `TABLE · ${root.screen.name} · ${root.width}×${root.height}`
            }
        }

        Desk {
            id: desk

            screen: root.screen
            monitor: root.monitor
            transformOrigin: Item.TopLeft
            x: root.deskX
            y: root.deskY
            z: 50
            scale: root.deskS
            opacity: root.deskOp
            visible: opacity > 0
        }

        // Frame around the live desktop card + click to return
        Item {
            x: root.deskX
            y: root.deskY
            width: root.width * root.deskS
            height: root.height * root.deskS
            z: 51
            opacity: root.ready && root.view !== "" && root.deskS < 0.98 ? root.deskOp : 0
            visible: opacity > 0

            Rectangle {
                anchors.fill: parent
                color: "transparent"
                border.width: 1
                border.color: Tokens.fg
            }
            Corners {
                inset: -10
                len: 18
            }
            Row {
                anchors.bottom: parent.top
                anchors.bottomMargin: 14
                spacing: 10

                Tag {
                    text: "LIVE"
                }
                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    strong: true
                    text: root.screen.name
                }
                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.view === "deck"
                    text: `WS ${onScreenWs.name ? onScreenWs.name.toUpperCase() : "—"} · ${root.p2(desk.windows.length)} WIN`
                }
            }
            Lbl {
                anchors.top: parent.bottom
                anchors.topMargin: 14
                visible: root.view === "deck"
                text: `SCALE ×${root.monitor?.scale ?? 1} · ${root.monitor?.width ?? root.width}×${root.monitor?.height ?? root.height}@${Math.round(root.monitor?.refreshRate ?? 60)}HZ`
            }
            Lbl {
                anchors.top: parent.bottom
                anchors.topMargin: 14
                anchors.right: parent.right
                text: root.view === "deck" ? "CLICK · ESC — RETURN" : "CLICK — RETURN"
            }
            MouseArea {
                anchors.fill: parent
                onClicked: root.navigate("")
            }
        }

        // North: Deck header & workspace switcher
        Item {
            x: root.cardX
            y: 48 - 60 * (1 - root.kDeck)
            width: root.cardW
            height: root.cardY - 80
            opacity: root.kDeck
            visible: opacity > 0

            Row {
                spacing: 12

                Tag {
                    text: "DECK"
                }
                Txt {
                    visible: Tokens.zh
                    y: 2
                    text: "總控"
                    color: Tokens.mute
                    font.family: Tokens.cjk
                    font.pixelSize: 11
                }
                Lbl {
                    y: 4
                    text: `${Sys.host.toUpperCase()} · ${root.screen.name}`
                }
            }
            Rectangle {
                y: 34
                width: parent.width
                height: 1
                color: Tokens.line3
            }
            Row {
                y: 46
                spacing: 6

                Repeater {
                    model: Compositor.workspaces.filter(w => w.output === root.screen.name).slice(0, 10)

                    Rectangle {
                        id: wsTile

                        required property var modelData
                        readonly property bool cur: Boolean(modelData.focused || modelData.active)

                        width: 44
                        height: 26
                        color: cur ? Tokens.inv : wsHov.hovered ? Tokens.surface2 : "transparent"
                        border.width: 1
                        border.color: cur ? Tokens.accent : Tokens.line2

                        Lbl {
                            anchors.centerIn: parent
                            text: String(wsTile.modelData.name ?? "").replace(/^[^:]+:/, "").toUpperCase()
                            color: wsTile.cur ? Tokens.invFg : Tokens.fg
                            size: 10
                        }

                        HoverHandler { id: wsHov }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: Compositor.switchWorkspace(wsTile.modelData.name)
                        }
                    }
                }
            }
        }

        // West: System + Dashboard button
        Panel {
            x: 48 - 80 * (1 - root.kDeck)
            y: 48
            width: root.cardX - 80
            height: root.height - 96
            opacity: root.kDeck
            visible: opacity > 0
            tag: "SYSTEM"
            zh: "系統"

            DeckSystem {
                anchors.fill: parent
                anchors.topMargin: 44
                anchors.bottomMargin: 76
            }
            NavButton {
                anchors.bottom: parent.bottom
                text: Tokens.bi("DASHBOARD", "儀表板")
                hint: "⇧←"
                onClicked: root.navigate("dashboard")
            }
        }

        // East: Quick Settings + Settings button
        Panel {
            x: root.cardX + root.cardW + 32 + 80 * (1 - root.kDeck)
            y: 48
            width: root.width - root.cardX - root.cardW - 80
            height: root.height - 96
            opacity: root.kDeck
            visible: opacity > 0
            tag: "QUICK"
            zh: "快速設定"

            DeckQuick {
                anchors.fill: parent
                anchors.topMargin: 44
                anchors.bottomMargin: 76
                screenName: root.screen.name
            }
            NavButton {
                anchors.bottom: parent.bottom
                text: Tokens.bi("SETTINGS", "設定")
                hint: "⇧→"
                onClicked: root.navigate("settings")
            }
        }

        // South: Launch Apps button + Now Playing
        Item {
            x: root.cardX
            y: root.cardY + root.cardH + 40 + 60 * (1 - root.kDeck)
            width: root.cardW
            height: root.height - root.cardY - root.cardH - 88
            opacity: root.kDeck
            visible: opacity > 0

            // Launch App Launcher button (triggers LauncherWindow)
            Rectangle {
                id: launchBar

                anchors.left: parent.left
                anchors.bottom: parent.bottom
                width: playing.visible ? parent.width - playing.width - 24 : parent.width
                height: 64
                color: launchHov.hovered ? Tokens.inv : Tokens.surface
                border.width: launchHov.hovered ? 0 : 1
                border.color: Tokens.line3

                Corners {
                    visible: launchHov.hovered
                    inset: -6
                    len: 14
                }

                Row {
                    id: launchRow

                    anchors.left: parent.left
                    anchors.leftMargin: 20
                    anchors.right: launchHint.visible ? launchHint.left : parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14

                    Tag {
                        id: launchTag

                        anchors.verticalCenter: parent.verticalCenter
                        text: "LAUNCH"
                    }
                    Icon {
                        id: launchIcon

                        anchors.verticalCenter: parent.verticalCenter
                        text: "apps"
                        font.pixelSize: 22
                        color: launchHov.hovered ? Tokens.invFg : Tokens.accent
                    }
                    Txt {
                        width: Math.max(0, launchRow.width - launchTag.width - launchIcon.width - 28)
                        anchors.verticalCenter: parent.verticalCenter
                        text: "OPEN APP LAUNCHER"
                        color: launchHov.hovered ? Tokens.invFg : Tokens.fg
                        font.family: Tokens.display
                        font.weight: Tokens.bold
                        font.pixelSize: 16
                        font.letterSpacing: 1.4
                        elide: Text.ElideRight
                    }
                }

                Lbl {
                    id: launchHint

                    visible: launchBar.width >= 460
                    anchors.right: parent.right
                    anchors.rightMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    text: "APPS · CALC · WEB · WALL"
                    color: launchHov.hovered ? Tokens.invMute : Tokens.mute
                    size: 10
                }

                HoverHandler { id: launchHov }
                MouseArea {
                    anchors.fill: parent
                    onClicked: Launcher.show(root.screen.name)
                }
            }

            DeckPlaying {
                id: playing

                visible: Players.active !== null
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: Math.min(380, Math.max(316, Math.round(parent.width * 0.42)))
                height: Math.min(parent.height, 144)
                onOpened: root.navigate("player")
            }
        }

        // Stations, loaded only while active
        Loader {
            id: dashL

            anchors.fill: parent
            active: root.view === "dashboard" || root.kDash > 0
            sourceComponent: Dashboard {
                k: root.kDash
                onCloseRequested: root.navigate("")
            }
        }
        Loader {
            id: setL

            anchors.fill: parent
            active: root.view === "settings" || root.kSet > 0
            sourceComponent: Settings {
                k: root.kSet
                onCloseRequested: root.navigate("")
            }
        }
        Loader {
            id: playL

            anchors.fill: parent
            active: root.view === "player" || root.kPlay > 0
            sourceComponent: Player {
                k: root.kPlay
                liveThumbW: root.thumbW
                liveThumbH: root.thumbH
                onCloseRequested: root.navigate("")
                onFocusRestoreRequested: stage.forceActiveFocus()
            }
        }
    }

    component NavButton: Rectangle {
        id: nav

        property string text
        property string hint
        signal clicked

        x: 16
        width: parent ? parent.width - 32 : 0
        height: 52
        anchors.bottomMargin: 16
        color: navHov.hovered ? Tokens.inv : "transparent"
        border.width: navHov.hovered ? 0 : 1
        border.color: Tokens.line3

        Rectangle {
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            width: hintLbl.implicitWidth + 12
            height: 20
            color: navHov.hovered ? Tokens.accent : Tokens.inv

            Lbl {
                id: hintLbl

                anchors.centerIn: parent
                text: nav.hint
                color: navHov.hovered ? Tokens.accentFg : Tokens.invFg
                font.weight: Font.DemiBold
            }
        }
        Lbl {
            x: 60
            anchors.verticalCenter: parent.verticalCenter
            text: nav.text
            color: navHov.hovered ? Tokens.invFg : Tokens.fg
            font.weight: Font.DemiBold
            size: 12
        }
        HoverHandler {
            id: navHov
        }
        MouseArea {
            anchors.fill: parent
            onClicked: nav.clicked()
        }
    }

    component Panel: Rectangle {
        property string tag
        property string zh

        color: Tokens.surface
        border.width: 1
        border.color: Tokens.line2

        Corners {}

        Row {
            x: 16
            y: 13
            spacing: 10

            Tag {
                text: parent.parent.tag
            }
            Txt {
                visible: Tokens.zh
                y: 2
                text: parent.parent.zh
                color: Tokens.mute
                font.family: Tokens.cjk
                font.pixelSize: 11
            }
        }
        Rectangle {
            x: 16
            y: 43
            width: parent.width - 32
            height: 1
            color: Tokens.line2

            Rectangle {
                width: 28
                height: 1
                color: Tokens.accent
            }
        }
    }
}
