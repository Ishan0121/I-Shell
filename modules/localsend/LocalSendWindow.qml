import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// Custom LocalSend window in I-Shell's Swiss/lab design language.
// Discovers LocalSend peers on the LAN, sends files or text/clipboard,
// receives incoming transfers, and shows transfer history.
Scope {
    id: root

    Variants {
        model: LocalSend.open ? Quickshell.screens : []

        delegate: PanelWindow {
            id: win

            required property ShellScreen modelData
            readonly property bool onScreen: LocalSend.targetScreen !== "" ? modelData.name === LocalSend.targetScreen : (Compositor.monitorFor(modelData)?.focused ?? false)
            readonly property bool isActive: LocalSend.open && onScreen

            screen: modelData
            visible: isActive
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            WlrLayershell.namespace: "i-shell-localsend"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: isActive ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            WlrLayershell.exclusionMode: ExclusionMode.Ignore

            onIsActiveChanged: {
                if (isActive) {
                    ShellState.touchScreen(modelData.name);
                    keyHost.forceActiveFocus();
                }
            }

            Item {
                id: keyHost

                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: LocalSend.hide()
            }

            Rectangle {
                anchors.fill: parent
                color: Tokens.alpha(Tokens.bg, 0.72)

                MouseArea {
                    anchors.fill: parent
                    onClicked: LocalSend.hide()
                }
            }

            Rectangle {
                id: card

                readonly property real cardW: Math.min(980, Math.max(540, win.width - 140))
                readonly property real cardH: Math.min(680, Math.max(420, win.height - 140))

                anchors.centerIn: parent
                width: cardW
                height: cardH
                color: Tokens.surface
                border.width: 1
                border.color: Tokens.line3

                MouseArea { anchors.fill: parent }

                Column {
                    anchors.fill: parent
                    anchors.margins: 28
                    spacing: 16

                    // Header
                    Item {
                        width: parent.width
                        height: 38

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 12

                            Tag { anchors.verticalCenter: parent.verticalCenter; text: "LOCALSEND" }
                            Txt {
                                anchors.verticalCenter: parent.verticalCenter
                                text: `${LocalSend.aliasName.toUpperCase()}${LocalSend.localIp ? " · " + LocalSend.localIp : ""}`
                                color: Tokens.fg
                                font.family: Tokens.display
                                font.weight: Tokens.bold
                                font.pixelSize: 17
                                font.letterSpacing: 1.4
                            }
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Btn {
                                text: LocalSend.serving ? `RX :${LocalSend.port}` : "START RX"
                                icon: LocalSend.serving ? "sensors" : "sensors_off"
                                picked: LocalSend.serving
                                onClicked: LocalSend.toggleServer()
                            }
                            Btn {
                                text: LocalSend.scanning ? "SCANNING..." : "RESCAN"
                                icon: "refresh"
                                onClicked: LocalSend.scan()
                            }
                            Btn {
                                text: "ESC · CLOSE"
                                icon: "close"
                                onClicked: LocalSend.hide()
                            }
                        }
                    }

                    Rectangle { width: parent.width; height: 1; color: Tokens.line3 }

                    // Two-column body: Peers on left, Send & History on right
                    Row {
                        width: parent.width
                        height: parent.height - 74
                        spacing: 20

                        // Left: Discovered Peers
                        Column {
                            width: Math.floor((parent.width - 20) * 0.42)
                            height: parent.height
                            spacing: 10

                            Item {
                                width: parent.width
                                height: 22

                                Lbl { anchors.verticalCenter: parent.verticalCenter; strong: true; text: "NEARBY DEVICES" }
                                Lbl { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: `${LocalSend.peers.length} FOUND`; color: Tokens.accent; size: 9 }
                            }

                            Flickable {
                                width: parent.width
                                height: parent.height - 32
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                contentWidth: width
                                contentHeight: peerCol.implicitHeight + 8

                                Column {
                                    id: peerCol

                                    width: parent.width
                                    spacing: 8

                                    Lbl {
                                        visible: LocalSend.peers.length === 0
                                        width: parent.width
                                        topPadding: 14
                                        text: LocalSend.scanning ? "SCANNING LAN :53317..." : "NO PEERS FOUND · OPEN LOCALSEND ON TARGET DEVICE & RESCAN"
                                        wrapMode: Text.WordWrap
                                        color: Tokens.mute
                                        size: 10
                                    }

                                    Repeater {
                                        model: LocalSend.peers

                                        Rectangle {
                                            id: peerCard

                                            required property var modelData
                                            readonly property bool sel: LocalSend.selectedPeer?.ip === modelData.ip

                                            width: parent.width
                                            height: 62
                                            color: sel ? Tokens.inv : peerHov.hovered ? Tokens.surface2 : "transparent"
                                            border.width: 1
                                            border.color: sel ? Tokens.accent : Tokens.line2

                                            Row {
                                                anchors.fill: parent
                                                anchors.margins: 12
                                                spacing: 12

                                                Icon {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: peerCard.modelData.deviceType === "mobile" ? "smartphone" : "computer"
                                                    font.pixelSize: 22
                                                    color: peerCard.sel ? Tokens.accent : Tokens.fg
                                                }

                                                Column {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: Math.max(0, parent.width - 42)
                                                    spacing: 2

                                                    Txt {
                                                        width: parent.width
                                                        elide: Text.ElideRight
                                                        text: peerCard.modelData.alias || peerCard.modelData.ip
                                                        color: peerCard.sel ? Tokens.invFg : Tokens.fg
                                                        font.family: Tokens.display
                                                        font.weight: Tokens.bold
                                                        font.pixelSize: 14
                                                    }
                                                    Lbl {
                                                        width: parent.width
                                                        elide: Text.ElideRight
                                                        text: `${peerCard.modelData.deviceModel || "Device"} · ${peerCard.modelData.ip}`
                                                        color: peerCard.sel ? Tokens.invMute : Tokens.mute
                                                        size: 9
                                                    }
                                                }
                                            }

                                            HoverHandler { id: peerHov }
                                            MouseArea {
                                                anchors.fill: parent
                                                onClicked: LocalSend.selectedPeer = peerCard.modelData
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Right: Send File / Text + Transfer History
                        Column {
                            width: Math.ceil((parent.width - 20) * 0.58)
                            height: parent.height
                            spacing: 12

                            Lbl {
                                strong: true
                                text: LocalSend.selectedPeer ? `TARGET · ${String(LocalSend.selectedPeer.alias || LocalSend.selectedPeer.ip).toUpperCase()}` : "SELECT A DEVICE TO SEND"
                                color: LocalSend.selectedPeer ? Tokens.accent : Tokens.mute
                            }

                            // Send text / clipboard
                            Row {
                                width: parent.width
                                spacing: 8

                                Rectangle {
                                    width: Math.max(120, parent.width - 116)
                                    height: 36
                                    color: Tokens.surface2
                                    border.width: 1
                                    border.color: msgInput.activeFocus ? Tokens.accent : Tokens.line2

                                    TextInput {
                                        id: msgInput

                                        anchors.fill: parent
                                        anchors.margins: 8
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: Tokens.fg
                                        font.family: Tokens.mono
                                        font.pixelSize: 12
                                        onAccepted: {
                                            LocalSend.sendText(text);
                                            text = "";
                                        }

                                        Lbl {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            visible: !msgInput.text
                                            text: "TYPE OR PASTE TEXT / URL TO SEND..."
                                            color: Tokens.mute
                                            size: 9
                                        }
                                    }
                                }

                                Btn {
                                    width: 108
                                    text: "SEND TEXT"
                                    icon: "send"
                                    enabled: !LocalSend.busy && LocalSend.selectedPeer !== null
                                    onClicked: {
                                        LocalSend.sendText(msgInput.text);
                                        msgInput.text = "";
                                    }
                                }
                            }

                            // Built-in File & Folder Picker
                            Row {
                                width: parent.width
                                spacing: 6

                                Btn {
                                    text: "UP"
                                    icon: "arrow_upward"
                                    onClicked: LocalSend.goUp()
                                }
                                Btn {
                                    text: "HOME"
                                    onClicked: LocalSend.browse(Quickshell.env("HOME") || "/")
                                }
                                Btn {
                                    text: "DOWNLOADS"
                                    onClicked: LocalSend.browse((Quickshell.env("HOME") || "") + "/Downloads")
                                }
                                Btn {
                                    text: "PICTURES"
                                    onClicked: LocalSend.browse((Quickshell.env("HOME") || "") + "/Pictures")
                                }
                                Btn {
                                    text: LocalSend.busy ? "SENDING..." : `SEND (${LocalSend.selectedFiles.length})`
                                    icon: "upload_file"
                                    primary: LocalSend.selectedFiles.length > 0
                                    enabled: !LocalSend.busy && LocalSend.selectedPeer !== null && LocalSend.selectedFiles.length > 0
                                    onClicked: LocalSend.sendSelected()
                                }
                            }

                            Lbl {
                                width: parent.width
                                elide: Text.ElideMiddle
                                text: LocalSend.browseDir
                                color: Tokens.mute
                                size: 9
                            }

                            Flickable {
                                width: parent.width
                                height: Math.max(120, parent.height - 270)
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                contentWidth: width
                                contentHeight: fileCol.implicitHeight + 8

                                Column {
                                    id: fileCol

                                    width: parent.width
                                    spacing: 4

                                    Repeater {
                                        model: LocalSend.browseEntries

                                        Rectangle {
                                            id: fRow

                                            required property var modelData
                                            readonly property bool sel: !modelData.isDir && LocalSend.selectedFiles.includes(modelData.path)

                                            width: parent.width
                                            height: 30
                                            color: sel ? Tokens.inv : fHov.hovered ? Tokens.surface2 : "transparent"
                                            border.width: 1
                                            border.color: sel ? Tokens.accent : Tokens.line

                                            Row {
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 8
                                                spacing: 8

                                                Icon {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: fRow.modelData.isDir ? "folder" : (fRow.sel ? "check_box" : "draft")
                                                    font.pixelSize: 15
                                                    color: fRow.modelData.isDir ? Tokens.accent : (fRow.sel ? Tokens.accent : Tokens.mute)
                                                }
                                                Txt {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: Math.max(0, parent.width - 78)
                                                    elide: Text.ElideRight
                                                    text: fRow.modelData.name
                                                    color: fRow.sel ? Tokens.invFg : Tokens.fg
                                                    font.family: Tokens.body
                                                    font.pixelSize: 11
                                                }
                                                Lbl {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: fRow.modelData.isDir ? "DIR" : (fRow.modelData.size > 1048576 ? `${(fRow.modelData.size / 1048576).toFixed(1)}M` : `${Math.max(1, Math.round(fRow.modelData.size / 1024))}K`)
                                                    color: fRow.sel ? Tokens.invMute : Tokens.mute
                                                    size: 8
                                                }
                                            }

                                            HoverHandler { id: fHov }
                                            MouseArea {
                                                anchors.fill: parent
                                                onClicked: {
                                                    if (fRow.modelData.isDir)
                                                        LocalSend.browse(fRow.modelData.path);
                                                    else
                                                        LocalSend.toggleFile(fRow.modelData.path);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle { width: parent.width; height: 1; color: Tokens.line }

                            Item {
                                width: parent.width
                                height: 22

                                Lbl { anchors.verticalCenter: parent.verticalCenter; strong: true; text: "TRANSFER LOG" }
                                Btn {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "OPEN DOWNLOADS"
                                    icon: "folder_open"
                                    onClicked: Quickshell.execDetached(["xdg-open", LocalSend.downloadDir.replace(/^~/, Quickshell.env("HOME") || "")])
                                }
                            }

                            Flickable {
                                width: parent.width
                                height: 96
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                contentWidth: width
                                contentHeight: histCol.implicitHeight + 8

                                Column {
                                    id: histCol

                                    width: parent.width
                                    spacing: 6

                                    Lbl {
                                        visible: LocalSend.history.length === 0
                                        text: "NO TRANSFERS THIS SESSION"
                                        color: Tokens.mute
                                        size: 9
                                    }

                                    Repeater {
                                        model: LocalSend.history

                                        Rectangle {
                                            required property var modelData

                                            width: parent.width
                                            height: 40
                                            color: Tokens.surface2
                                            border.width: 1
                                            border.color: Tokens.line

                                            Row {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 10
                                                spacing: 10

                                                Icon {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: modelData.dir === "in" ? "south_west" : modelData.dir === "out" ? "north_east" : "error"
                                                    font.pixelSize: 15
                                                    color: modelData.dir === "err" ? Tokens.warn : Tokens.accent
                                                }
                                                Column {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: Math.max(0, parent.width - 76)
                                                    spacing: 1

                                                    Txt {
                                                        width: parent.width
                                                        elide: Text.ElideRight
                                                        text: modelData.label
                                                        color: Tokens.fg
                                                        font.family: Tokens.body
                                                        font.pixelSize: 11
                                                    }
                                                    Lbl {
                                                        width: parent.width
                                                        elide: Text.ElideRight
                                                        text: modelData.detail
                                                        color: Tokens.mute
                                                        size: 8
                                                    }
                                                }
                                                Lbl {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: modelData.time
                                                    color: Tokens.mute
                                                    size: 9
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
