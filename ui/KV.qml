import QtQuick
import "../config"

// one key and its value on a hairline
Item {
    property string k
    property string v
    property bool mono: true

    implicitHeight: 38

    Lbl {
        anchors.verticalCenter: parent.verticalCenter
        text: parent.k
    }
    Txt {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, parent.width - 160)
        horizontalAlignment: Text.AlignRight
        text: parent.v
        font.family: parent.mono ? Tokens.mono : Tokens.display
        font.pixelSize: 13
        elide: Text.ElideMiddle
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Tokens.line
    }
}
