pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "../../config"
import "../../services"
import "../../ui"

// Architectural Strip Window Overview in I-Shell's Swiss/industrial lab design language.
// Super+Tab opens and cycles through all open windows; releasing Super (or pressing Enter) focuses.
Scope {
    id: root

    property bool open: false
    property bool mounted: false
    property bool superTabActive: false
    property string targetScreen: ""
    property int currentIndex: 0
    readonly property string thumbDir: `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/i-shell/thumbs`
    readonly property string captureBin: Quickshell.shellPath("scripts/toplevel-capture")
    property bool nativeCaptureSupported: true
    property var thumbVersions: ({})
    property var thumbMeta: ({})

    readonly property var windows: {
        const wls = Array.from(ToplevelManager.toplevels.values);
        const list = [];
        const used = new Set();

        for (const t of (Compositor.toplevels ?? [])) {
            if (!t || t.minimized)
                continue;
            const wl = t.wayland ?? wls.find(w => !used.has(w) && w.title === t.title && w.appId === t.appId) ?? null;
            if (wl)
                used.add(wl);
            list.push({
                id: String(t.address || t.id || ""),
                appId: t.appId || t.class || wl?.appId || "",
                title: t.title || wl?.title || t.appId || "Window",
                active: !!t.focused || !!t.activated || !!(wl?.activated),
                wayland: wl,
                x: t.x ?? 0,
                y: t.y ?? 0,
                width: t.width ?? 0,
                height: t.height ?? 0,
                onActiveWorkspace: t.onActiveWorkspace ?? true,
                wsName: t.workspace?.name ?? "",
                output: t.output || t.monitor?.name || ""
            });
        }

        for (const w of wls) {
            if (used.has(w))
                continue;
            list.push({
                id: "",
                appId: w.appId || "",
                title: w.title || w.appId || "Window",
                active: !!w.activated,
                wayland: w,
                width: 0,
                height: 0,
                wsName: "",
                output: ""
            });
        }
        return list;
    }

    function p2(n: int): string {
        return String(n).padStart(2, "0");
    }

    function safeIcon(appId: string, entry): string {
        const raw = String(entry?.icon ?? appId ?? "");
        if (raw) {
            const p = Quickshell.iconPath(raw, true);
            if (p)
                return p;
            if (raw.startsWith("chrome-") || String(appId || "").startsWith("chrome-")) {
                const c = Quickshell.iconPath("google-chrome", true) || Quickshell.iconPath("web-browser", true);
                if (c)
                    return c;
            }
        }
        return Quickshell.iconPath("application-x-executable", true) || "";
    }

    function clampIndex(): void {
        if (windows.length === 0) {
            currentIndex = 0;
            return;
        }
        if (currentIndex >= windows.length)
            currentIndex = windows.length - 1;
        else if (currentIndex < 0)
            currentIndex = 0;
    }

    function move(delta: int): void {
        const n = windows.length;
        if (n === 0)
            return;
        currentIndex = (currentIndex + delta + n) % n;
    }

    function activateCurrent(): void {
        const item = windows[currentIndex];
        close();
        if (!item)
            return;
        if (item.wayland)
            item.wayland.activate();
        if (item.id && !item.id.startsWith("win-"))
            Compositor.focusWindow(item.id);
    }

    function closeItem(item): void {
        if (!item)
            return;
        if (item.wayland)
            item.wayland.close();
        else if (item.id)
            Compositor.closeWindow(item.id);
    }

    function runCapture(extraArgs): void {
        if (!Config.appearance.windows || Compositor.isHyprland || !nativeCaptureSupported)
            return;
        const args = [captureBin, "--out", thumbDir, "--max-width", "720", "--quality", "88"].concat(extraArgs);
        const p = thumbProc.createObject(root, { command: args });
        p.running = true;
    }

    function resolveThumbId(item): string {
        if (!item)
            return "";
        const wid = String(item.id || "");
        if (wid && (thumbVersions[wid] ?? 0) > 0)
            return wid;
        const app = String(item.appId || "");
        const ttl = String(item.title || "");
        let appFallback = "";
        for (const k in thumbMeta) {
            if (!((thumbVersions[k] ?? 0) > 0))
                continue;
            const m = thumbMeta[k];
            if (!m)
                continue;
            if (m.appId === app && m.title === ttl)
                return k;
            if (!appFallback && m.appId === app)
                appFallback = k;
        }
        return appFallback;
    }

    function captureWindow(t): void {
        if (!t)
            return;
        const wid = String(t.address || t.id || "");
        if (!wid || wid.startsWith("win-"))
            return;
        runCapture(["--id", wid]);
    }

    function captureMissing(): void {
        runCapture(["--missing"]);
    }

    function cycle(delta = 1): void {
        if (!open) {
            mounted = true;
            captureMissing();
            if (Compositor.activeToplevel)
                captureWindow(Compositor.activeToplevel);
            targetScreen = Compositor.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
            Compositor.refreshOutputs();
            Compositor.refreshWorkspaces();
            Compositor.refreshWindows();
            const activeIdx = windows.findIndex(w => w.active);
            const start = activeIdx >= 0 ? activeIdx : 0;
            currentIndex = windows.length > 1 ? (start + delta + windows.length) % windows.length : start;
            superTabActive = true;
            open = true;
            return;
        }
        superTabActive = true;
        move(delta);
    }

    function toggle(screenName = ""): void {
        if (open) {
            close();
        } else {
            mounted = true;
            captureMissing();
            if (Compositor.activeToplevel)
                captureWindow(Compositor.activeToplevel);
            targetScreen = screenName || (Compositor.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "");
            Compositor.refreshOutputs();
            Compositor.refreshWorkspaces();
            Compositor.refreshWindows();
            const activeIdx = windows.findIndex(w => w.active);
            currentIndex = activeIdx >= 0 ? activeIdx : 0;
            superTabActive = false;
            open = true;
        }
    }

    function close(): void {
        open = false;
        superTabActive = false;
    }

    onWindowsChanged: clampIndex()

    IpcHandler {
        target: "overview"

        function cycle(): void {
            root.cycle(1);
        }

        function toggle(): void {
            root.toggle();
        }

        function open(): void {
            if (!root.open)
                root.toggle();
        }

        function close(): void {
            root.close();
        }
    }

    Component {
        id: thumbProc

        Process {
            id: p

            stdout: SplitParser {
                onRead: line => {
                    const s = line.trim();
                    if (!s)
                        return;
                    try {
                        const obj = JSON.parse(s);
                        if (obj && obj.id) {
                            const next = Object.assign({}, root.thumbVersions);
                            next[obj.id] = (next[obj.id] ?? 0) + 1;
                            root.thumbVersions = next;
                            if (obj.appId !== undefined || obj.title !== undefined) {
                                const meta = Object.assign({}, root.thumbMeta);
                                meta[obj.id] = { appId: obj.appId || "", title: obj.title || "" };
                                root.thumbMeta = meta;
                            }
                        }
                    } catch (_) {}
                }
            }

            onExited: code => {
                if (code === 2)
                    root.nativeCaptureSupported = false;
                p.destroy();
            }
        }
    }

    Timer {
        interval: 1200
        running: Config.appearance.windows && !Compositor.isHyprland
        repeat: false
        onTriggered: root.runCapture([])
    }

    Timer {
        id: activeCaptureTimer

        interval: 300
        onTriggered: {
            if (!root.open && Compositor.activeToplevel)
                root.captureWindow(Compositor.activeToplevel);
        }
    }

    Connections {
        target: Compositor

        function onActiveToplevelChanged(): void {
            if (!root.open && Config.appearance.windows && !Compositor.isHyprland)
                activeCaptureTimer.restart();
        }
    }

    Timer {
        interval: 600
        repeat: true
        running: root.open
        onTriggered: Compositor.refreshWindows()
    }

    Variants {
        model: root.mounted ? Quickshell.screens : []

        delegate: PanelWindow {
            id: win

            required property ShellScreen modelData
            readonly property var monitor: Compositor.monitorFor(modelData)
            readonly property bool onScreen: root.targetScreen !== "" ? (modelData?.name ?? "") === root.targetScreen : (monitor?.focused ?? false)
            readonly property bool active: root.open && onScreen
            readonly property string layoutMode: Config.appearance.overviewStyle || "rail"
            readonly property bool isCarousel: layoutMode === "carousel"
            readonly property bool isGrid: layoutMode === "grid"
            readonly property bool isDeck: layoutMode === "deck"
            readonly property bool isDossier: layoutMode === "dossier"
            readonly property bool isRail: !isCarousel && !isGrid && !isDeck && !isDossier

            readonly property int gridCols: {
                const n = root.windows.length;
                if (n <= 1) return 1;
                if (n <= 2) return 2;
                if (n <= 6) return 3;
                return 4;
            }
            readonly property int gridRows: Math.max(1, Math.ceil(root.windows.length / gridCols))
            readonly property real cardGap: isGrid ? 16 : 20
            readonly property real cardW: {
                if (isCarousel)
                    return Math.min(540, Math.max(360, Math.round(win.width * 0.27)));
                if (isGrid) {
                    const maxGridW = Math.min(win.width - 120, 1480);
                    return Math.min(380, Math.max(220, Math.floor((maxGridW - (gridCols - 1) * cardGap) / gridCols)));
                }
                if (isDossier)
                    return Math.min(580, Math.max(380, Math.round(win.width * 0.34)));
                return Math.min(440, Math.max(320, Math.round(win.width * 0.23)));
            }
            readonly property real cardH: Math.round(cardW * (isCarousel ? 0.5625 : isGrid ? 0.66 : isDossier ? 0.62 : 0.68))
            property real reveal: 0

            onActiveChanged: {
                revealAnim.stop();
                revealAnim.to = active ? 1 : 0;
                revealAnim.duration = Tokens.ms(active ? 220 : 150);
                revealAnim.easing.bezierCurve = active ? Tokens.ease : Tokens.easeIn;
                revealAnim.start();
            }

            NumberAnimation {
                id: revealAnim

                target: win
                property: "reveal"
                easing.type: Easing.BezierSpline
                onFinished: {
                    if (!root.open)
                        root.mounted = false;
                }
            }

            screen: modelData
            visible: active || reveal > 0.01
            color: "transparent"

            WlrLayershell.namespace: "i-shell-overview"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            // Lab ground backdrop + subtle horizontal datum rule
            Rectangle {
                anchors.fill: parent
                opacity: win.reveal
                color: Tokens.alpha(Tokens.bg, 0.88)

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 1
                    color: Tokens.line
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.close()
                    onWheel: w => {
                        const d = w.angleDelta.y !== 0 ? w.angleDelta.y : w.angleDelta.x;
                        if (d !== 0) {
                            root.move(d < 0 ? 1 : -1);
                            w.accepted = true;
                        }
                    }
                }
            }

            // Keyboard handler (supports Super+Tab cycling & release-to-focus)
            Item {
                anchors.fill: parent
                focus: win.active
                Keys.onPressed: e => {
                    const k = e.key;
                    e.accepted = true;
                    if (k === Qt.Key_Escape) {
                        root.close();
                    } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
                        root.activateCurrent();
                    } else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
                        root.move((k === Qt.Key_Backtab || (e.modifiers & Qt.ShiftModifier)) ? -1 : 1);
                    } else if (k === Qt.Key_Right || k === Qt.Key_L) {
                        root.move(1);
                    } else if (k === Qt.Key_Left || k === Qt.Key_H) {
                        root.move(-1);
                    } else if (k === Qt.Key_Down || k === Qt.Key_J) {
                        root.move(win.isGrid ? win.gridCols : 1);
                    } else if (k === Qt.Key_Up || k === Qt.Key_K) {
                        root.move(win.isGrid ? -win.gridCols : -1);
                    } else if (k === Qt.Key_Delete || k === Qt.Key_Q || k === Qt.Key_W) {
                        root.closeItem(root.windows[root.currentIndex]);
                    } else {
                        e.accepted = false;
                    }
                }
                Keys.onReleased: e => {
                    if (root.superTabActive && (e.key === Qt.Key_Super_L || e.key === Qt.Key_Super_R || e.key === Qt.Key_Meta)) {
                        root.activateCurrent();
                        e.accepted = true;
                    }
                }
            }

            // Empty state
            Rectangle {
                visible: root.windows.length === 0
                opacity: win.reveal
                anchors.centerIn: parent
                width: 280
                height: 64
                color: Tokens.surface
                border.width: 1
                border.color: Tokens.line2

                Lbl {
                    anchors.centerIn: parent
                    text: "NO OPEN WINDOWS"
                    color: Tokens.mute
                    size: 10
                }
            }

            // Top Architectural Index Bar
            Item {
                visible: root.windows.length > 0
                opacity: win.reveal
                anchors.horizontalCenter: parent.horizontalCenter
                y: win.isRail || win.isCarousel
                    ? Math.max(36, Math.round((win.height - win.cardH) / 2 - 72) + (1 - win.reveal) * 10)
                    : Math.round(32 + (1 - win.reveal) * 10)
                width: Math.min(win.width - 96, win.isDeck || win.isGrid ? 1160 : 760)
                height: 28

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    Rectangle {
                        width: 6
                        height: 24
                        color: Tokens.accent
                    }
                    Rectangle {
                        width: hdrLbl.implicitWidth + 20
                        height: 24
                        color: Tokens.inv

                        Lbl {
                            id: hdrLbl

                            anchors.centerIn: parent
                            text: `WINDOW OVERVIEW  ${root.p2(root.currentIndex + 1)} / ${root.p2(root.windows.length)}`
                            color: Tokens.invFg
                            size: 10
                            font.weight: Font.Bold
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    readonly property var cur: root.windows[root.currentIndex] ?? null
                    readonly property var curEntry: cur ? DesktopEntries.heuristicLookup(cur.appId) : null

                    Tag {
                        visible: parent.cur !== null && (parent.cur.wsName || "") !== ""
                        text: parent.cur ? `WS ${parent.cur.wsName.replace(/^[^:]+:/, "")}` : ""
                        outline: true
                    }
                    Tag {
                        visible: parent.cur !== null
                        text: parent.cur ? (parent.curEntry?.name || parent.cur.appId || "APP").toUpperCase() : ""
                        accent: true
                    }
                }
            }

            // Multi-Layout Card Stage (Rail / Carousel / Contact Grid / Stepped Dossier)
            Item {
                id: stage

                readonly property real step: win.cardW + win.cardGap
                readonly property real totalW: root.windows.length > 0
                    ? root.windows.length * win.cardW + (root.windows.length - 1) * win.cardGap
                    : 0
                readonly property real targetRailX: win.isRail
                    ? (win.width / 2 - (root.currentIndex * step + win.cardW / 2))
                    : 0
                readonly property real gridTotalW: win.gridCols * win.cardW + (win.gridCols - 1) * win.cardGap
                readonly property real gridTotalH: win.gridRows * win.cardH + (win.gridRows - 1) * win.cardGap
                readonly property real gridStartX: Math.round((win.width - gridTotalW) / 2)
                readonly property real gridAvailH: win.height - 160
                readonly property int activeGridRow: Math.floor(root.currentIndex / win.gridCols)
                readonly property real gridScrollY: {
                    if (gridTotalH <= gridAvailH)
                        return Math.round((gridAvailH - gridTotalH) / 2);
                    const rowY = activeGridRow * (win.cardH + win.cardGap);
                    const centered = (gridAvailH - win.cardH) / 2 - rowY;
                    return Math.round(Math.max(gridAvailH - gridTotalH, Math.min(0, centered)));
                }

                visible: root.windows.length > 0 && !win.isDeck
                opacity: win.reveal
                scale: win.isCarousel ? (0.94 + 0.06 * win.reveal) : (0.97 + 0.03 * win.reveal)
                x: 0
                y: win.isGrid
                    ? Math.round(80 + (1 - win.reveal) * 16)
                    : Math.round((win.height - win.cardH) / 2 - 18 + (win.isCarousel ? 0 : (1 - win.reveal) * 18))
                width: win.width
                height: win.isGrid ? gridAvailH : (win.cardH + 36)
                clip: win.isGrid

                Item {
                    id: rail

                    x: stage.targetRailX
                    y: win.isGrid ? stage.gridScrollY : 18
                    width: win.isRail ? stage.totalW : win.width
                    height: win.isGrid ? stage.gridTotalH : win.cardH

                    Behavior on x {
                        enabled: win.isRail
                        NumberAnimation {
                            duration: Tokens.ms(260)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.sweep
                        }
                    }
                    Behavior on y {
                        enabled: win.isGrid
                        NumberAnimation {
                            duration: Tokens.ms(220)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.ease
                        }
                    }

                    Repeater {
                        model: win.visible ? root.windows : []

                        Item {
                            id: cardSlot

                            required property var modelData
                            required property int index

                            readonly property int offset: index - root.currentIndex
                            readonly property int dist: Math.abs(offset)
                            readonly property bool isCenter: offset === 0
                            readonly property real carouselStepX: win.cardW * 0.62
                            readonly property real carouselX: (win.width - win.cardW) / 2
                                + (offset === 0 ? 0 : (offset > 0 ? 1 : -1) * (win.cardW * 0.24 + carouselStepX * Math.pow(dist, 0.85)))
                            readonly property int gridCol: index % win.gridCols
                            readonly property int gridRow: Math.floor(index / win.gridCols)
                            readonly property real gridX: stage.gridStartX + gridCol * (win.cardW + win.cardGap)
                            readonly property real gridY: gridRow * (win.cardH + win.cardGap)
                            readonly property real dossierX: Math.round((win.width - win.cardW) / 2 + offset * 14)
                            readonly property real dossierY: offset === 0 ? 0 : (offset > 0 ? 1 : -1) * (36 + dist * 28)
                            readonly property var appEntry: DesktopEntries.heuristicLookup(modelData.appId)
                            readonly property string iconSource: root.safeIcon(modelData.appId, appEntry)

                            visible: win.isCarousel ? dist <= 4 : (win.isDossier ? dist <= 5 : true)
                            x: win.isCarousel ? carouselX : (win.isGrid ? gridX : (win.isDossier ? dossierX : (index * stage.step)))
                            y: win.isGrid ? gridY : (win.isDossier ? dossierY : 0)
                            width: win.cardW
                            height: win.cardH
                            scale: win.isCarousel
                                ? (isCenter ? 1.0 : Math.max(0.56, Math.pow(0.80, dist)))
                                : win.isDossier
                                    ? (isCenter ? 1.0 : Math.max(0.84, 1.0 - dist * 0.04))
                                    : (isCenter ? 1.03 : (cardHov.hovered ? 0.99 : 0.96))
                            z: (win.isCarousel || win.isDossier) ? (100 - dist) : (isCenter ? 10 : 1)
                            opacity: win.isCarousel
                                ? (isCenter ? 1.0 : Math.max(0.32, 1.0 - dist * 0.24))
                                : win.isDossier
                                    ? (isCenter ? 1.0 : Math.max(0.36, 0.92 - dist * 0.14))
                                    : win.isGrid
                                        ? (isCenter ? 1.0 : (cardHov.hovered ? 0.96 : 0.82))
                                        : (isCenter ? 1.0 : (cardHov.hovered ? 0.95 : Math.max(0.45, 0.84 - dist * 0.1)))

                            Behavior on x {
                                enabled: win.isCarousel || win.isDossier || win.isGrid
                                NumberAnimation {
                                    duration: Tokens.ms(240)
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Tokens.ease
                                }
                            }
                            Behavior on y {
                                enabled: win.isDossier || win.isGrid
                                NumberAnimation {
                                    duration: Tokens.ms(240)
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Tokens.ease
                                }
                            }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: Tokens.ms(win.isCarousel ? 240 : 180)
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Tokens.ease
                                }
                            }
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Tokens.ms(180)
                                }
                            }

                            HoverHandler { id: cardHov }

                            // Lab corner brackets on selected specimen
                            Corners {
                                visible: cardSlot.isCenter
                                inset: -9
                                len: 14
                            }

                            Rectangle {
                                id: cardFrame

                                readonly property string thumbSource: {
                                    if (!win.visible || !Config.appearance.windows || Compositor.isHyprland)
                                        return "";
                                    const wid = root.resolveThumbId(cardSlot.modelData);
                                    const ver = wid ? (root.thumbVersions[wid] ?? 0) : 0;
                                    if (!wid || ver <= 0)
                                        return "";
                                    const safeId = wid.replace(/[^a-zA-Z0-9_-]/g, "");
                                    return `file://${root.thumbDir}/${safeId}.jpg?v=${ver}`;
                                }
                                readonly property bool hasLive: liveView.captureSource !== null && liveView.hasContent
                                readonly property bool hasThumb: previewImg.status === Image.Ready && previewImg.source.toString() !== ""
                                readonly property bool hasPreview: hasLive || hasThumb

                                anchors.fill: parent
                                color: cardSlot.isCenter ? Tokens.surface : Tokens.surface2
                                border.width: cardSlot.isCenter ? 2 : 1
                                border.color: cardSlot.isCenter ? Tokens.fg : (cardHov.hovered ? Tokens.line3 : Tokens.line2)

                                Behavior on border.color {
                                    ColorAnimation { duration: Tokens.ms(140) }
                                }

                                // 1. Top Instrument Header Strip
                                Rectangle {
                                    id: cardHeader

                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.margins: cardFrame.border.width
                                    height: 28
                                    color: cardSlot.isCenter ? Tokens.inv : Tokens.sunk

                                    Row {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 0

                                        Rectangle {
                                            width: 28
                                            height: 28
                                            color: cardSlot.isCenter ? Tokens.accent : Tokens.line

                                            Lbl {
                                                anchors.centerIn: parent
                                                text: root.p2(cardSlot.index + 1)
                                                color: cardSlot.isCenter ? Tokens.accentFg : Tokens.mute
                                                size: 9
                                                font.weight: Font.Bold
                                            }
                                        }

                                        Item { width: 8; height: 1 }

                                        IconImage {
                                            anchors.verticalCenter: parent.verticalCenter
                                            implicitSize: 14
                                            source: cardSlot.iconSource
                                            asynchronous: true
                                        }

                                        Item { width: 7; height: 1 }

                                        Lbl {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: Math.min(implicitWidth, cardHeader.width - 110)
                                            elide: Text.ElideRight
                                            text: (cardSlot.appEntry?.name || cardSlot.modelData.appId || "WINDOW").toUpperCase()
                                            color: cardSlot.isCenter ? Tokens.invFg : Tokens.fg2
                                            size: 9
                                            font.weight: Font.DemiBold
                                        }
                                    }

                                    // Right: Close button (visible when centered or hovered)
                                    Rectangle {
                                        visible: cardSlot.isCenter || cardHov.hovered
                                        z: 3
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.rightMargin: 4
                                        width: 20
                                        height: 20
                                        color: closeHov.hovered ? Tokens.warn : "transparent"

                                        Icon {
                                            anchors.centerIn: parent
                                            text: "close"
                                            font.pixelSize: 13
                                            color: closeHov.hovered ? Tokens.warnFg : (cardSlot.isCenter ? Tokens.invFg : Tokens.mute)
                                        }
                                        HoverHandler { id: closeHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.closeItem(cardSlot.modelData)
                                        }
                                    }
                                }

                                // 2. Recessed Preview Well
                                Rectangle {
                                    id: previewWell

                                    anchors.top: cardHeader.bottom
                                    anchors.bottom: cardFooter.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.margins: cardFrame.border.width
                                    anchors.topMargin: 0
                                    anchors.bottomMargin: 0
                                    color: Tokens.sunk
                                    clip: true

                                    Item {
                                        anchors.fill: parent
                                        anchors.margins: 8

                                        ScreencopyView {
                                            id: liveView

                                            anchors.fill: parent
                                            captureSource: Config.appearance.windows && Compositor.isHyprland && win.active && cardSlot.dist <= 3
                                                ? cardSlot.modelData.wayland
                                                : null
                                            live: true
                                            paintCursor: false
                                            opacity: cardFrame.hasLive ? 1 : 0

                                            Behavior on opacity {
                                                NumberAnimation {
                                                    duration: Tokens.ms(160)
                                                    easing.type: Easing.BezierSpline
                                                    easing.bezierCurve: Tokens.ease
                                                }
                                            }
                                        }

                                        Image {
                                            id: previewImg

                                            anchors.fill: parent
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            mipmap: true
                                            asynchronous: true
                                            cache: false
                                            source: cardFrame.thumbSource
                                            opacity: cardFrame.hasThumb ? 1 : 0

                                            Behavior on opacity {
                                                NumberAnimation {
                                                    duration: Tokens.ms(180)
                                                    easing.type: Easing.BezierSpline
                                                    easing.bezierCurve: Tokens.ease
                                                }
                                            }
                                        }

                                        // Precision 1px frame around the rendered preview
                                        Rectangle {
                                            visible: cardFrame.hasThumb && previewImg.paintedWidth > 0 && previewImg.paintedHeight > 0
                                            x: Math.round((previewImg.width - previewImg.paintedWidth) / 2)
                                            y: Math.round((previewImg.height - previewImg.paintedHeight) / 2)
                                            width: Math.round(previewImg.paintedWidth)
                                            height: Math.round(previewImg.paintedHeight)
                                            color: "transparent"
                                            border.width: 1
                                            border.color: Tokens.line2
                                        }

                                        // Centered icon fallback
                                        IconImage {
                                            anchors.centerIn: parent
                                            implicitSize: 52
                                            source: cardSlot.iconSource
                                            asynchronous: true
                                            opacity: cardFrame.hasPreview ? 0 : 1
                                            visible: opacity > 0

                                            Behavior on opacity {
                                                NumberAnimation {
                                                    duration: Tokens.ms(150)
                                                }
                                            }
                                        }
                                    }
                                }

                                // 3. Bottom Spec Bar
                                Rectangle {
                                    id: cardFooter

                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.margins: cardFrame.border.width
                                    height: 36
                                    color: cardSlot.isCenter ? Tokens.surface : Tokens.surface2

                                    Rectangle {
                                        anchors.top: parent.top
                                        width: parent.width
                                        height: 1
                                        color: Tokens.line
                                    }

                                    Row {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 8

                                        Txt {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - (dimLbl.visible ? dimLbl.implicitWidth + 8 : 0)
                                            elide: Text.ElideRight
                                            text: cardSlot.modelData.title
                                            color: cardSlot.isCenter ? Tokens.fg : Tokens.fg2
                                            font.family: Tokens.mono
                                            font.weight: cardSlot.isCenter ? Tokens.bold : Font.Normal
                                            font.pixelSize: 11
                                        }

                                        Lbl {
                                            id: dimLbl

                                            visible: cardSlot.modelData.width > 0 && cardSlot.modelData.height > 0
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: `${Math.round(cardSlot.modelData.width)}×${Math.round(cardSlot.modelData.height)}`
                                            color: Tokens.mute
                                            size: 8
                                        }
                                    }

                                    Rectangle {
                                        visible: cardSlot.isCenter
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: 2
                                        color: Tokens.accent
                                    }
                                }
                            }

                            // Card click / middle-click / wheel (behind cardFrame so close button receives clicks)
                            MouseArea {
                                z: -1
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: m => {
                                    if (m.button === Qt.MiddleButton) {
                                        root.closeItem(cardSlot.modelData);
                                        return;
                                    }
                                    if (cardSlot.isCenter)
                                        root.activateCurrent();
                                    else
                                        root.currentIndex = cardSlot.index;
                                }
                                onWheel: w => {
                                    const d = w.angleDelta.y !== 0 ? w.angleDelta.y : w.angleDelta.x;
                                    if (d !== 0) {
                                        root.move(d < 0 ? 1 : -1);
                                        w.accepted = true;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Indexed Ledger Deck (2-pane: numbered ledger + large live inspector)
            Item {
                id: deckStage

                readonly property var cur: root.windows[root.currentIndex] ?? null
                readonly property var curEntry: cur ? DesktopEntries.heuristicLookup(cur.appId) : null
                readonly property string curIcon: cur ? root.safeIcon(cur.appId, curEntry) : ""

                visible: root.windows.length > 0 && win.isDeck
                opacity: win.reveal
                scale: 0.98 + 0.02 * win.reveal
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(78 + (1 - win.reveal) * 14)
                width: Math.min(win.width - 96, 1160)
                height: Math.min(win.height - 154, 640)

                // Left Pane: Numbered Window Ledger
                Rectangle {
                    id: ledgerPane

                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.min(360, Math.round(parent.width * 0.34))
                    color: Tokens.surface
                    border.width: 1
                    border.color: Tokens.line3

                    ListView {
                        id: ledgerList

                        anchors.fill: parent
                        anchors.margins: 1
                        clip: true
                        model: root.windows
                        currentIndex: root.currentIndex
                        highlightMoveDuration: Tokens.ms(160)
                        onCurrentIndexChanged: {
                            if (currentIndex >= 0 && currentIndex < count)
                                positionViewAtIndex(currentIndex, ListView.Contain);
                        }

                        delegate: Rectangle {
                            id: ledgerRow

                            required property var modelData
                            required property int index

                            readonly property bool sel: index === root.currentIndex
                            readonly property var appEntry: DesktopEntries.heuristicLookup(modelData.appId)
                            readonly property string iconSrc: root.safeIcon(modelData.appId, appEntry)

                            width: ledgerList.width
                            height: 50
                            color: sel ? Tokens.inv : (rowHov.hovered ? Tokens.surface2 : "transparent")

                            Behavior on color {
                                ColorAnimation { duration: Tokens.ms(90) }
                            }

                            Rectangle {
                                visible: ledgerRow.sel
                                width: 4
                                height: parent.height
                                color: Tokens.accent
                            }

                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: 1
                                color: Tokens.line
                            }

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 10
                                spacing: 10

                                Lbl {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.p2(ledgerRow.index + 1)
                                    color: ledgerRow.sel ? Tokens.accent : Tokens.mute
                                    size: 9
                                    font.weight: Font.Bold
                                }

                                IconImage {
                                    anchors.verticalCenter: parent.verticalCenter
                                    implicitSize: 18
                                    source: ledgerRow.iconSrc
                                    asynchronous: true
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 84
                                    spacing: 2

                                    Txt {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: ledgerRow.modelData.title
                                        color: ledgerRow.sel ? Tokens.invFg : Tokens.fg
                                        font.family: Tokens.mono
                                        font.weight: ledgerRow.sel ? Tokens.bold : Font.Normal
                                        font.pixelSize: 11
                                    }
                                    Lbl {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: (ledgerRow.appEntry?.name || ledgerRow.modelData.appId || "WINDOW").toUpperCase()
                                            + (ledgerRow.modelData.wsName ? ` · WS ${ledgerRow.modelData.wsName.replace(/^[^:]+:/, "")}` : "")
                                        color: ledgerRow.sel ? Tokens.invMute : Tokens.mute
                                        size: 8
                                    }
                                }
                            }

                            HoverHandler { id: rowHov }
                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: m => {
                                    if (m.button === Qt.MiddleButton) {
                                        root.closeItem(ledgerRow.modelData);
                                        return;
                                    }
                                    if (ledgerRow.sel)
                                        root.activateCurrent();
                                    else
                                        root.currentIndex = ledgerRow.index;
                                }
                            }
                        }
                    }
                }

                // Right Pane: Large Live Inspector
                Rectangle {
                    id: inspectorPane

                    readonly property string thumbSource: {
                        if (!win.visible || !deckStage.cur || !Config.appearance.windows || Compositor.isHyprland)
                            return "";
                        const wid = root.resolveThumbId(deckStage.cur);
                        const ver = wid ? (root.thumbVersions[wid] ?? 0) : 0;
                        if (!wid || ver <= 0)
                            return "";
                        const safeId = wid.replace(/[^a-zA-Z0-9_-]/g, "");
                        return `file://${root.thumbDir}/${safeId}.jpg?v=${ver}`;
                    }
                    readonly property bool hasLive: deckLiveView.captureSource !== null && deckLiveView.hasContent
                    readonly property bool hasThumb: deckPreviewImg.status === Image.Ready && deckPreviewImg.source.toString() !== ""
                    readonly property bool hasPreview: hasLive || hasThumb

                    anchors.left: ledgerPane.right
                    anchors.leftMargin: 16
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    color: Tokens.surface
                    border.width: 2
                    border.color: Tokens.fg

                    Corners {
                        inset: -8
                        len: 14
                    }

                    // Inspector Header
                    Rectangle {
                        id: inspHeader

                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 2
                        height: 32
                        color: Tokens.inv

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            IconImage {
                                anchors.verticalCenter: parent.verticalCenter
                                implicitSize: 16
                                source: deckStage.curIcon
                                asynchronous: true
                            }
                            Lbl {
                                anchors.verticalCenter: parent.verticalCenter
                                text: deckStage.cur ? (deckStage.curEntry?.name || deckStage.cur.appId || "WINDOW").toUpperCase() : ""
                                color: Tokens.invFg
                                size: 9
                                font.weight: Font.Bold
                            }
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.rightMargin: 6
                            width: 22
                            height: 22
                            color: inspCloseHov.hovered ? Tokens.warn : "transparent"

                            Icon {
                                anchors.centerIn: parent
                                text: "close"
                                font.pixelSize: 14
                                color: inspCloseHov.hovered ? Tokens.warnFg : Tokens.invFg
                            }
                            HoverHandler { id: inspCloseHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.closeItem(deckStage.cur)
                            }
                        }
                    }

                    // Inspector Preview Well
                    Rectangle {
                        anchors.top: inspHeader.bottom
                        anchors.bottom: inspFooter.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 2
                        anchors.topMargin: 0
                        anchors.bottomMargin: 0
                        color: Tokens.sunk
                        clip: true

                        Item {
                            anchors.fill: parent
                            anchors.margins: 12

                            ScreencopyView {
                                id: deckLiveView

                                anchors.fill: parent
                                captureSource: Config.appearance.windows && Compositor.isHyprland && win.active && deckStage.cur
                                    ? deckStage.cur.wayland
                                    : null
                                live: true
                                paintCursor: false
                                opacity: inspectorPane.hasLive ? 1 : 0
                            }

                            Image {
                                id: deckPreviewImg

                                anchors.fill: parent
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                                asynchronous: true
                                cache: false
                                source: inspectorPane.thumbSource
                                opacity: inspectorPane.hasThumb ? 1 : 0

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Tokens.ms(160)
                                        easing.type: Easing.BezierSpline
                                        easing.bezierCurve: Tokens.ease
                                    }
                                }
                            }

                            Rectangle {
                                visible: inspectorPane.hasThumb && deckPreviewImg.paintedWidth > 0 && deckPreviewImg.paintedHeight > 0
                                x: Math.round((deckPreviewImg.width - deckPreviewImg.paintedWidth) / 2)
                                y: Math.round((deckPreviewImg.height - deckPreviewImg.paintedHeight) / 2)
                                width: Math.round(deckPreviewImg.paintedWidth)
                                height: Math.round(deckPreviewImg.paintedHeight)
                                color: "transparent"
                                border.width: 1
                                border.color: Tokens.line2
                            }

                            IconImage {
                                anchors.centerIn: parent
                                implicitSize: 64
                                source: deckStage.curIcon
                                asynchronous: true
                                opacity: inspectorPane.hasPreview ? 0 : 1
                                visible: opacity > 0
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activateCurrent()
                        }
                    }

                    // Inspector Spec Footer
                    Rectangle {
                        id: inspFooter

                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 2
                        height: 40
                        color: Tokens.surface

                        Rectangle {
                            anchors.top: parent.top
                            width: parent.width
                            height: 1
                            color: Tokens.line
                        }

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            Txt {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - (inspDimLbl.visible ? inspDimLbl.implicitWidth + 10 : 0)
                                elide: Text.ElideRight
                                text: deckStage.cur?.title ?? ""
                                color: Tokens.fg
                                font.family: Tokens.mono
                                font.weight: Tokens.bold
                                font.pixelSize: 12
                            }

                            Lbl {
                                id: inspDimLbl

                                visible: (deckStage.cur?.width ?? 0) > 0 && (deckStage.cur?.height ?? 0) > 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: deckStage.cur ? `${Math.round(deckStage.cur.width)}×${Math.round(deckStage.cur.height)}` : ""
                                color: Tokens.mute
                                size: 9
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 2
                            color: Tokens.accent
                        }
                    }
                }
            }

            // Bottom Lab Keybind Legend
            Row {
                visible: root.windows.length > 0
                opacity: win.reveal
                anchors.horizontalCenter: parent.horizontalCenter
                y: win.isRail || win.isCarousel
                    ? Math.min(win.height - 44, Math.round((win.height + win.cardH) / 2 + 44) + (1 - win.reveal) * 8)
                    : Math.round(win.height - 44 + (1 - win.reveal) * 8)
                spacing: 18

                Lbl { text: "TAB / ← →  CYCLE"; color: Tokens.mute; size: 9 }
                Lbl { text: "·"; color: Tokens.line3; size: 9 }
                Lbl { text: "ENTER  FOCUS"; color: Tokens.mute; size: 9 }
                Lbl { text: "·"; color: Tokens.line3; size: 9 }
                Lbl { text: "DEL / MMB  CLOSE"; color: Tokens.mute; size: 9 }
                Lbl { text: "·"; color: Tokens.line3; size: 9 }
                Lbl { text: "ESC  DISMISS"; color: Tokens.mute; size: 9 }
            }
        }
    }
}
