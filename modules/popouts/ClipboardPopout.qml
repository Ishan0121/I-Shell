import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../config"
import "../../services"
import "../../components"
import "../../ui"

// Compact Rail clipboard popout: recent history with click-to-copy, item
// removal, and a top-corner maximize button to open the full ClipWindow.
ColumnLayout {
    id: root

    property string screenName: ""
    readonly property var recentEntries: Clipboard.entries.slice(0, 25)

    width: Config.popouts.width + 20
    spacing: 8

    Component.onCompleted: Clipboard.refresh()

    function kindTag(e): string {
        return ({ text: "TXT", link: "URL", file: "FILE", colour: "CLR", image: "IMG" })[e?.kind] ?? "TXT";
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Tag {
            Layout.alignment: Qt.AlignVCenter
            text: "CLIPBOARD"
        }

        Lbl {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: `${Clipboard.entries.length} ITEMS`
        }

        IconButton {
            Layout.alignment: Qt.AlignVCenter
            icon: "open_in_full"
            size: 28
            iconSize: Config.iconSize - 4
            onClicked: {
                Requests.closePopouts();
                Clipboard.show(root.screenName);
            }
        }
    }

    Rectangle {
        visible: !Clipboard.available || Clipboard.entries.length === 0
        Layout.fillWidth: true
        implicitHeight: 110
        color: "transparent"
        border.width: 1
        border.color: Tokens.line2

        Column {
            anchors.centerIn: parent
            width: Math.max(120, parent.width - 24)
            spacing: 6

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                text: !Clipboard.available ? "content_paste_off" : "content_paste"
                color: Tokens.mute
                font.pixelSize: 24
            }

            Lbl {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: !Clipboard.available ? "CLIPBOARD UNAVAILABLE — INSTALL CLIPHIST & WL-CLIPBOARD" : "NO CLIPBOARD HISTORY YET"
            }
        }
    }

    ListView {
        id: clipList

        visible: Clipboard.available && Clipboard.entries.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(360, contentHeight)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        spacing: 4
        model: root.recentEntries

        delegate: Rectangle {
            id: row

            required property var modelData

            width: clipList.width
            height: 46
            color: rowHov.hovered ? Tokens.surface2 : "transparent"
            border.width: 1
            border.color: rowHov.hovered ? Tokens.line3 : Tokens.line

            HoverHandler {
                id: rowHov
            }

            MouseArea {
                anchors.fill: parent
                z: 0
                onClicked: {
                    Clipboard.copy(row.modelData);
                    Requests.closePopouts();
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 6
                z: 1
                spacing: 8

                Rectangle {
                    id: kindBox

                    property string decodedId: ""

                    function decodeThumb(): void {
                        if (row.modelData?.kind !== "image") {
                            thumb.source = "";
                            decodedId = "";
                            return;
                        }
                        if (decodedId === row.modelData.id)
                            return;
                        thumb.source = "";
                        decodedId = row.modelData.id;
                        decodeProc.exec(Clipboard.decodeCommand(row.modelData.id));
                    }

                    Layout.preferredWidth: row.modelData?.kind === "image" ? 48 : 36
                    Layout.preferredHeight: row.modelData?.kind === "image" ? 32 : 20
                    color: row.modelData?.kind === "colour" ? row.modelData.preview.trim() : Tokens.inv
                    border.width: row.modelData?.kind === "colour" || row.modelData?.kind === "image" ? 1 : 0
                    border.color: Tokens.line2
                    clip: true

                    Component.onCompleted: decodeThumb()

                    Connections {
                        target: row

                        function onModelDataChanged(): void {
                            kindBox.decodeThumb();
                        }
                    }

                    Lbl {
                        visible: row.modelData?.kind !== "image" && row.modelData?.kind !== "colour"
                        anchors.centerIn: parent
                        text: root.kindTag(row.modelData)
                        color: Tokens.invFg
                        font.weight: Font.DemiBold
                        size: 9
                    }

                    Image {
                        id: thumb

                        visible: row.modelData?.kind === "image"
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize: Qt.size(96, 64)
                    }

                    Process {
                        id: decodeProc

                        stdout: StdioCollector {
                            onStreamFinished: {
                                if (text.trim())
                                    thumb.source = "file://" + text.trim();
                            }
                        }
                    }
                }

                Txt {
                    Layout.fillWidth: true
                    text: row.modelData?.kind === "image"
                        ? `${row.modelData.format} · ${row.modelData.w}×${row.modelData.h} · ${row.modelData.size}`
                        : (row.modelData?.preview ?? "").replace(/\s+/g, " ")
                    color: Tokens.fg
                    font.family: row.modelData?.kind === "text" ? Tokens.body : Tokens.mono
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                Icon {
                    visible: rowHov.hovered
                    text: "content_copy"
                    color: Tokens.mute
                    font.pixelSize: 14
                }

                Rectangle {
                    id: removeBtn

                    z: 2
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    color: rmHov.hovered ? Tokens.inv : "transparent"

                    Icon {
                        anchors.centerIn: parent
                        text: "close"
                        color: rmHov.hovered ? Tokens.invFg : Tokens.mute
                        font.pixelSize: 15
                    }

                    HoverHandler {
                        id: rmHov
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: Clipboard.remove(row.modelData)
                    }
                }
            }
        }
    }
}
