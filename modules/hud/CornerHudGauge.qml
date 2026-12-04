// I-Shell/modules/hud/CornerHud.qml
// Single-strip corner telemetry HUD. Swiss / industrial editorial brutalism:
// 0 px radii, 1 px hairlines, no shadows, inverted time badge as focal point.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

PanelWindow {
    id: root

    // ── Layout constants ────────────────────────────────────────────────
    readonly property int cellHeight: 28          // inner height; strip = 28 + 2 px border
    readonly property int edgeGap: Theme.frame ? Config.borderThickness : 0             // flush against screen edge

    // ── Position (corners + top/bottom center) ──────────────────────────
    readonly property string pos: Config.hud.position ?? "top-right"
    readonly property bool isTop: pos.indexOf("bottom") < 0
    readonly property bool isLeft: pos.endsWith("left")
    readonly property bool isRight: pos.endsWith("right")
    readonly property bool isCenter: pos.endsWith("center")
    readonly property real hudOpacity: Math.max(0, Math.min(1, Config.hud.opacity ?? 1))

    // ── Visibility ──────────────────────────────────────────────────────
    property ShellScreen targetScreen: null
    readonly property var monitor: Compositor.monitors.find(m => m.name === ((targetScreen ?? root.screen)?.name ?? "")) ?? null
    readonly property bool focusedMonitor: monitor?.focused ?? false
    readonly property bool fullscreen: monitor?.activeWorkspace?.hasFullscreen ?? false
    property bool hasWindows: true                // refreshed via Qt.callLater (no binding loops)
    property bool faded: false
    property bool peekActive: true

    readonly property bool shown: (Config.hud.enabled ?? false)
        && focusedMonitor
        && !fullscreen
        && (!(Config.hud.hideOnEmptyDesktop ?? false) || hasWindows)
        && ((Config.hud.autoHideSeconds ?? 0) <= 0 || peekActive)
        && activeItems.length > 0

    function refreshOccupancy() {
        root.hasWindows = Compositor.workspaceHasWindows(root.monitor, root.monitor?.activeWorkspace) ?? true;
    }

    // ── Items ───────────────────────────────────────────────────────────
    readonly property string wsLabel: Compositor.workspaceLabel(root.monitor, root.monitor?.activeWorkspace)

    function itemAvailable(k) {
        switch (k) {
        case "time": case "cpu": case "temp": case "mem": case "net": case "netspeed": case "vol":
            return true;
        case "battery":
            return Battery.laptop;
        case "ws":
            return wsLabel !== "";
        default:
            return false;
        }
    }

    readonly property var activeItems: Array.from(Config.hud.items ?? []).filter(k => itemAvailable(k))

    function labelFor(k) {
        switch (k) {
        case "time":    return "TIME";
        case "battery": return "BAT";
        case "cpu":     return "CPU";
        case "temp":    return "TMP";
        case "mem":     return "MEM";
        case "net":     return "NET";
        case "netspeed": return "SPD";
        case "vol":     return "VOL";
        case "ws":      return "WS";
        default:        return "";
        }
    }

    function pct(r) {
        return Math.round(Math.max(0, Math.min(1, r)) * 100) + "%";
    }

    function wifiRatio() {
        const s = Net.activeWifi?.signalStrength;
        if (s === undefined || s === null || isNaN(s)) return -1;
        return Math.max(0, Math.min(1, s > 1 ? s / 100 : s));
    }

    readonly property bool charging: Battery.device?.state === 1

    function valueFor(k) {
        switch (k) {
        case "battery": return Math.round(Math.max(0, Math.min(100, Battery.percent))) + "%";
        case "cpu":     return pct(Resources.cpu);
        case "temp":    return Resources.cpuTemp > 0 ? Math.round(Resources.cpuTemp) + "°" : "--";
        case "mem":     return pct(Resources.memRatio);
        case "net":
            if (Net.wiredConnected) return "ETH";
            { const w = wifiRatio(); return w >= 0 ? pct(w) : "OFF"; }
        case "netspeed":
            return `↓${Resources.formatSpeed(Resources.netRx)} ↑${Resources.formatSpeed(Resources.netTx)}`;
        case "vol":     return Audio.muted ? "MUTE" : pct(Audio.volume);
        case "ws":      return wsLabel;
        default:        return "";
        }
    }

    // 0..1 fill for the hairline bar under the readout, or -1 for none.
    function fractionFor(k) {
        switch (k) {
        case "battery": return Math.max(0, Math.min(1, Battery.percent / 100));
        case "cpu":     return Resources.cpu;
        case "mem":     return Resources.memRatio;
        case "net":     return Net.wiredConnected ? -1 : wifiRatio();
        case "vol":     return Audio.muted ? 0 : Audio.volume;
        default:        return -1;
        }
    }

    function isAlert(k) {
        switch (k) {
        case "battery": return !charging && Battery.percent <= 15;
        case "cpu":     return Resources.cpu >= 0.9;
        case "temp":    return Resources.cpuTemp >= 85;
        case "mem":     return Resources.memRatio >= 0.9;
        default:        return false;
        }
    }

    function toneFor(k) {
        if (isAlert(k)) return Tokens.warn;
        if (k === "battery" && charging) return Tokens.accentText;
        if (k === "vol" && Audio.muted) return Tokens.mute;
        if (k === "net" && !Net.wiredConnected && wifiRatio() < 0) return Tokens.mute;
        return Tokens.fg;
    }

    // ── Resource watcher lifecycle ──────────────────────────────────────
    property bool watching: false

    function syncWatch() {
        if (root.shown && !root.watching) {
            Resources.watchers++;
            root.watching = true;
        } else if (!root.shown && root.watching) {
            Resources.watchers--;
            root.watching = false;
        }
    }

    onShownChanged: syncWatch()
    onMonitorChanged: Qt.callLater(refreshOccupancy)

    Component.onCompleted: {
        syncWatch();
        Qt.callLater(refreshOccupancy);
    }
    Component.onDestruction: {
        if (root.watching) {
            Resources.watchers--;
            root.watching = false;
        }
    }

    Connections {
        target: Compositor
        ignoreUnknownSignals: true
        function onToplevelsChanged() { Qt.callLater(root.refreshOccupancy); }
        function onMonitorsChanged() { Qt.callLater(root.refreshOccupancy); }
        function onWorkspacesChanged() { Qt.callLater(root.refreshOccupancy); }
    }

    MonitorWorkspace {
        id: onScreen

        monitor: root.monitor
    }

    Connections {
        target: onScreen
        function onWorkspaceChanged() { Qt.callLater(root.refreshOccupancy); }
    }

    Connections {
        target: Config.hud
        ignoreUnknownSignals: true
        function onHideOnEmptyDesktopChanged() { Qt.callLater(root.refreshOccupancy); }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    onFocusedMonitorChanged: {
        if (focusedMonitor)
            triggerPeek();
    }

    function triggerPeek() {
        if ((Config.hud.autoHideSeconds ?? 0) > 0) {
            peekActive = true;
            peekTimer.restart();
        }
    }

    Timer {
        id: peekTimer
        interval: Math.max(1000, (Config.hud.autoHideSeconds ?? 0) * 1000)
        onTriggered: root.peekActive = false
    }

    Timer {
        id: fadeTimer
        interval: 1800
        onTriggered: root.faded = false
    }

    Region {
        id: emptyMask
    }

    // ── Window / layer-shell ────────────────────────────────────────────
    visible: root.shown || strip.opacity > 0.01
    color: "transparent"
    mask: (!Config.hud.fadeOnHover || root.faded) ? emptyMask : null

    WlrLayershell.namespace: "i-shell-hud"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    anchors {
        top: root.isTop
        bottom: !root.isTop
        left: root.isLeft
        right: root.isRight
    }
    margins {
        top: root.isTop ? root.edgeGap : 0
        bottom: !root.isTop ? root.edgeGap : 0
        left: root.isLeft ? root.edgeGap : 0
        right: root.isRight ? root.edgeGap : 0
    }

    implicitWidth: strip.width
    implicitHeight: strip.height

    // ── Inline building blocks ──────────────────────────────────────────
    component TimeBadge: Rectangle {
        id: badge
        property string text: ""
        color: Tokens.inv
        implicitWidth: timeText.implicitWidth + 20
        implicitHeight: 28

        Text {
            id: timeText
            anchors.centerIn: parent
            text: badge.text
            color: Tokens.invFg
            font.family: Tokens.mono
            font.pixelSize: 15
            font.weight: Tokens.heavy
            font.letterSpacing: 0.5
            renderType: Text.NativeRendering
        }
    }

    component Readout: Item {
        id: ro
        property string label: ""
        property string value: ""
        property real fraction: -1
        property color tone: Tokens.fg
        property color barTone: Tokens.accent
        property bool pip: false

        implicitWidth: 10 + cluster.implicitWidth + 10
        implicitHeight: 28

        TextMetrics {
            id: widest
            font: valueText.font
            text: "100%"
        }

        Row {
            id: cluster
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -2
            spacing: 6

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: ro.label
                color: Tokens.mute
                font.family: Tokens.mono
                font.pixelSize: 9
                font.weight: Tokens.bold
                font.letterSpacing: 0.16 * 9
                renderType: Text.NativeRendering
            }

            Rectangle {
                visible: ro.pip
                anchors.verticalCenter: parent.verticalCenter
                width: 4
                height: 4
                color: Tokens.accent
            }

            Text {
                id: valueText
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(widest.advanceWidth, implicitWidth)
                horizontalAlignment: Text.AlignRight
                text: ro.value
                color: ro.tone
                font.family: Tokens.mono
                font.pixelSize: 11
                font.weight: Tokens.bold
                renderType: Text.NativeRendering
            }
        }

        // Hairline gauge
        Rectangle {
            visible: ro.fraction >= 0
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.bottomMargin: 4
            height: 2
            color: Tokens.line

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * Math.max(0, Math.min(1, ro.fraction))
                color: ro.barTone

                Behavior on width {
                    NumberAnimation {
                        duration: Tokens.ms(240)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.ease
                    }
                }
            }
        }
    }

    // ── Strip ───────────────────────────────────────────────────────────
    Rectangle {
        id: strip
        width: row.width + 2
        height: root.cellHeight + 2
        radius: 0
        opacity: !root.shown ? 0 : (root.faded ? 0.08 : 1)
        color: Tokens.alpha(Tokens.bg, root.hudOpacity)
        border.width: 1
        border.color: Tokens.alpha(Tokens.line2, root.hudOpacity)

        Behavior on opacity {
            NumberAnimation {
                duration: Tokens.ms(180)
                easing.type: Easing.OutCubic
            }
        }

        HoverHandler {
            enabled: Config.hud.fadeOnHover && root.shown && !root.faded
            onHoveredChanged: {
                if (hovered) {
                    root.faded = true;
                    fadeTimer.restart();
                }
            }
        }

        // Items run outward from the screen edge: first item sits nearest the corner.
        Row {
            id: row
            x: 1
            y: 1
            height: root.cellHeight
            layoutDirection: root.isRight ? Qt.RightToLeft : Qt.LeftToRight

            Repeater {
                model: root.activeItems

                delegate: Row {
                    id: cell
                    required property string modelData
                    required property int index

                    height: root.cellHeight
                    layoutDirection: row.layoutDirection

                    TimeBadge {
                        visible: cell.modelData === "time"
                        height: root.cellHeight
                        text: Config.formatTimeShort(clock.date)
                    }

                    Readout {
                        visible: cell.modelData !== "time"
                        height: root.cellHeight
                        label: root.labelFor(cell.modelData)
                        value: root.valueFor(cell.modelData)
                        fraction: root.fractionFor(cell.modelData)
                        tone: root.toneFor(cell.modelData)
                        barTone: root.isAlert(cell.modelData) ? Tokens.warn : Tokens.accent
                        pip: cell.modelData === "battery" && root.charging
                    }

                    // 1 px hairline on the inner side of each cell
                    Rectangle {
                        visible: cell.index < root.activeItems.length - 1 && cell.modelData !== "time"
                        width: 1
                        height: root.cellHeight
                        color: Tokens.alpha(Tokens.line2, root.hudOpacity)
                    }
                }
            }
        }

        // L-bracket in the accent colour on the strip corner nearest the screen corner
        Item {
            visible: !root.isCenter
            width: 7
            height: 7
            anchors.top: root.isTop ? strip.top : undefined
            anchors.bottom: root.isTop ? undefined : strip.bottom
            anchors.left: root.isRight ? undefined : strip.left
            anchors.right: root.isRight ? strip.right : undefined

            Rectangle {
                width: parent.width
                height: 1
                color: Tokens.accent
                anchors.top: root.isTop ? parent.top : undefined
                anchors.bottom: root.isTop ? undefined : parent.bottom
                anchors.left: root.isRight ? undefined : parent.left
                anchors.right: root.isRight ? parent.right : undefined
            }
            Rectangle {
                width: 1
                height: parent.height
                color: Tokens.accent
                anchors.top: root.isTop ? parent.top : undefined
                anchors.bottom: root.isTop ? undefined : parent.bottom
                anchors.left: root.isRight ? undefined : parent.left
                anchors.right: root.isRight ? parent.right : undefined
            }
        }
    }
}
