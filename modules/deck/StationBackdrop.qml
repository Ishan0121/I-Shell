import QtQuick
import "../../config"
import "../../ui"

// What the stations stand on instead of the table's grid: rulers along the
// top and left edges, registration marks in the corners and the station's
// name as a faint outline cropped by the bottom edge. Everything sits in the
// margins or below the content's contrast, so it never runs through text.
// It draws in when a station opens and holds still after that.
Item {
    id: root

    property string word
    property string code
    property real k: 0

    opacity: Math.min(1, k * 1.4)
    visible: k > 0

    // top ruler: a tick every 20 px, every 160 a longer one with its offset
    Item {
        width: root.width * Math.min(1, root.k * 1.25)
        height: 26
        clip: true

        Repeater {
            model: Math.max(0, Math.ceil(root.width / 20))

            Rectangle {
                required property int index
                readonly property bool major: index % 8 === 0

                x: index * 20
                width: 1
                height: major ? 14 : 6
                color: major ? Tokens.line3 : Tokens.line2

                Lbl {
                    visible: parent.major && parent.index > 0
                    x: 4
                    y: 6
                    text: String(parent.index * 20).padStart(4, "0")
                    size: 8
                }
            }
        }
    }

    // left ruler
    Item {
        width: 26
        height: root.height * Math.min(1, root.k * 1.25)
        clip: true

        Repeater {
            model: Math.max(0, Math.ceil(root.height / 20))

            Rectangle {
                required property int index
                readonly property bool major: index % 8 === 0

                y: index * 20
                width: major ? 14 : 6
                height: 1
                color: major ? Tokens.line3 : Tokens.line2
            }
        }
    }

    // registration marks
    Repeater {
        model: 4

        Item {
            required property int index
            readonly property bool atRight: index % 2 === 1
            readonly property bool atBottom: index >= 2

            x: atRight ? root.width - 16 - 28 : 16
            y: atBottom ? root.height - 16 - 28 : 16
            width: 28
            height: 28

            Rectangle {
                x: parent.atRight ? parent.width - width : 0
                y: parent.atBottom ? parent.height - 1 : 0
                width: parent.width * root.k
                height: 1
                color: Tokens.line3
            }
            Rectangle {
                x: parent.atRight ? parent.width - 1 : 0
                y: parent.atBottom ? parent.height - height : 0
                width: 1
                height: parent.height * root.k
                color: Tokens.line3
            }
        }
    }

    // the station's code, under the top-right mark
    Lbl {
        anchors.right: parent.right
        anchors.rightMargin: 52
        y: 20
        text: `STN ${root.code} · ${root.word}`
        size: 8
    }

    // the name, outlined, rising into the bottom edge as the station opens
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 40
        y: root.height - 0.6 * font.pixelSize + 60 * (1 - root.k)
        text: root.word
        color: "transparent"
        style: Text.Outline
        styleColor: Tokens.line2
        font.family: Tokens.display
        font.weight: Tokens.heavy
        font.pixelSize: 460
        renderType: Text.QtRendering
    }
}
