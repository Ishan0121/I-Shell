import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../rail"
import "../popouts"

// Full-screen top layer that never reserves space directly (EdgeFrame handles
// pinned zones). Input lands only on the edge trigger, rail, and open popouts.
PanelWindow {
    id: root

    readonly property var monitor: Compositor.monitorFor(root.screen)
    readonly property bool hasFullscreen: onScreen.workspace?.hasFullscreen ?? false
    property bool barHovered: false
    property real frameThickness: Theme.frame && !hasFullscreen ? Config.borderThickness : 0

    MonitorWorkspace {
        id: onScreen

        monitor: root.monitor
    }

    Behavior on frameThickness {
        NumberAnimation {
            duration: Theme.spatialDuration
            easing.type: Theme.spatialType
            easing.bezierCurve: Theme.spatialCurve
        }
    }

    readonly property bool barTop: Theme.barTop
    readonly property bool barRight: Theme.barRight
    readonly property real interactiveLeft: bar.revealed && !barTop ? Config.barWidth : Math.max(4, Config.borderThickness)
    readonly property real interactiveTop: bar.revealed && barTop ? Config.barWidth : Math.max(4, Config.borderThickness)

    WlrLayershell.namespace: "i-shell-shell"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (popouts.keyboardOpened || popouts.shortcutActive) ? WlrKeyboardFocus.Exclusive : (popouts.needsKeyboard && popouts.shown) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    mask: hasFullscreen ? passthrough : popouts.shortcutActive ? fullMask : interactive

    onHasFullscreenChanged: {
        if (hasFullscreen) {
            barHovered = false;
            popouts.close();
        }
    }

    Region {
        id: passthrough
    }

    Region {
        id: fullMask

        x: 0
        y: 0
        width: root.width
        height: root.height
    }

    Region {
        id: interactive

        x: 0
        y: 0
        width: root.width
        height: root.height

        Region {
            x: root.barTop || root.barRight ? 0 : root.interactiveLeft
            y: root.barTop ? root.interactiveTop : 0
            width: root.barRight ? root.width - root.interactiveLeft : root.width - x
            height: root.height - y
            intersection: Intersection.Xor
        }

        Region {
            x: popouts.x
            y: popouts.y
            width: popouts.width
            height: popouts.height
            intersection: Intersection.Combine
        }
    }

    function handleDrag(press: real, delta: real): void {
        const edge = root.barTop ? root.interactiveTop : root.interactiveLeft;
        if (!ShellState.barPinned && press <= edge && delta > Config.barPinThreshold)
            ShellState.set("barPinned", true);
        else if (ShellState.barPinned && press <= Theme.barSpan && delta < -Config.barPinThreshold)
            ShellState.set("barPinned", false);
    }

    function edgeCoord(mouse): real {
        return root.barTop ? mouse.y : root.barRight ? root.width - mouse.x : mouse.x;
    }

    function handleHover(x: real, y: real): void {
        if (root.screen?.name)
            ShellState.touchScreen(root.screen.name);
        if (root.hasFullscreen)
            return;
        leaveGrace.stop();
        const inBar = root.barTop ? y <= root.interactiveTop : root.barRight ? x >= root.width - root.interactiveLeft : x <= root.interactiveLeft;
        root.barHovered = inBar;
        if (inBar) {
            const hit = bar.popoutAt(root.barTop ? x : y);
            if (hit && Config.popouts.showOnHover && !popouts.shortcutActive)
                popouts.open(hit.id, hit.y);
            else if (!hit && !popouts.shortcutActive)
                popouts.closeSoon();
        } else if (!popouts.contains(x, y) && !popouts.shortcutActive) {
            popouts.close();
        }
    }

    HoverHandler {
        id: tracker

        readonly property point pos: point.position

        enabled: !root.hasFullscreen
        onPosChanged: {
            if (hovered)
                root.handleHover(pos.x, pos.y);
        }
        onHoveredChanged: {
            if (hovered)
                root.handleHover(pos.x, pos.y);
            else
                leaveGrace.restart();
        }
    }

    Timer {
        id: leaveGrace

        interval: 30
        onTriggered: {
            root.barHovered = false;
            if (!popouts.shortcutActive)
                popouts.close();
        }
    }

    MouseArea {
        property real pressX: -1

        anchors.fill: parent
        acceptedButtons: root.hasFullscreen ? Qt.NoButton : (popouts.shortcutActive ? (Qt.LeftButton | Qt.RightButton | Qt.MiddleButton) : Qt.LeftButton)
        onPressed: mouse => {
            if (popouts.shortcutActive) {
                const inBar = root.barTop ? mouse.y <= root.interactiveTop : root.barRight ? mouse.x >= root.width - root.interactiveLeft : mouse.x <= root.interactiveLeft;
                if (!inBar && !popouts.contains(mouse.x, mouse.y)) {
                    root.barHovered = false;
                    popouts.close();
                    pressX = -1;
                    return;
                }
            }
            if (mouse.button === Qt.LeftButton)
                pressX = root.edgeCoord(mouse);
        }
        onReleased: pressX = -1
        onPositionChanged: mouse => {
            if (pressX >= 0)
                root.handleDrag(pressX, root.edgeCoord(mouse) - pressX);
        }
    }

    FrameBlob {
        anchors.fill: parent
        visible: Theme.frame && (root.frameThickness > 0 || bar.exposedWidth > 0)
        frame: Qt.vector4d(Math.max(bar.exposedWidth, root.frameThickness), root.frameThickness, root.frameThickness, root.frameThickness)
        rounding: Config.borderRounding * (root.frameThickness / Math.max(1, Config.borderThickness))
        p0: popouts.blobRect
        p1: Qt.vector4d(0, 0, 0, 0)
        p2: Qt.vector4d(0, 0, 0, 0)
        p3: Qt.vector4d(0, 0, 0, 0)
        radii: Qt.vector4d(Theme.radius, Theme.radius, Theme.radius, Theme.radius)
    }

    Rail {
        id: bar

        monitor: root.monitor
        revealed: !root.hasFullscreen && (Theme.barAlways || ShellState.barPinned || ShellState.barPeek || root.barHovered || popouts.shown)
        activePopout: popouts.current
        onDragged: dx => root.handleDrag(0, root.barRight ? -dx : dx)
        onItemClicked: (id, y) => popouts.openShortcut(id, y, false)
    }

    Popouts {
        id: popouts

        monitor: root.monitor
        barEdge: bar.exposedWidth
    }

    Shortcut {
        sequences: ["Escape"]
        enabled: popouts.shortcutActive
        onActivated: popouts.close()
    }

    Connections {
        target: Requests

        function onPopout(id: string): void {
            if ((root.monitor?.focused ?? false) && !root.hasFullscreen)
                popouts.openShortcut(id, bar.anchorFor(id), true);
        }

        function onSession(): void {
            if ((root.monitor?.focused ?? false) && !root.hasFullscreen)
                popouts.openShortcut("power", bar.anchorFor("power"), true);
        }

        function onClosePopouts(): void {
            popouts.close();
        }
    }
}
