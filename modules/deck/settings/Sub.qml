import QtQuick
import "../../../config"
import "../../../ui"

// a page's sub-heading on a hairline
Item {
    property string en
    property string zh
    property string extra

    implicitHeight: 40

    Row {
        id: leftRow

        anchors.verticalCenter: parent.verticalCenter
        spacing: 10

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 6
            height: 6
            color: Tokens.fg
        }
        Lbl {
            anchors.verticalCenter: parent.verticalCenter
            strong: true
            text: parent.parent.en
        }
        Txt {
            visible: Tokens.zh
            anchors.verticalCenter: parent.verticalCenter
            text: parent.parent.zh
            color: Tokens.mute
            font.family: Tokens.cjk
            font.pixelSize: 11
        }
    }
    Lbl {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, Math.min(implicitWidth, parent.width - leftRow.width - 16))
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignRight
        text: parent.extra
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Tokens.line2
    }
}
