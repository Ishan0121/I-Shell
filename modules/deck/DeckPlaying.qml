import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import "../../config"
import "../../services"
import "../../ui"

// the south-east card: the active player, with its controls
Rectangle {
    id: root

    readonly property MprisPlayer player: Players.active
    property real progress: 0
    readonly property bool compactCard: root.height < 126
    readonly property int pad: compactCard ? 10 : 14
    readonly property int btnSize: compactCard ? 26 : 32
    readonly property int artSize: Math.min(104, Math.max(64, root.height - pad * 2))
    signal opened

    function syncProgress(): void {
        if (player && player.length > 0)
            progress = Math.max(0, Math.min(1, player.position / player.length));
        else
            progress = 0;
    }

    onPlayerChanged: syncProgress()
    Component.onCompleted: syncProgress()

    color: Tokens.surface
    border.width: 1
    border.color: Tokens.line2

    Corners {}

    // the card itself opens the player; the controls sit above this
    MouseArea {
        anchors.fill: parent
        z: 0
        onClicked: root.opened()
    }

    // MPRIS reports the position only when asked; ask while on screen
    Timer {
        interval: 1000
        running: root.visible && (root.player?.isPlaying ?? false)
        repeat: true
        triggeredOnStart: true
        onTriggered: root.syncProgress()
    }

    Connections {
        target: root.player

        function onPostTrackChanged(): void {
            root.syncProgress();
        }
    }

    Rectangle {
        id: art

        x: root.pad
        anchors.verticalCenter: parent.verticalCenter
        width: root.artSize
        height: root.artSize
        color: Tokens.inv

        Icon {
            visible: cover.status !== Image.Ready
            anchors.centerIn: parent
            text: "album"
            font.pixelSize: Math.round(root.artSize * 0.42)
            color: Tokens.invFg
        }

        Image {
            id: cover

            anchors.fill: parent
            source: root.player?.trackArtUrl ?? ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(208, 208)
        }
    }

    ColumnLayout {
        z: 1
        anchors.left: art.right
        anchors.leftMargin: root.compactCard ? 10 : 14
        anchors.right: parent.right
        anchors.rightMargin: root.pad
        anchors.top: parent.top
        anchors.topMargin: root.pad
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.pad
        spacing: root.compactCard ? 2 : 4

        Lbl {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: `NOW PLAYING · ${(root.player?.identity ?? "").toUpperCase()}`
        }

        Txt {
            Layout.fillWidth: true
            text: root.player?.trackTitle || "Nothing playing"
            font.family: Tokens.display
            font.weight: Tokens.bold
            font.pixelSize: root.compactCard ? 13 : 15
            maximumLineCount: 1
            elide: Text.ElideRight
        }

        Lbl {
            visible: !root.compactCard
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: root.player?.trackArtist || "—"
        }

        Item {
            visible: !root.compactCard
            Layout.fillHeight: true
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 3
            color: Tokens.line2

            Rectangle {
                width: parent.width * root.progress
                height: parent.height
                color: Tokens.fg
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    {
                        icon: "skip_previous",
                        primary: false,
                        can: root.player?.canGoPrevious ?? false,
                        fn: () => root.player?.previous()
                    },
                    {
                        icon: root.player?.isPlaying ? "pause" : "play_arrow",
                        primary: true,
                        can: root.player?.canTogglePlaying ?? false,
                        fn: () => root.player?.togglePlaying()
                    },
                    {
                        icon: "skip_next",
                        primary: false,
                        can: root.player?.canGoNext ?? false,
                        fn: () => root.player?.next()
                    }
                ]

                Rectangle {
                    required property var modelData

                    Layout.preferredWidth: root.btnSize
                    Layout.preferredHeight: root.btnSize
                    enabled: modelData.can
                    opacity: enabled ? 1 : 0.35
                    color: modelData.primary ? (ctlHov.hovered ? Tokens.accent : Tokens.inv) : (ctlHov.hovered ? Tokens.inv : "transparent")
                    border.width: modelData.primary || ctlHov.hovered ? 0 : 1
                    border.color: Tokens.line2

                    Icon {
                        anchors.centerIn: parent
                        text: parent.modelData.icon
                        font.pixelSize: root.compactCard ? 16 : 18
                        color: parent.modelData.primary ? (ctlHov.hovered ? Tokens.accentFg : Tokens.invFg) : (ctlHov.hovered ? Tokens.invFg : Tokens.fg)
                    }

                    HoverHandler {
                        id: ctlHov
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: parent.enabled
                        onClicked: parent.modelData.fn()
                    }
                }
            }

            Item {
                Layout.fillWidth: true
            }

            Lbl {
                visible: root.width >= 330 && !root.compactCard
                text: "⇧↓"
            }
        }
    }
}
