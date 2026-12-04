import QtQuick
import QtQuick.Window
import "../config"

// one device pixel thick at any scale
Rectangle {
    property bool vertical: false
    readonly property real px: 1 / Screen.devicePixelRatio

    implicitWidth: vertical ? px : 0
    implicitHeight: vertical ? 0 : px
    color: Tokens.line2
}
