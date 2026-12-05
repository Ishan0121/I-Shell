import QtQuick
import "../../../config"
import "../../../ui"

// a page's sub-heading on a hairline
Item {
    id: root

    property string en
    property string zh
    property string extra
    property bool resettable: false
    signal reset()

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
    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 12

        Lbl {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, Math.min(implicitWidth, root.width - leftRow.width - (resetPill.visible ? resetPill.width + 28 : 16)))
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignRight
            text: root.extra
        }

        Rectangle {
            id: resetPill

            visible: root.resettable
            anchors.verticalCenter: parent.verticalCenter
            width: rstRow.implicitWidth + 12
            height: 20
            color: rstHov.hovered ? Tokens.alpha(Tokens.warn, 0.14) : "transparent"
            border.width: 1
            border.color: rstHov.hovered ? Tokens.warn : Tokens.line2

            Row {
                id: rstRow

                anchors.centerIn: parent
                spacing: 4

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "restart_alt"
                    font.pixelSize: 12
                    color: rstHov.hovered ? Tokens.warn : Tokens.mute
                }
                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "RESET"
                    size: 8
                    color: rstHov.hovered ? Tokens.warn : Tokens.mute
                }
            }

            HoverHandler { id: rstHov }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.reset()
            }
        }
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Tokens.line2
    }
}
