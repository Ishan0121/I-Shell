import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"

// The wallpaper is drawn, not loaded: paper or ink, a field of crosses, a
// ruled left rail, the activity letter and real host data in the corners.
// It only moves when the workspace changes; idle, it is a still frame.
PanelWindow {
    id: root

    WlrLayershell.namespace: "i-shell-wall"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Tokens.bg
    mask: Region {}

    WallContent {
        anchors.fill: parent
        screen: root.screen
    }
}
