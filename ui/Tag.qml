import QtQuick
import "../config"

// inverted label block; `accent` and `outline` are the two variants
Rectangle {
    id: root

    property alias text: label.text
    property bool accent: false
    property bool outline: false

    implicitWidth: label.implicitWidth + 16
    implicitHeight: 18
    color: outline ? "transparent" : accent ? Tokens.accent : Tokens.inv
    border.width: outline ? 1 : 0
    border.color: Tokens.line3

    Lbl {
        id: label

        anchors.centerIn: parent
        color: root.accent ? Tokens.accentFg : root.outline ? Tokens.fg : Tokens.invFg
        font.weight: Font.DemiBold
    }
}
