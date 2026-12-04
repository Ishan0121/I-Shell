import QtQuick
import "../config"

// ROLL: each digit on its own strip; other characters stay put. Strips keep
// their delegate while the string keeps its shape, so a change animates.
Row {
    id: root

    property string value: "00"
    property string family: Tokens.display
    property int pixelSize: 14
    property int weight: Font.Normal
    property color color: Tokens.fg
    readonly property real cellH: Math.ceil(metrics.height)
    // advanceWidth() is a call, so read the font to re-run on a size or family change
    readonly property real digitW: {
        metrics.font;
        return Math.ceil(metrics.advanceWidth("0"));
    }

    FontMetrics {
        id: metrics

        font.family: root.family
        font.pixelSize: root.pixelSize
        font.weight: root.weight
        font.features: ({ "tnum": 1 })
    }

    Repeater {
        model: root.value.length

        Item {
            id: cell

            required property int index
            readonly property string ch: root.value.charAt(index)
            readonly property bool digit: ch >= "0" && ch <= "9"

            width: digit ? root.digitW : glyph.implicitWidth
            height: root.cellH
            clip: digit

            Text {
                id: glyph

                visible: !cell.digit
                text: cell.ch
                color: root.color
                renderType: Text.NativeRendering
                font: metrics.font
            }

            Column {
                visible: cell.digit
                y: cell.digit ? -Number(cell.ch) * root.cellH : 0

                Behavior on y {
                    NumberAnimation {
                        duration: Tokens.ms(460)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.ease
                    }
                }

                Repeater {
                    model: 10

                    Text {
                        required property int index

                        width: root.digitW
                        height: root.cellH
                        horizontalAlignment: Text.AlignHCenter
                        text: index
                        color: root.color
                        renderType: Text.NativeRendering
                        font: metrics.font
                    }
                }
            }
        }
    }
}
