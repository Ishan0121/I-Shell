import QtQuick
import "../config"

// an outlined button; `primary` fills it with ink, hover inverts either
Rectangle {
    id: btn

    property string text
    property string icon
    property bool primary: false
    property bool picked: false
    // a surface with a palette of its own (a critical notification) sets these
    property color fg: Tokens.fg
    property color line: Tokens.line3
    property color fill: Tokens.inv
    property color fillFg: Tokens.invFg
    signal clicked

    readonly property bool lit: hov.hovered || picked

    implicitWidth: row.implicitWidth + 26
    implicitHeight: 32
    opacity: enabled ? 1 : 0.4
    color: primary ? (hov.hovered ? Tokens.accent : fill) : lit ? fill : "transparent"
    border.width: primary || lit ? 0 : 1
    border.color: line

    Row {
        id: row

        anchors.centerIn: parent
        spacing: 8

        Icon {
            visible: btn.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: btn.icon
            font.pixelSize: 16
            color: label.color
        }
        Lbl {
            id: label

            anchors.verticalCenter: parent.verticalCenter
            text: btn.text
            font.weight: Font.DemiBold
            color: btn.primary && hov.hovered ? Tokens.accentFg : btn.primary || btn.lit ? btn.fillFg : btn.fg
        }
    }
    HoverHandler {
        id: hov
    }
    MouseArea {
        anchors.fill: parent
        enabled: btn.enabled
        onClicked: btn.clicked()
    }
}
