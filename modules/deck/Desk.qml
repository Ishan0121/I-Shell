import QtQuick
import Quickshell
import "../../config"
import "../../services"
import "../../ui"
import "../wall"

// The desktop as a picture the camera can move: the drawn wallpaper and every
// window on this monitor's workspace as a tile at its real place and size, so
// the gaps on the card are the gaps on the screen. Tiles exist only while
// `live`, i.e. while the deck is up.
Item {
    id: root

    required property ShellScreen screen
    required property var monitor
    property bool live: false
    property real hair: 2
    readonly property string workspaceName: onScreen.name
    readonly property list<var> windows: Compositor.toplevels.filter(t => {
        return t.workspace?.name === workspaceName && !(t.hidden ?? false);
    })

    MonitorWorkspace {
        id: onScreen

        monitor: root.monitor
    }

    width: screen?.width ?? 0
    height: screen?.height ?? 0
    clip: true

    WallContent {
        anchors.fill: parent
        screen: root.screen
        showWidgets: false
    }

    // a layer of its own: the stacking below goes negative, and must not
    // sink a window under the wallpaper
    Item {
        anchors.fill: parent

        Repeater {
            model: root.live ? root.windows : []

            AppTile {
                required property var modelData

                x: (modelData.x ?? 0) - (root.monitor?.x ?? 0)
                y: (modelData.y ?? 0) - (root.monitor?.y ?? 0)
                width: modelData.width ?? 0
                height: modelData.height ?? 0
                // most recently focused on top, floating above tiled
                z: (modelData.floating ? 1000 : 0) - (modelData.focusHistoryID ?? 0)
                appClass: modelData.class ?? ""
                active: modelData.activated
                hair: root.hair
                iconMax: 96 * root.hair
            }
        }
    }
}
