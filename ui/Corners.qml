import QtQuick
import "../config"

// L-shaped registration marks on the four corners of the parent
Item {
    id: root

    property real len: 10
    property real weight: 1
    property real inset: -1
    property color color: Tokens.fg

    anchors.fill: parent
    anchors.margins: inset

    Repeater {
        model: 8

        Rectangle {
            required property int index
            readonly property bool horiz: index % 2 === 0
            readonly property bool atRight: Math.floor(index / 2) % 2 === 1
            readonly property bool atBottom: index >= 4

            x: atRight ? root.width - width : 0
            y: atBottom ? root.height - height : 0
            width: horiz ? root.len : root.weight
            height: horiz ? root.weight : root.len
            color: root.color
        }
    }
}
