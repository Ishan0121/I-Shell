import QtQuick
import "../../config"
import "../../services"
import "../../ui"

// The east station: sections on the left above the desktop, the page on the
// right. Only the open page exists, so a page's scans and timers stop as
// soon as another one is picked.
Item {
    id: root

    property real k: 1
    property int sel: 0
    property string searchQuery: ""
    property int searchSel: 0
    property string pendingSub: ""
    property bool confirmReset: false
    signal closeRequested()
    signal focusNavRequested()

    onSearchQueryChanged: searchSel = 0

    Timer {
        id: resetConfirmTimer

        interval: 3000
        onTriggered: root.confirmReset = false
    }

    function triggerPageReset(): void {
        const pageId = root.sections[root.sel][0];
        if (!confirmReset) {
            confirmReset = true;
            resetConfirmTimer.restart();
            return;
        }
        confirmReset = false;
        resetConfirmTimer.stop();
        if (pageId === "wallhaven") {
            Wallhaven.catGeneral = true;
            Wallhaven.catAnime = true;
            Wallhaven.catPeople = true;
            Wallhaven.purSfw = true;
            Wallhaven.purSketchy = false;
            Wallhaven.purNsfw = false;
            Wallhaven.sorting = "toplist";
            Wallhaven.order = "desc";
            Wallhaven.topRange = "1M";
            Wallhaven.atleast = "1920x1080";
            Wallhaven.ratios = "";
            Wallhaven.colors = "";
            Wallhaven.search(Wallhaven.query, 1);
        } else {
            Config.resetPage(pageId);
        }
    }

    readonly property var searchIndex: [
        { label: "Night Light & Temperature", section: "display", sub: "OUTPUT CONTROL", kw: "night light blue filter warmth" },
        { label: "HDR & Monitor Scaling", section: "display", sub: "OUTPUT CONTROL", kw: "hdr display monitor resolution scale" },
        { label: "Brightness & External DDC", section: "display", sub: "OUTPUT CONTROL", kw: "brightness backlight ddc external" },
        { label: "OSD Size & Target Display", section: "hud", sub: "OSD", kw: "osd overlay display active minimal normal large" },
        { label: "Output Sink & Volume Overdrive", section: "audio", sub: "OUTPUT", kw: "volume audio speaker sink mic overdrive" },
        { label: "Cava Spectrum Visualizer", section: "audio", sub: "MIXER", kw: "cava spectrum visualizer audio" },
        { label: "Wi-Fi Networks & Radar", section: "network", sub: "", kw: "wifi network wireless ssid radar" },
        { label: "VPN & Ethernet", section: "network", sub: "", kw: "vpn ethernet wireguard" },
        { label: "Nearby Share (LocalSend / AirDrop)", section: "network", sub: "", kw: "localsend airdrop transfer share connectivity" },
        { label: "Bluetooth Devices & Pairing", section: "bluetooth", sub: "", kw: "bluetooth pair headphones audio" },
        { label: "Paper / Ink Mode & Accent", section: "appearance", sub: "MODE", kw: "theme mode paper ink dark light accent color" },
        { label: "Typography & Motion", section: "appearance", sub: "TYPE", kw: "font typography motion animation blur" },
        { label: "Wallpaper Folder & Library", section: "appearance", sub: "WALLPAPER LIBRARY", kw: "wallpaper background folder directory" },
        { label: "Wallhaven Online Browser", section: "wallhaven", sub: "SEARCH & QUERY", kw: "wallhaven online sfw nsfw sketchy categories sorting resolution" },
        { label: "Desktop Widgets", section: "appearance", sub: "DESKTOP WIDGETS", kw: "desktop widgets clock weather media stats visualizer" },
        { label: "Notification Position, Width & Timeout", section: "notifications", sub: "LAYOUT", kw: "notification popup position width timeout history target display" },
        { label: "Notification Rules & Sounds", section: "notifications", sub: "FILTER RULES", kw: "notification rules mute hide block sound volume" },
        { label: "Rail Edge, Auto-hide & Content", section: "bar", sub: "RAIL", kw: "bar rail edge pin autohide content buttons rows" },
        { label: "12-Hour / 24-Hour Clock & Launcher", section: "bar", sub: "CLOCK & LAUNCHER", kw: "12 hour 24 hour time clock am pm launcher fuzzy" },
        { label: "Corner HUD, Fade & Auto-hide", section: "hud", sub: "CORNER HUD", kw: "hud corner minimal gauge fade hover peek opacity" },
        { label: "Edge Ruler, Micro Notch & Hairline", section: "hud", sub: "EDGE RULER", kw: "ruler battery ticks binary bcd notch hairline meter" },
        { label: "Power Profile & Keep Awake", section: "power", sub: "PROFILE", kw: "power profile performance balanced saver awake idle joystick gamepad" },
        { label: "Idle Lock & Suspend Timeouts", section: "lock", sub: "AUTO-LOCK & IDLE", kw: "idle lock sleep suspend timeout pam" },
        { label: "Calendar, Google iCal & Reminders", section: "services", sub: "CALENDAR & SYNC", kw: "calendar google ics birthday holiday notifications reminder" },
        { label: "Telemetry & Synced Lyrics", section: "services", sub: "MEDIA & TELEMETRY", kw: "telemetry interval lyrics lrclib" },
        { label: "Launcher Prefixes & Keybinds", section: "system", sub: "SHELL", kw: "launcher prefix search voxtype kgrid hyprland" },
        { label: "Quickshell Logs & Warnings", section: "logs", sub: "QUICKSHELL LOGS", kw: "logs warnings info error debug console output" }
    ]

    readonly property var searchMatches: {
        const q = searchQuery.trim().toLowerCase();
        if (!q)
            return [];
        return searchIndex.filter(item => item.label.toLowerCase().includes(q) || item.kw.includes(q) || item.section.includes(q)).slice(0, 8);
    }

    function selectSection(name: string): void {
        if (!name)
            return;
        const idx = sections.findIndex(s => s[0] === name.toLowerCase());
        if (idx >= 0)
            sel = idx;
    }

    function _findSubItem(item: Item, target: string): Item {
        if (!item)
            return null;
        if (typeof item.en === "string" && item.en.toUpperCase().includes(target))
            return item;
        for (let i = 0; i < item.children.length; i++) {
            const found = _findSubItem(item.children[i], target);
            if (found)
                return found;
        }
        return null;
    }

    function scrollToPendingSub(): void {
        const sub = pendingSub.trim().toUpperCase();
        pendingSub = "";
        if (!sub || !body.item || pageScroll.fixedPage)
            return;
        const target = _findSubItem(body.item, sub);
        if (!target)
            return;
        const yInPage = target.mapToItem(body.item, 0, 0).y;
        const maxY = Math.max(0, pageScroll.contentHeight - pageScroll.height);
        pageScroll.contentY = Math.min(maxY, Math.max(0, yInPage - 16));
    }

    function jumpToMatch(entry): void {
        if (!entry)
            return;
        const targetIdx = sections.findIndex(s => s[0] === entry.section.toLowerCase());
        pendingSub = entry.sub || "";
        searchQuery = "";
        settingsSearchInput.focus = false;
        focusNavRequested();
        if (targetIdx >= 0 && targetIdx !== sel)
            sel = targetIdx;
        else
            Qt.callLater(scrollToPendingSub);
    }

    Component.onCompleted: selectSection(Requests.settingsSection)

    Connections {
        target: Requests

        function onSettingsSectionChanged(): void {
            root.selectSection(Requests.settingsSection);
        }
    }

    readonly property var sections: [
        ["display", "monitor", "DISPLAY", "顯示"],
        ["audio", "graphic_eq", "AUDIO", "音訊"],
        ["network", "lan", "NETWORK", "網路"],
        ["bluetooth", "bluetooth", "BLUETOOTH", "藍牙"],
        ["appearance", "palette", "APPEARANCE", "外觀"],
        ["wallhaven", "wallpaper", "WALLHAVEN", "桌布"],
        ["notifications", "notifications", "NOTIFICATIONS", "通知"],
        ["bar", "view_sidebar", "BAR", "側欄"],
        ["hud", "speed", "HUD & OSD", "螢幕資訊"],
        ["power", "bolt", "POWER", "電源"],
        ["lock", "lock", "LOCK SCREEN", "鎖定畫面"],
        ["services", "hub", "SERVICES", "服務"],
        ["system", "memory", "SYSTEM", "系統"],
        ["logs", "terminal", "LOGS", "日誌"]
    ]
    readonly property real navW: Math.round(Math.min(360, Math.max(260, width * 0.22)))
    readonly property real px: 48 + navW + 48
    readonly property real pw: Math.max(0, width - px - 48)

    function p2(n: int): string {
        return String(n).padStart(2, "0");
    }

    function key(e): bool {
        if (settingsSearchInput.activeFocus) {
            if (e.key === Qt.Key_Escape && searchQuery !== "") {
                searchQuery = "";
                return true;
            }
            if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && searchMatches.length > 0) {
                selectSection(searchMatches[0].section);
                searchQuery = "";
                settingsSearchInput.focus = false;
                return true;
            }
            return false;
        }
        if (e.key === Qt.Key_Slash) {
            settingsSearchInput.forceActiveFocus();
            return true;
        }
        if (e.key === Qt.Key_Down || (e.key === Qt.Key_Tab && !(e.modifiers & Qt.ShiftModifier))) {
            sel = (sel + 1) % sections.length;
            return true;
        }
        if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) {
            sel = (sel + sections.length - 1) % sections.length;
            return true;
        }
        if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) {
            sel = e.key - Qt.Key_1;
            return true;
        }
        return false;
    }

    opacity: k
    visible: k > 0
    onSelChanged: {
        confirmReset = false;
        secTitle.play();
        if (root.searchQuery.trim() === "" && navSectionsRep.count > sel) {
            const item = navSectionsRep.itemAt(sel);
            if (item) {
                const topY = item.mapToItem(navCol, 0, 0).y;
                const botY = topY + item.height;
                if (topY < navScroll.contentY)
                    navScroll.contentY = Math.max(0, topY);
                else if (botY > navScroll.contentY + navScroll.height)
                    navScroll.contentY = Math.min(Math.max(0, navScroll.contentHeight - navScroll.height), botY - navScroll.height);
            }
        }
    }

    // ── the sections ──
    Flickable {
        id: navScroll

        x: 48 - 60 * (1 - root.k)
        y: 48
        width: root.navW
        height: Math.max(160, root.height - 48 - Math.round(root.height * 0.2) - 96)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: navCol.implicitHeight

        Column {
            id: navCol

            width: navScroll.width

        Item {
            width: parent.width
            height: 44

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                Tag {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "SETTINGS"
                }
                Txt {
                    visible: Tokens.zh
                    anchors.verticalCenter: parent.verticalCenter
                    text: "設定"
                    color: Tokens.mute
                    font.family: Tokens.cjk
                    font.pixelSize: 11
                }
                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${root.p2(root.sections.length)} SECTIONS`
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Tokens.line3

                Rectangle {
                    y: -1
                    width: 160
                    height: 3
                    color: Tokens.fg
                }
            }
        }
        Item {
            width: 1
            height: 14
        }

        // Settings quick search
        Rectangle {
            width: root.navW
            height: 36
            color: Tokens.surface2
            border.width: 1
            border.color: settingsSearchInput.activeFocus ? Tokens.accent : Tokens.line2

            Row {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "search"
                    font.pixelSize: 16
                    color: settingsSearchInput.activeFocus ? Tokens.accent : Tokens.mute
                }

                TextInput {
                    id: settingsSearchInput

                    width: parent.width - 28
                    height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    color: Tokens.fg
                    font.family: Tokens.mono
                    font.pixelSize: 11
                    text: root.searchQuery
                    onTextChanged: root.searchQuery = text
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Escape) {
                            if (root.searchQuery !== "") {
                                root.searchQuery = "";
                            } else {
                                settingsSearchInput.focus = false;
                                root.focusNavRequested();
                            }
                            e.accepted = true;
                        } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                            if (root.searchMatches.length > 0) {
                                const idx = Math.min(root.searchSel, root.searchMatches.length - 1);
                                root.jumpToMatch(root.searchMatches[idx]);
                            }
                            e.accepted = true;
                        } else if (e.key === Qt.Key_Down) {
                            if (root.searchMatches.length > 0)
                                root.searchSel = (root.searchSel + 1) % root.searchMatches.length;
                            e.accepted = true;
                        } else if (e.key === Qt.Key_Up) {
                            if (root.searchMatches.length > 0)
                                root.searchSel = (root.searchSel - 1 + root.searchMatches.length) % root.searchMatches.length;
                            e.accepted = true;
                        }
                    }

                    Lbl {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !settingsSearchInput.text
                        text: "/ SEARCH SETTINGS..."
                        color: Tokens.mute
                        size: 10
                    }
                }
            }
        }

        Item {
            width: 1
            height: 14
        }

        // Search results (shown when typing)
        Repeater {
            model: root.searchMatches

            Rectangle {
                id: srow

                required property var modelData
                required property int index
                readonly property bool cur: index === root.searchSel

                width: root.navW
                height: 46
                color: cur || srowHov.hovered ? Tokens.surface2 : "transparent"

                Rectangle {
                    visible: srow.cur
                    width: 4
                    height: parent.height
                    color: Tokens.accent
                }

                Column {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 24
                    spacing: 2

                    Txt {
                        width: parent.width
                        elide: Text.ElideRight
                        text: srow.modelData.label
                        color: Tokens.fg
                        font.family: Tokens.body
                        font.pixelSize: 12
                    }

                    Lbl {
                        text: srow.modelData.section.toUpperCase()
                        color: Tokens.accent
                        size: 9
                    }
                }

                HoverHandler { id: srowHov }

                MouseArea {
                    anchors.fill: parent
                    preventStealing: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.jumpToMatch(srow.modelData)
                }
            }
        }

        Item {
            visible: root.searchQuery.trim() !== "" && root.searchMatches.length === 0
            width: root.navW
            height: 46

            Lbl {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "NO MATCHES"
                color: Tokens.mute
                size: 10
            }
        }

        Repeater {
            id: navSectionsRep

            model: root.searchQuery.trim() === "" ? root.sections : []

            Rectangle {
                id: row

                required property var modelData
                required property int index
                readonly property bool cur: index === root.sel

                width: root.navW
                height: 64
                color: cur ? Tokens.inv : rowHov.hovered ? Tokens.surface2 : "transparent"

                Rectangle {
                    visible: row.cur
                    width: 6
                    height: parent.height
                    color: Tokens.accent
                }
                Lbl {
                    x: 22
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.p2(row.index + 1)
                    color: row.cur ? Tokens.invMute : Tokens.mute
                }
                Icon {
                    x: 62
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData[1]
                    color: row.cur ? Tokens.invFg : Tokens.fg
                    font.pixelSize: 22
                }
                Txt {
                    x: 104
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, parent.width - 104 - (Tokens.zh ? 84 : 44))
                    elide: Text.ElideRight
                    text: row.modelData[2]
                    color: row.cur ? Tokens.invFg : Tokens.fg
                    font.family: Tokens.display
                    font.weight: Tokens.bold
                    font.pixelSize: 19
                    font.letterSpacing: 1.5
                }
                Txt {
                    visible: Tokens.zh
                    anchors.right: parent.right
                    anchors.rightMargin: 50
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData[3]
                    color: row.cur ? Tokens.invMute : Tokens.mute
                    font.family: Tokens.cjk
                    font.pixelSize: 12
                }
                Icon {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: "chevron_right"
                    color: row.cur ? Tokens.accent : Tokens.line3
                    font.pixelSize: 20
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tokens.line
                }
                HoverHandler {
                    id: rowHov
                }
                MouseArea {
                    anchors.fill: parent
                    preventStealing: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.sel = row.index
                }
            }
        }

        Item {
            width: 1
            height: 30
        }
        Lbl {
            text: "↑↓ SECTION · 1–9 JUMP · ESC CLOSE"
        }
        Lbl {
            topPadding: 8
            text: "CONFIG.JSON · WRITTEN ON CHANGE"
        }
        }
    }

    // ── the page ──
    Item {
        id: page

        x: root.px + 60 * (1 - root.k)
        y: 48
        width: root.pw
        height: root.height - 96

        Item {
            width: parent.width
            height: 44

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14

                Lbl {
                    anchors.baseline: secTitle.baseline
                    text: root.p2(root.sel + 1)
                }
                Decode {
                    id: secTitle

                    target: root.sections[root.sel][2]
                    font.family: Tokens.display
                    font.weight: Tokens.heavy
                    font.pixelSize: 30
                    font.letterSpacing: 2
                }
                Txt {
                    visible: Tokens.zh
                    anchors.baseline: secTitle.baseline
                    text: root.sections[root.sel][3]
                    color: Tokens.mute
                    font.family: Tokens.cjk
                    font.pixelSize: 13
                }
            }
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Btn {
                    visible: Config.canResetPage(root.sections[root.sel][0]) || root.sections[root.sel][0] === "wallhaven"
                    text: root.confirmReset ? "CONFIRM RESET?" : "RESET PAGE"
                    icon: "restart_alt"
                    fg: root.confirmReset ? Tokens.warn : Tokens.fg2
                    line: root.confirmReset ? Tokens.warn : Tokens.line2
                    onClicked: root.triggerPageReset()
                }
                Btn {
                    text: "ESC · CLOSE"
                    icon: "close"
                    onClicked: root.closeRequested()
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Tokens.line3
            }
        }

        Flickable {
            id: pageScroll

            readonly property bool fixedPage: root.sections[root.sel][0] === "network" || root.sections[root.sel][0] === "bluetooth" || root.sections[root.sel][0] === "logs"
            readonly property real pageContentH: {
                if (!body.item || fixedPage)
                    return height;
                let maxB = 0;
                for (let i = 0; i < body.item.children.length; i++) {
                    const c = body.item.children[i];
                    if (c && c.visible)
                        maxB = Math.max(maxB, c.y + Math.max(c.implicitHeight, c.height));
                }
                return Math.max(height, maxB + 48);
            }

            y: 76
            width: parent.width
            height: parent.height - y
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: pageContentH

            Loader {
                id: body

                width: Math.max(0, pageScroll.width - 14)
                height: pageScroll.height
                source: `settings/${root.sections[root.sel][0].replace(/^./, c => c.toUpperCase())}Page.qml`
                onLoaded: {
                    pageScroll.contentY = 0;
                    wipe.play();
                    Qt.callLater(root.scrollToPendingSub);
                }
            }

            Rectangle {
                visible: pageScroll.contentHeight > pageScroll.height + 4
                anchors.right: parent.right
                y: pageScroll.visibleArea.yPosition * pageScroll.height
                width: 3
                height: Math.max(24, pageScroll.visibleArea.heightRatio * pageScroll.height)
                color: Tokens.line3
            }
        }

        // a page is written in by a bar running down it, the accent on its
        // leading edge: the page above the bar, the ground below
        Item {
            id: wipe

            property real done: 1
            readonly property real front: done * (height + bar.height)

            y: 76
            width: parent.width
            height: parent.height - y
            clip: true
            visible: done < 1

            function play() {
                run.restart();
            }

            Rectangle {
                y: wipe.front
                width: parent.width
                height: Math.max(0, wipe.height - wipe.front)
                color: Tokens.bg
            }
            Rectangle {
                id: bar

                y: wipe.front - height
                width: parent.width
                height: 22
                color: Tokens.inv

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 2
                    color: Tokens.accent
                }
            }

            NumberAnimation {
                id: run

                target: wipe
                property: "done"
                from: 0
                to: 1
                duration: Tokens.ms(480)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.sweep
            }
        }
    }
}
