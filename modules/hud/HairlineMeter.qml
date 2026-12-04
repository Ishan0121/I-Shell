import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"

// 2 px razor-thin edge hairline progress bar (battery %, day time progress,
// media track progress, or CPU load) along the top or bottom screen edge.
PanelWindow {
    id: root

    readonly property var monitor: Compositor.monitors.find(m => m.name === (root.screen?.name ?? "")) ?? null
    readonly property bool isActiveDisplay: root.monitor?.focused ?? false
    readonly property bool hasFullscreen: onScreen.workspace?.hasFullscreen ?? false
    readonly property bool isTop: (Config.hairline.edge || "top") === "top"
    readonly property int edgeMargin: Theme.frame ? Config.borderThickness : 0
    readonly property string src: Config.hairline.source || "battery"
    property bool watching: false

    readonly property real ratio: {
        if (src === "time")
            return (clock.date.getHours() * 60 + clock.date.getMinutes()) / 1440;
        if (src === "media") {
            const p = Players.active;
            return (p && p.length > 0) ? Math.max(0, Math.min(1, p.position / p.length)) : 0;
        }
        if (src === "cpu")
            return Math.max(0, Math.min(1, Resources.cpu ?? 0));
        return Battery.laptop ? Math.max(0, Math.min(1, Battery.percent / 100)) : 0;
    }

    readonly property color barColor: {
        if (src === "battery" && Battery.laptop && Battery.device?.state !== 1 && Battery.percent <= 15)
            return Tokens.warn;
        if ((src === "cpu") && ratio >= 0.85)
            return Tokens.warn;
        return Tokens.accent;
    }

    function syncWatch(): void {
        const want = visible && src === "cpu";
        if (want && !watching) {
            watching = true;
            Resources.watchers++;
        } else if (!want && watching) {
            watching = false;
            Resources.watchers--;
        }
    }

    onVisibleChanged: syncWatch()
    onSrcChanged: syncWatch()
    Component.onCompleted: syncWatch()
    Component.onDestruction: {
        if (watching) {
            watching = false;
            Resources.watchers--;
        }
    }

    MonitorWorkspace {
        id: onScreen

        monitor: root.monitor
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    visible: Config.hairline.enabled && isActiveDisplay && !hasFullscreen
    WlrLayershell.namespace: "i-shell-hairline"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {}

    anchors {
        top: isTop
        bottom: !isTop
        left: true
        right: true
    }

    margins {
        top: isTop ? edgeMargin : 0
        bottom: !isTop ? edgeMargin : 0
        left: edgeMargin
        right: edgeMargin
    }

    implicitHeight: 2

    Rectangle {
        anchors.fill: parent
        color: Tokens.alpha(Tokens.line, 0.5)

        Rectangle {
            width: Math.round(parent.width * root.ratio)
            height: parent.height
            color: root.barColor

            Behavior on width {
                NumberAnimation {
                    duration: Tokens.ms(260)
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
