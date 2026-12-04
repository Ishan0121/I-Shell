import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets
import "../../config"
import "../../services"
import "../../ui"

// The text-first rail: a 320 px drawer that slides out of the edge (or stays
// pinned). Pure desktop shell: status, notifications, media, telemetry, tray,
// quick utilities, settings, and session controls.
Item {
    id: root

    required property var monitor
    property bool revealed: false
    property string activePopout: ""
    readonly property bool horizontal: false
    readonly property bool mirrored: false
    readonly property real exposedWidth: width + x
    readonly property list<var> btConnected: Bluetooth.devices.values.filter(d => d.connected)
    readonly property var next: Calendar.upcoming(1)[0] ?? null
    readonly property var activeWin: ToplevelManager.activeToplevel ?? null
    property real cascade: 1

    signal dragged(real dx)
    signal itemClicked(string popout, real y)

    MonitorWorkspace {
        id: onScreen

        monitor: root.monitor
    }

    function p2(n: int): string {
        return String(n).padStart(2, "0");
    }

    function collect(item: Item, out): void {
        for (const c of item.children) {
            if (!c.visible)
                continue;
            if (c.popout !== undefined) {
                if (c.popout !== "")
                    out.push(c);
            } else {
                collect(c, out);
            }
        }
    }

    function popoutAt(pos: real): var {
        const items = [];
        collect(column, items);
        const viewTop = colScroll.y;
        const viewBottom = colScroll.y + colScroll.height;
        for (let i = 0; i < items.length; i++) {
            const it = items[i];
            const start = it.mapToItem(root, 0, 0).y;
            const from = Math.max(viewTop, start);
            const to = Math.min(viewBottom, start + it.height);
            if (pos >= from && pos < to)
                return { id: it.popout, y: start + it.height / 2 };
        }
        return null;
    }

    function anchorFor(id: string): real {
        const items = [];
        collect(column, items);
        const it = items.find(i => i.popout === id);
        if (it)
            return it.mapToItem(root, 0, it.height / 2).y;
        const footItems = [];
        collect(foot, footItems);
        const fit = footItems.find(i => i.popout === id);
        return fit ? fit.mapToItem(root, 0, fit.height / 2).y : height / 2;
    }

    function fade(order: int): real {
        return Math.max(0, Math.min(1, cascade * 14 - order));
    }

    function isNetworkTray(item: var): bool {
        if (!item)
            return false;
        const id = String(item.id ?? "").toLowerCase();
        const title = String(item.title ?? "").toLowerCase();
        const tip = String(item.tooltipTitle ?? "").toLowerCase();
        return id.includes("nm-applet") || id.includes("nm-tray") || id.includes("networkmanager")
            || title === "network" || title === "networkmanager applet"
            || tip.includes("networkmanager");
    }

    function networkTrayItem(): var {
        for (const item of SystemTray.items.values) {
            if (isNetworkTray(item))
                return item;
        }
        return null;
    }

    width: Theme.barWidth
    height: parent.height
    x: revealed ? 0 : -width

    Behavior on x {
        NumberAnimation {
            duration: Tokens.ms(root.revealed ? 220 : 180)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.revealed ? Tokens.ease : Tokens.easeIn
        }
    }

    onRevealedChanged: {
        if (revealed) {
            rule.play(340);
            cascadeAnim.restart();
            Resources.watchers++;
        } else {
            Resources.watchers--;
        }
    }

    NumberAnimation {
        id: cascadeAnim

        target: root
        property: "cascade"
        from: 0
        to: 1
        duration: Tokens.ms(420)
    }

    Rectangle {
        anchors.fill: parent
        color: Tokens.surface
    }

    // Exposed edge rule with ruler ticks
    Grow {
        id: rule

        from: "top"
        x: parent.width - 1
        width: 1
        height: parent.height
        color: Tokens.line3
    }

    Repeater {
        model: Math.max(0, Math.ceil(root.height / 12))

        Rectangle {
            required property int index

            x: root.width - 5
            y: index * 12
            width: 4
            height: 1
            color: Tokens.line2
        }
    }

    Flickable {
        id: colScroll

        x: 0
        y: 18
        width: parent.width - 1
        height: Math.max(0, foot.y - y - 12)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: column.implicitHeight

        Column {
            id: column

            width: colScroll.width
            spacing: 0

        // Clock + Pin button
        Item {
            visible: Config.bar.showClock
            width: parent.width
            height: visible ? 102 : 0
            opacity: root.fade(0)

            SystemClock {
                id: clock

                precision: SystemClock.Minutes
            }

            Row {
                x: 22

                Roll {
                    value: root.p2(Config.formatHour(clock.hours))
                    family: Tokens.display
                    weight: Tokens.thin
                    pixelSize: 60
                }
                Txt {
                    text: ":"
                    color: Tokens.mute
                    font.family: Tokens.display
                    font.weight: Tokens.thin
                    font.pixelSize: 60
                }
                Roll {
                    value: root.p2(clock.minutes)
                    family: Tokens.display
                    weight: Tokens.thin
                    pixelSize: 60
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 22
                y: 8
                width: 28
                height: 28
                color: ShellState.barPinned ? Tokens.inv : pinHov.hovered ? Tokens.surface2 : "transparent"
                border.width: 1
                border.color: ShellState.barPinned ? Tokens.inv : Tokens.line2

                Icon {
                    anchors.centerIn: parent
                    text: "push_pin"
                    color: ShellState.barPinned ? Tokens.accent : Tokens.mute
                    font.pixelSize: 15
                }
                HoverHandler {
                    id: pinHov
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: ShellState.toggle("barPinned")
                }
            }

            Lbl {
                x: 22
                y: 76
                strong: true
                text: {
                    const d = clock.date;
                    return `${["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"][d.getDay()]} · ${d.getFullYear()}.${root.p2(d.getMonth() + 1)}.${root.p2(d.getDate())}`;
                }
            }
        }

        // Focused window / workspace indicator (read-only shell context)
        Item {
            width: parent.width
            height: 44
            opacity: root.fade(1)

            Rectangle {
                x: 22
                width: parent.width - 44
                height: 1
                color: Tokens.line
            }

            Row {
                x: 22
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 44
                spacing: 10

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    color: root.activeWin ? Tokens.accent : Tokens.line3
                }

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(40, parent.width - 16 - (wsTag.visible ? wsTag.width + 10 : 0))
                    text: root.activeWin ? (root.activeWin.title || root.activeWin.appId || "ACTIVE").toUpperCase() : "DESKTOP"
                    color: root.activeWin ? Tokens.fg : Tokens.mute
                    font.family: Tokens.mono
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }

                Tag {
                    id: wsTag

                    visible: onScreen.name !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: ("WS " + onScreen.name.replace(/^[^:]+:/, "")).toUpperCase()
                }
            }

            Rectangle {
                anchors.bottom: parent.bottom
                x: 22
                width: parent.width - 44
                height: 1
                color: Tokens.line
            }
        }

        // Interactive workspace switcher + keyboard layout badge
        Item {
            id: wsSection

            property real wsWheelAccum: 0
            readonly property var monWorkspaces: {
                const monName = root.monitor?.name ?? "";
                const scoped = Compositor.workspaces.filter(w => !monName || !w.output || w.output === monName);
                const slotOf = w => {
                    const shortName = String(w.name ?? "").replace(/^[^:]+:/, "");
                    const parsedName = /^\d+$/.test(shortName) ? parseInt(shortName, 10) : 0;
                    return (Number(w.idx) > 0 ? Number(w.idx) : 0)
                        || (parsedName > 0 ? parsedName : 0)
                        || (Number(w.id) > 0 ? Number(w.id) : 0);
                };
                const winCountFor = w => {
                    if ((w.windows ?? 0) > 0)
                        return w.windows;
                    return (Compositor.toplevels ?? []).filter(win => win.workspace === w.name && (!win.output || !w.output || win.output === w.output)).length;
                };

                // Niri and Umbriel use dynamic ordered workspaces (populated + 1 trailing empty)
                // managed entirely by the compositor; never pad or invent skipped slots.
                if (Compositor.isNiri || Compositor.isUmbriel) {
                    return scoped.slice().sort((a, b) => slotOf(a) - slotOf(b)).map((w, i) => {
                        const sn = String(w.name ?? "").replace(/^[^:]+:/, "");
                        const isNum = sn === "" || /^\d+$/.test(sn);
                        return {
                            id: w.id,
                            idx: i + 1,
                            label: isNum ? String(i + 1) : sn.toUpperCase(),
                            switchTarget: isNum ? String(i + 1) : sn,
                            name: w.name,
                            output: w.output,
                            focused: !!w.focused,
                            active: !!w.active,
                            windows: winCountFor(w)
                        };
                    });
                }

                // Hyprland: fixed numbered slots (at least 1..5) so users can jump to any slot.
                const bySlot = {};
                const extra = [];
                let maxSlot = 5;
                for (const w of scoped) {
                    const slot = slotOf(w);
                    if (slot > 0 && !bySlot[slot]) {
                        bySlot[slot] = w;
                        if (slot > maxSlot)
                            maxSlot = slot;
                    } else {
                        extra.push(w);
                    }
                }
                const out = [];
                for (let i = 1; i <= maxSlot; i++) {
                    out.push(bySlot[i] ?? {
                        id: i,
                        name: String(i),
                        output: monName,
                        focused: false,
                        active: false,
                        windows: 0
                    });
                }
                for (const w of extra)
                    out.push(w);
                return out;
            }

            visible: Config.bar.showWorkspaces && (monWorkspaces.length > 0 || KeyboardLayout.shortName !== "")
            width: parent.width
            height: visible ? 36 : 0
            opacity: root.fade(1)

            Row {
                id: wsRow

                x: 22
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        const list = wsSection.monWorkspaces;
                        if (!list || list.length <= 1)
                            return;
                        const dy = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                        if (dy === 0)
                            return;
                        wsSection.wsWheelAccum += dy;
                        if (Math.abs(wsSection.wsWheelAccum) < 120) {
                            event.accepted = true;
                            return;
                        }
                        const step = wsSection.wsWheelAccum < 0 ? 1 : -1;
                        wsSection.wsWheelAccum = 0;
                        let cur = list.findIndex(w => !!w.active || !!w.focused || w.name === onScreen.name);
                        if (cur < 0)
                            cur = 0;
                        const next = (cur + step + list.length) % list.length;
                        if (next !== cur)
                            Compositor.switchWorkspace(list[next].switchTarget ?? list[next].name, root.monitor?.name ?? "");
                        event.accepted = true;
                    }
                }

                Repeater {
                    model: parent.parent.monWorkspaces

                    Rectangle {
                        id: wsBtn

                        required property var modelData
                        readonly property bool active: !!modelData.active || !!modelData.focused || modelData.name === onScreen.name
                        readonly property string shortWs: modelData.label ?? String(modelData.name ?? "").replace(/^[^:]+:/, "").toUpperCase()

                        width: Math.max(24, wsLbl.implicitWidth + 12)
                        height: 22
                        color: active ? Tokens.inv : wsHov.hovered ? Tokens.surface2 : "transparent"
                        border.width: active ? 0 : 1
                        border.color: wsHov.hovered ? Tokens.accent : (modelData.windows ?? 0) > 0 ? Tokens.line3 : Tokens.line2

                        Lbl {
                            id: wsLbl

                            anchors.centerIn: parent
                            strong: wsBtn.active
                            text: wsBtn.shortWs
                            color: wsBtn.active ? Tokens.invFg : (wsBtn.modelData.windows ?? 0) > 0 ? Tokens.fg : Tokens.mute
                            size: 10
                        }

                        HoverHandler {
                            id: wsHov
                        }

                        MouseArea {
                            anchors.fill: parent
                            preventStealing: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Compositor.switchWorkspace(wsBtn.modelData.switchTarget ?? wsBtn.modelData.name, root.monitor?.name ?? "")
                        }
                    }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: 22
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    visible: Recorder.recording
                    width: recRow.implicitWidth + 12
                    height: 22
                    color: Tokens.alpha(Tokens.warn, 0.16)
                    border.width: 1
                    border.color: Tokens.warn

                    Row {
                        id: recRow

                        anchors.centerIn: parent
                        spacing: 5

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            radius: 3
                            color: Tokens.warn
                        }
                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Recorder.formatted
                            color: Tokens.warn
                            size: 10
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: Recorder.stop()
                    }
                }

                Rectangle {
                    visible: FocusTimer.totalSecs > 0
                    width: focRow.implicitWidth + 12
                    height: 22
                    color: FocusTimer.running ? Tokens.alpha(Tokens.accent, 0.16) : "transparent"
                    border.width: 1
                    border.color: FocusTimer.running ? Tokens.accent : Tokens.line2

                    Row {
                        id: focRow

                        anchors.centerIn: parent
                        spacing: 4

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: FocusTimer.running ? "timer" : "pause"
                            font.pixelSize: 12
                            color: FocusTimer.running ? Tokens.accent : Tokens.mute
                        }
                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            text: FocusTimer.formatted
                            color: FocusTimer.running ? Tokens.accent : Tokens.mute
                            size: 10
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton)
                                FocusTimer.stop();
                            else
                                FocusTimer.togglePause();
                        }
                    }
                }

                Rectangle {
                    visible: KeyboardLayout.shortName !== ""
                    width: kbLbl.implicitWidth + 12
                    height: 22
                    color: kbHov.hovered ? Tokens.surface2 : "transparent"
                    border.width: 1
                    border.color: Tokens.line2

                    Lbl {
                        id: kbLbl

                        anchors.centerIn: parent
                        text: KeyboardLayout.shortName
                        size: 10
                    }

                    HoverHandler {
                        id: kbHov
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: KeyboardLayout.switchNext()
                    }
                }
            }

            Rectangle {
                anchors.bottom: parent.bottom
                x: 22
                width: parent.width - 44
                height: 1
                color: Tokens.line
            }
        }

        Section {
            no: "01"
            title: Tokens.bi("STATUS", "狀態")
            opacity: root.fade(2)
        }

        RailRow {
            id: netRow

            popout: "network"
            shown: Config.bar.railStatus.includes("network")
            icon: Net.wiredConnected ? "lan" : Net.activeWifi ? "wifi" : "wifi_off"
            key: "NETWORK"
            zh: "網路"
            value: Net.wiredConnected ? "WIRED · ONLINE" : Net.activeWifi ? `${Net.activeWifi.name} · ${Math.round(Net.activeWifi.signalStrength * 100)}%` : "OFFLINE"
            opacity: root.fade(3)
            onClicked: m => {
                if (m.button === Qt.RightButton) {
                    const tray = root.networkTrayItem();
                    if (tray) {
                        if (tray.hasMenu) {
                            ShellState.activeEntry = netRow;
                            root.itemClicked("tray:" + tray.id, netRow.mapToItem(root, 0, netRow.height / 2).y);
                        } else {
                            tray.activate();
                        }
                    }
                }
            }
        }
        RailRow {
            popout: "bluetooth"
            shown: Config.bar.railStatus.includes("bluetooth") && Bluetooth.defaultAdapter !== null
            icon: root.btConnected.length ? "bluetooth_connected" : "bluetooth"
            key: "BLUETOOTH"
            zh: "藍牙"
            value: !(Bluetooth.defaultAdapter?.enabled ?? false) ? "OFF" : root.btConnected.length ? `${root.p2(root.btConnected.length)} CONNECTED` : "ON"
            opacity: root.fade(4)
        }
        RailRow {
            popout: "audio"
            shown: Config.bar.railStatus.includes("audio")
            icon: Audio.muted ? "volume_off" : "volume_up"
            key: "AUDIO"
            zh: "音訊"
            value: Audio.muted ? "MUTED" : String(Math.round(Audio.volume * 100)).padStart(3, "0")
            opacity: root.fade(5)
        }
        RailRow {
            popout: "display"
            shown: Config.bar.railStatus.includes("display")
            icon: "brightness_6"
            key: "DISPLAY"
            zh: "顯示"
            value: {
                const name = Brightness.focusedName();
                const v = Brightness.valueFor(name);
                if (v >= 0)
                    return String(Math.round(v * 100)).padStart(3, "0") + (NightLight.enabled ? " · WARM" : "");
                return NightLight.enabled ? `${NightLight.temp}K` : "AUTO";
            }
            opacity: root.fade(5)
        }
        RailRow {
            popout: "airdrop"
            shown: Config.transfer.provider === "airdrop" && AirDrop.available
            icon: "cell_tower"
            key: "AIRDROP"
            zh: "投送"
            value: !AirDrop.enabled ? "OFF" : AirDrop.pending.length ? `${AirDrop.pending.length} PENDING` : AirDrop.receiving ? "VISIBLE" : "HIDDEN"
            opacity: root.fade(6)
        }
        RailRow {
            popout: "notifications"
            shown: Config.bar.railStatus.includes("notify")
            icon: Notifs.dnd ? "notifications_off" : Notifs.unread > 0 ? "notifications_active" : "notifications"
            key: "NOTIFY"
            zh: "通知"
            value: Notifs.dnd ? "DND" : Notifs.unread ? `${root.p2(Notifs.unread)} NEW` : Notifs.list.length ? `${root.p2(Notifs.list.length)} LOG` : "CLEAR"
            opacity: root.fade(7)
            onClicked: m => {
                if (m.button === Qt.RightButton)
                    ShellState.toggle("dnd");
            }

            Rectangle {
                visible: !Notifs.dnd && Notifs.unread > 0
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                width: 5
                height: 16
                color: Tokens.accent
            }
        }
        RailRow {
            popout: "calendar"
            shown: Config.bar.railStatus.includes("agenda")
            icon: "event"
            key: "AGENDA"
            zh: "行程"
            value: root.next ? `${Config.formatTime(root.next.s)} ${root.next.title}` : "FREE"
            opacity: root.fade(8)
        }
        RailRow {
            popout: "media"
            shown: Config.bar.railStatus.includes("player")
            icon: "graphic_eq"
            key: "PLAYER"
            zh: "播放"
            value: Players.active ? `${Players.active.isPlaying ? "▶" : "Ⅱ"} ${Players.active.trackTitle || Players.active.identity}` : "IDLE"
            opacity: root.fade(9)
        }
        RailRow {
            shown: Config.bar.railStatus.includes("battery") && Battery.laptop
            icon: Battery.device?.state === 1 ? "battery_charging_full" : "battery_5_bar"
            key: "BATTERY"
            zh: "電池"
            value: `${Battery.percent}%`
            opacity: root.fade(9)
            onClicked: Requests.openDashboard(root.monitor?.name ?? "")
        }

        Section {
            no: "02"
            title: Tokens.bi("SYSTEM", "系統")
            opacity: root.fade(10)
        }

        RailRow {
            id: resRow

            popout: "resources"
            shown: Config.bar.showResources
            height: 88
            opacity: root.fade(11)

            Column {
                x: 22
                width: parent.width - 44
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Repeater {
                    model: [["CPU", Resources.cpu], ["GPU", Resources.gpu?.util ?? 0], ["MEM", Resources.memRatio]]

                    Item {
                        required property var modelData

                        width: parent.width
                        height: 18

                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.modelData[0]
                            color: resRow.fgDim
                        }
                        Row {
                            id: resSegs

                            readonly property int segCount: Math.max(8, Math.floor((parent.width - 44 - 44 + 2) / 8))

                            x: 44
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Repeater {
                                model: resSegs.segCount

                                Rectangle {
                                    required property int index
                                    readonly property int k: Math.round(parent.parent.modelData[1] * resSegs.segCount)
                                    readonly property bool lit: resRow.lit

                                    width: 6
                                    height: 8
                                    color: index < k ? (index === k - 1 ? Tokens.accent : (lit ? Tokens.invFg : Tokens.fg)) : (lit ? Tokens.alpha(Tokens.invFg, 0.2) : Tokens.line2)
                                }
                            }
                        }
                        Lbl {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: `${Math.round(parent.modelData[1] * 100)}%`
                            color: resRow.fg
                        }
                    }
                }
            }
        }

        // Tray: one row per item
        Repeater {
            model: SystemTray.items

            RailRow {
                id: trayRow

                required property SystemTrayItem modelData

                shown: Config.bar.showTray && !root.isNetworkTray(modelData)
                popout: modelData.hasMenu ? "tray:" + modelData.id : ""
                pinOnClick: false
                height: 38
                indent: 30
                key: (modelData.tooltipTitle || modelData.title || modelData.id).toUpperCase()
                opacity: root.fade(12)
                onClicked: m => {
                    if (m.button === Qt.LeftButton)
                        modelData.activate();
                    else if (m.button === Qt.MiddleButton)
                        modelData.secondaryActivate();
                    else
                        trayRow.pin();
                }

                IconImage {
                    x: 22
                    anchors.verticalCenter: parent.verticalCenter
                    implicitSize: 18
                    source: trayRow.modelData.icon
                }
            }
        }
        }
    }

    // Vertical identity line
    Lbl {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: foot.top
        anchors.bottomMargin: 24 + (implicitWidth - implicitHeight) / 2
        visible: foot.y - (colScroll.y + Math.min(colScroll.height, column.height)) > implicitWidth + 60
        rotation: -90
        transformOrigin: Item.Center
        text: `DISPLAY ${root.p2(Array.from(Quickshell.screens).findIndex(s => s.name === root.monitor?.name) + 1)} · ${root.monitor?.name ?? ""} · ${Sys.host.toUpperCase()}`
        opacity: root.fade(13)
    }

    Column {
        id: foot

        readonly property var allButtons: [
            { id: "launch", icon: "apps", label: "LAUNCH", popout: "", action: btn => Launcher.toggle(root.monitor?.name ?? "") },
            { id: "deck", icon: "view_quilt", label: "DECK", popout: "", action: btn => Requests.toggleDeck(root.monitor?.name ?? "") },
            { id: "dash", icon: "dashboard", label: "DASH", popout: "", action: btn => Requests.toggleDashboard(root.monitor?.name ?? "") },
            { id: "clip", icon: "content_paste", label: "CLIP", popout: "clipboard", action: btn => {
                ShellState.activeEntry = btn;
                root.itemClicked("clipboard", btn.mapToItem(root, 0, btn.height / 2).y);
            } },
            { id: "shot", icon: "screenshot_region", label: "SHOT", popout: "", action: btn => Picker.start("save") },
            { id: "send", icon: "cell_tower", label: Config.transfer.provider === "localsend" ? "SEND" : "SHARE", popout: Config.transfer.provider === "localsend" ? "" : "airdrop", action: btn => {
                if (Config.transfer.provider === "localsend") {
                    LocalSend.toggle(root.monitor?.name ?? "");
                } else {
                    ShellState.activeEntry = btn;
                    root.itemClicked("airdrop", btn.mapToItem(root, 0, btn.height / 2).y);
                }
            } },
            { id: "summon", icon: "bolt", label: "SUMMON", popout: "", action: btn => Summon.toggle(true) },
            { id: "rec", icon: Recorder.recording ? "stop_circle" : "videocam", label: Recorder.recording ? "STOP" : "REC", popout: "", action: btn => Recorder.toggle() },
            { id: "keys", icon: "keyboard", label: "KEYS", popout: "", action: btn => Quickshell.execDetached([Quickshell.shellDir + "/bin/i-shell", "ipc", "call", "cheatsheet", "toggle"]) }
        ]
        readonly property var activeButtons: allButtons.filter(b => Config.bar.railButtons.includes(b.id))

        visible: activeButtons.length > 0
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        width: parent.width - 1
        spacing: 6
        opacity: root.fade(13)

        Grid {
            x: 22
            columns: 2
            spacing: 6

            Repeater {
                model: foot.activeButtons

                Rectangle {
                    id: footBtn

                    required property var modelData
                    readonly property string popout: modelData.popout ?? ""
                    readonly property bool active: popout !== "" && root.activePopout === popout

                    width: Math.max(60, (foot.width - 44 - 6) / 2)
                    height: 44
                    color: active || tap.containsPress || hov.hovered ? Tokens.inv : "transparent"
                    border.width: 1
                    border.color: active ? Tokens.inv : Tokens.line2

                    Rectangle {
                        visible: footBtn.active
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: 16
                        color: Tokens.accent
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 8

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: footBtn.modelData.icon
                            color: footBtn.active || tap.containsPress || hov.hovered ? Tokens.invFg : Tokens.fg
                            font.pixelSize: 17
                        }
                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            text: footBtn.modelData.label
                            color: footBtn.active || tap.containsPress || hov.hovered ? Tokens.invFg : Tokens.fg
                            size: 10
                        }
                    }

                    HoverHandler {
                        id: hov
                    }
                    MouseArea {
                        id: tap

                        anchors.fill: parent
                        onClicked: footBtn.modelData.action(footBtn)
                    }
                }
            }
        }

        RailRow {
            icon: "settings"
            key: "SETTINGS"
            zh: "設定"
            pinOnClick: false
            onClicked: Requests.toggleSettings(root.monitor?.name ?? "")
        }

        RailRow {
            popout: "power"
            icon: "tune"
            key: "CONTROLS"
            zh: "控制"
            value: `UP ${Sys.uptime}`
        }
    }

    component Section: Item {
        property string no
        property string title

        width: parent?.width ?? 0
        height: 32

        Lbl {
            id: noLbl

            x: 22
            anchors.verticalCenter: parent.verticalCenter
            text: parent.no
            size: 9
        }
        Lbl {
            id: titleLbl

            anchors.left: noLbl.right
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: parent.title
        }
        Rectangle {
            anchors.left: titleLbl.right
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 22
            anchors.verticalCenter: parent.verticalCenter
            height: 1
            color: Tokens.line2
        }
    }
}
