import QtQuick
import Quickshell.Services.Mpris
import "../../config"
import "../../services"
import "../../ui"

Rectangle {
    id: root

    readonly property MprisPlayer player: Players.active
    property real progress: 0
    property bool compact: false

    width: compact ? 420 : 640
    height: compact ? 84 : 120
    color: Tokens.surface
    border.width: 1
    border.color: Tokens.line2

    // the position is only reported when asked; ask while on screen
    Timer {
        interval: 1000
        running: root.visible && (root.player?.isPlaying ?? false)
        repeat: true
        triggeredOnStart: true
        onTriggered: root.progress = root.player && root.player.length > 0 ? root.player.position / root.player.length : 0
    }

    Rectangle {
        id: art

        width: root.compact ? 84 : 120
        height: root.compact ? 84 : 120
        color: Tokens.inv

        Image {
            anchors.fill: parent
            source: root.player?.trackArtUrl ?? ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(240, 240)
        }
    }

    Column {
        x: art.width + 22
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - art.width - controls.width - 60
        spacing: 4

        Lbl {
            text: `NOW PLAYING · ${(root.player?.identity ?? "").toUpperCase()}`
        }
        Txt {
            width: parent.width
            elide: Text.ElideRight
            text: root.player?.trackTitle ?? ""
            font.family: Tokens.display
            font.weight: Tokens.bold
            font.pixelSize: root.compact ? 16 : 22
        }
        Lbl {
            width: parent.width
            elide: Text.ElideRight
            text: root.player?.trackArtist ?? ""
        }
        Rectangle {
            width: parent.width
            height: 2
            color: Tokens.line2

            Rectangle {
                width: parent.width * root.progress
                height: 2
                color: Tokens.fg
            }
        }
    }

    Row {
        id: controls

        anchors.right: parent.right
        anchors.rightMargin: 20
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Repeater {
            model: [["skip_previous", () => root.player?.previous()], [root.player?.isPlaying ? "pause" : "play_arrow", () => root.player?.togglePlaying()], ["skip_next", () => root.player?.next()]]

            Rectangle {
                required property var modelData

                width: 40
                height: 40
                color: hov.hovered ? Tokens.inv : "transparent"
                border.width: hov.hovered ? 0 : 1
                border.color: Tokens.line2

                Icon {
                    anchors.centerIn: parent
                    text: parent.modelData[0]
                    color: hov.hovered ? Tokens.invFg : Tokens.fg
                }
                HoverHandler {
                    id: hov
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: parent.modelData[1]()
                }
            }
        }
    }
}
