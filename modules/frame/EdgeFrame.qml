import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"

// Reserves screen space only for the pinned/always-visible bar (and for the
// frame border if using the `frame` style). Does not impose a WM border in lab mode.
Scope {
    id: root

    required property ShellScreen screen
    readonly property bool barOut: ShellState.barPinned || Theme.barAlways
    readonly property int edgeReserve: Theme.frame ? Config.borderThickness : 0

    EdgeZone {
        anchors.left: true
        anchors.top: true
        anchors.bottom: true
        exclusiveZone: barOut && !Theme.barTop && !Theme.barRight ? Config.barWidth : edgeReserve
    }

    EdgeZone {
        anchors.top: true
        anchors.left: true
        anchors.right: true
        exclusiveZone: barOut && Theme.barTop ? Config.barWidth : edgeReserve
    }

    EdgeZone {
        anchors.right: true
        anchors.top: true
        anchors.bottom: true
        exclusiveZone: barOut && Theme.barRight ? Config.barWidth : edgeReserve
    }

    EdgeZone {
        anchors.bottom: true
        anchors.left: true
        anchors.right: true
        exclusiveZone: edgeReserve
    }

    component EdgeZone: PanelWindow {
        screen: root.screen
        visible: exclusiveZone > 0
        WlrLayershell.namespace: "i-shell-edge"
        WlrLayershell.layer: WlrLayer.Top
        exclusiveZone: 0
        color: "transparent"
        mask: Region {}
        implicitWidth: 1
        implicitHeight: 1
    }
}
