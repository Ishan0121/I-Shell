import QtQuick
import Quickshell
import Quickshell.Widgets
import "../config"

// A window drawn as what it is rather than what it shows: a plain block at
// its place and size, the app's icon in the middle. `hair` is the line width
// in this item's own pixels (the deck draws at full size and scales down).
Rectangle {
    id: root

    property string appClass
    property bool active: false
    property real hair: 1
    property real iconMax: 128
    readonly property var entry: DesktopEntries.heuristicLookup(appClass)

    color: active ? Tokens.surface : Tokens.surface2
    border.width: (active ? 2 : 1) * hair
    border.color: active ? Tokens.fg : Tokens.line3

    IconImage {
        anchors.centerIn: parent
        implicitSize: Math.round(Math.max(8, Math.min(Math.min(root.width, root.height) * 0.24, root.iconMax)))
        source: Quickshell.iconPath(root.entry?.icon ?? root.appClass, "application-x-executable")
        asynchronous: true
    }
    Rectangle {
        visible: root.active
        width: 8 * root.hair
        height: width
        color: Tokens.accent
    }
}
