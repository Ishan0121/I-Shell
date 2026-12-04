import QtQuick
import "../config"

Text {
    property bool fill: false
    property int weight: 300

    color: Tokens.fg
    font.family: Tokens.icons
    font.pixelSize: 20
    font.variableAxes: ({ "FILL": fill ? 1 : 0, "wght": weight })
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
}
