import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../config"
import "../../services"
import "../../ui"

// SUPER+V: the clipboard history as an archive on the focused monitor. The
// list on the left, the selected entry in full on the right — text with its
// line numbers, a link large, a colour as a swatch, an image measured on
// rulers. Enter pastes into the window that had focus, Shift+Enter only
// copies; typing filters, Tab changes the kind shown.
Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
        id: root

        required property ShellScreen modelData
        readonly property bool onScreen: Clipboard.targetScreen !== "" ? modelData.name === Clipboard.targetScreen : (Compositor.monitorFor(modelData)?.focused ?? false)
        readonly property bool isActive: Clipboard.open && onScreen
        readonly property var cur: Clipboard.current
        readonly property real panelW: Math.max(560, Math.min(1760, width - 160))
        readonly property real panelH: Math.max(420, Math.min(940, height - 160))
        readonly property real listW: Math.round(panelW * 0.4)
        property bool up: false

        screen: modelData

    function p3(n: int): string {
        return String(n).padStart(3, "0");
    }

    function kindTag(e): string {
        return ({ text: "TXT", link: "URL", file: "FILE", colour: "CLR", image: "IMG" })[e?.kind] ?? "TXT";
    }

    onIsActiveChanged: {
        if (isActive) {
            ShellState.touchScreen(modelData.name);
            up = true;
            veil.opacity = 1;
            panel.show(300);
            keys.forceActiveFocus();
            Qt.callLater(() => keys.forceActiveFocus());
        } else if (up) {
            veil.opacity = 0;
            panel.hide(180);
        }
    }

    visible: up
    WlrLayershell.namespace: "i-shell-clipboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: isActive ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Rectangle {
        id: veil

        anchors.fill: parent
        color: Tokens.alpha(Tokens.sunk, 0.72)
        opacity: 0

        Behavior on opacity {
            NumberAnimation {
                duration: Tokens.ms(140)
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Clipboard.hide()
    }

    Wipe {
        id: panel

        dir: "down"
        progress: 0
        x: Math.round((root.width - root.panelW) / 2)
        y: Math.round((root.height - root.panelH) / 2)
        width: root.panelW
        height: root.panelH
        onFinished: if (!root.isActive) root.up = false

        Rectangle {
            anchors.fill: parent
            color: Tokens.bg
            border.width: 1
            border.color: Tokens.line3

            MouseArea {
                anchors.fill: parent
            }
            Corners {
                inset: -10
                len: 20
            }
        }

        // ── header ──
        Item {
            id: head

            x: 28
            width: parent.width - 56
            height: 64

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                Tag {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "CLIPBOARD"
                }
                Txt {
                    visible: Tokens.zh
                    anchors.verticalCenter: parent.verticalCenter
                    text: "剪貼簿"
                    color: Tokens.mute
                    font.family: Tokens.cjk
                    font.pixelSize: 11
                }
                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${root.p3(Clipboard.entries.length)} ENTRIES · CLIPHIST`
                }
            }
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Repeater {
                    model: Clipboard.filters

                    Rectangle {
                        id: chip

                        required property string modelData
                        readonly property bool on: Clipboard.filter === modelData

                        width: chipRow.implicitWidth + 22
                        height: 28
                        color: on ? Tokens.inv : chipHov.hovered ? Tokens.surface2 : "transparent"
                        border.width: on ? 0 : 1
                        border.color: Tokens.line2

                        Row {
                            id: chipRow

                            anchors.centerIn: parent
                            spacing: 8

                            Lbl {
                                strong: true
                                text: chip.modelData
                                color: chip.on ? Tokens.invFg : Tokens.fg
                            }
                            Lbl {
                                text: root.p3(Clipboard.count(chip.modelData))
                                color: chip.on ? Tokens.invMute : Tokens.mute
                            }
                        }
                        HoverHandler {
                            id: chipHov
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                Clipboard.filter = chip.modelData;
                                Clipboard.selected = 0;
                            }
                        }
                    }
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Tokens.line3
            }
        }

        // ── the filter line ──
        Item {
            id: search

            x: 28
            y: head.height
            width: root.listW - 28
            height: 60

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32
                    color: Clipboard.query !== "" ? Tokens.accent : "transparent"

                    Txt {
                        anchors.centerIn: parent
                        text: "›"
                        color: Clipboard.query !== "" ? Tokens.accentFg : Tokens.mute
                        font.family: Tokens.mono
                        font.pixelSize: 24
                    }
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Clipboard.query !== ""
                    text: Clipboard.query
                    font.family: Tokens.display
                    font.weight: Tokens.bold
                    font.pixelSize: 22
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10
                    height: 26
                    color: Tokens.accent
                }
                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Clipboard.query === ""
                    text: "TYPE TO FILTER"
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Tokens.line2
            }
        }

        // ── the list ──
        ListView {
            id: list

            x: 28
            y: head.height + search.height + 8
            width: root.listW - 28
            height: panel.height - y - foot.height - 8
            clip: true
            model: Clipboard.shown
            currentIndex: Clipboard.selected
            boundsBehavior: Flickable.StopAtBounds
            highlightFollowsCurrentItem: false
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

            delegate: Rectangle {
                id: row

                required property var modelData
                required property int index
                readonly property bool sel: index === Clipboard.selected

                width: list.width
                height: 60
                color: sel ? Tokens.inv : rowHov.hovered ? Tokens.surface2 : "transparent"

                Rectangle {
                    visible: row.sel
                    width: 5
                    height: parent.height
                    color: Tokens.accent
                }
                Lbl {
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.p3(row.index + 1)
                    color: row.sel ? Tokens.invMute : Tokens.mute
                }
                // the kind: a tag, a swatch for a colour, a thumbnail for an image
                Rectangle {
                    id: kind

                    x: 62
                    anchors.verticalCenter: parent.verticalCenter
                    width: row.modelData.kind === "image" ? 72 : 46
                    height: row.modelData.kind === "image" ? 44 : 20
                    color: row.modelData.kind === "colour" ? row.modelData.preview.trim() : row.sel ? Tokens.invFg : Tokens.inv
                    clip: true

                    Lbl {
                        visible: row.modelData.kind !== "image" && row.modelData.kind !== "colour"
                        anchors.centerIn: parent
                        text: root.kindTag(row.modelData)
                        color: row.sel ? Tokens.inv : Tokens.invFg
                        font.weight: Font.DemiBold
                        size: 9
                    }
                    Image {
                        id: thumb

                        visible: row.modelData.kind === "image"
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize: Qt.size(144, 88)
                    }
                    Process {
                        running: row.modelData.kind === "image"
                        command: Clipboard.decodeCommand(row.modelData.id)
                        stdout: StdioCollector {
                            onStreamFinished: thumb.source = "file://" + text.trim()
                        }
                    }
                }
                Txt {
                    x: kind.x + kind.width + 16
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - 20
                    text: row.modelData.kind === "image" ? `${row.modelData.format} · ${row.modelData.w}×${row.modelData.h} · ${row.modelData.size}` : row.modelData.preview.replace(/\s+/g, " ")
                    color: row.sel ? Tokens.invFg : Tokens.fg
                    font.family: row.modelData.kind === "text" ? Tokens.body : Tokens.mono
                    font.pixelSize: 14
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tokens.line
                }
                HoverHandler {
                    id: rowHov
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: Clipboard.selected = row.index
                    onDoubleClicked: Clipboard.paste(row.modelData)
                }
            }

            Lbl {
                visible: Clipboard.shown.length === 0
                anchors.centerIn: parent
                width: Math.max(120, parent.width - 48)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: !Clipboard.available ? "CLIPBOARD UNAVAILABLE — INSTALL CLIPHIST AND WL-CLIPBOARD" : Clipboard.entries.length ? "NO MATCH" : "NO CLIPBOARD HISTORY YET — COPY TEXT OR AN IMAGE"
            }
        }

        Rectangle {
            x: root.listW + 20
            y: head.height + 20
            width: 1
            height: panel.height - y - foot.height - 20
            color: Tokens.line2
        }

        // ── the selected entry, in full ──
        Item {
            id: view

            x: root.listW + 52
            y: head.height + 24
            width: panel.width - x - 32
            height: panel.height - y - foot.height - 16
            clip: true

            readonly property var e: root.cur
            readonly property var textLines: Clipboard.body.split("\n")

            // header: what it is and its measures
            Row {
                id: what

                width: Math.max(0, view.width - actionsRow.width - 16)
                spacing: 14

                Decode {
                    id: kindTitle

                    target: ({ text: "TEXT", link: "LINK", file: "FILE", colour: "COLOUR", image: "IMAGE" })[view.e?.kind] ?? "—"
                    font.family: Tokens.display
                    font.weight: Tokens.heavy
                    font.pixelSize: 34
                    font.letterSpacing: 2
                }
                Lbl {
                    anchors.baseline: kindTitle.baseline
                    width: Math.max(0, what.width - kindTitle.width - 14)
                    elide: Text.ElideRight
                    text: !view.e ? "" : view.e.kind === "image" ? `${view.e.format} · ${view.e.w} × ${view.e.h} PX · ${view.e.size}` : `${view.textLines.length} LINES · ${Clipboard.body.trim().split(/\s+/).filter(w => w).length} WORDS · ${Clipboard.body.length} CHARS`
                }
            }
            Connections {
                target: Clipboard

                function onCurrentChanged(): void {
                    kindTitle.play();
                    body.opacity = 0;
                    fadeIn.restart();
                    big.source = "";
                    decodeBig.running = false;
                    if (view.e?.kind === "image") {
                        decodeBig.command = Clipboard.decodeCommand(view.e.id);
                        decodeBig.running = true;
                    }
                }
            }
            Row {
                id: actionsRow

                anchors.right: parent.right
                spacing: 8

                Btn {
                    visible: (Config.transfer.provider === "localsend" || AirDrop.available) && view.e !== null
                    text: Config.transfer.provider === "localsend" ? "LOCALSEND" : "AIRDROP"
                    icon: "cell_tower"
                    onClicked: {
                        if (Config.transfer.provider === "localsend") {
                            LocalSend.show(root.modelData.name);
                            if (view.e.preview)
                                LocalSend.sendText(view.e.preview);
                        } else {
                            Clipboard.airdrop(view.e);
                        }
                    }
                }
                Btn {
                    visible: view.e !== null
                    text: "COPY"
                    onClicked: Clipboard.copy(view.e)
                }
                Btn {
                    visible: view.e !== null
                    text: "PASTE"
                    primary: true
                    onClicked: Clipboard.paste(view.e)
                }
            }
            Rectangle {
                y: what.height + 14
                width: parent.width
                height: 1
                color: Tokens.line2
            }

            Item {
                id: body

                y: what.height + 34
                width: parent.width
                height: parent.height - y

                NumberAnimation {
                    id: fadeIn

                    target: body
                    property: "opacity"
                    to: 1
                    duration: Tokens.ms(160)
                }

                // text over several lines: numbered, monospaced, unwrapped
                Column {
                    visible: view.e?.kind === "text" && view.textLines.length > 1
                    width: parent.width

                    Repeater {
                        model: view.e?.kind === "text" ? view.textLines.slice(0, Math.floor(body.height / 24) - 1) : []

                        Item {
                            required property string modelData
                            required property int index

                            width: body.width
                            height: 24

                            Lbl {
                                width: 44
                                horizontalAlignment: Text.AlignRight
                                anchors.verticalCenter: parent.verticalCenter
                                text: String(parent.index + 1)
                            }
                            Txt {
                                x: 64
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 64
                                text: parent.modelData.replace(/\t/g, "    ")
                                font.family: Tokens.mono
                                font.pixelSize: 14
                            }
                        }
                    }
                    Lbl {
                        readonly property int rest: view.textLines.length - Math.floor(body.height / 24) + 1

                        visible: rest > 0
                        x: 64
                        topPadding: 6
                        text: `… ${rest} MORE LINES`
                    }
                }

                // a line of prose: large and wrapped
                Txt {
                    visible: view.e?.kind === "text" && view.textLines.length <= 1
                    width: parent.width
                    // a hidden Text still lays its text out when its height is read
                    text: visible ? Clipboard.body : ""
                    font.family: Tokens.display
                    font.pixelSize: 28
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                    height: Math.min(implicitHeight, parent.height)
                }

                // a link: its host large, the address under it
                Column {
                    visible: view.e?.kind === "link" || view.e?.kind === "file"
                    width: parent.width
                    spacing: 14

                    Txt {
                        width: parent.width
                        text: parent.visible ? (Clipboard.body.trim().match(/^\w+:\/\/([^/?#]*)/)?.[1] ?? "").toUpperCase() || "FILE" : ""
                        font.family: Tokens.display
                        font.weight: Tokens.heavy
                        font.pixelSize: 64
                    }
                    Txt {
                        width: parent.width
                        text: parent.visible ? Clipboard.body.trim() : ""
                        color: Tokens.fg2
                        font.family: Tokens.mono
                        font.pixelSize: 16
                        wrapMode: Text.WrapAnywhere
                    }
                }

                // a colour: the swatch and its numbers
                Row {
                    visible: view.e?.kind === "colour"
                    spacing: 32

                    Rectangle {
                        width: Math.min(360, Math.round(parent.width * 0.52))
                        height: 220
                        color: view.e?.kind === "colour" ? view.e.preview.trim() : "transparent"
                        border.width: 1
                        border.color: Tokens.line3
                    }
                    Column {
                        spacing: 10

                        Txt {
                            text: (view.e?.preview ?? "").trim().toUpperCase()
                            font.family: Tokens.mono
                            font.weight: Font.Bold
                            font.pixelSize: 40
                        }
                        Lbl {
                            readonly property color c: view.e?.kind === "colour" ? view.e.preview.trim() : "black"

                            text: `R ${Math.round(c.r * 255)} · G ${Math.round(c.g * 255)} · B ${Math.round(c.b * 255)}`
                        }
                    }
                }

                // an image, measured on two rulers
                Item {
                    id: shot

                    visible: view.e?.kind === "image"
                    anchors.fill: parent

                    readonly property real s: view.e?.kind === "image" ? Math.min((width - 40) / view.e.w, (height - 40) / view.e.h, 1) : 1
                    readonly property real iw: (view.e?.w ?? 0) * s
                    readonly property real ih: (view.e?.h ?? 0) * s

                    Image {
                        id: big

                        x: 40
                        y: 40
                        width: shot.iw
                        height: shot.ih
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        sourceSize: Qt.size(Math.max(1, shot.iw * 2), Math.max(1, shot.ih * 2))
                    }
                    Process {
                        id: decodeBig

                        stdout: StdioCollector {
                            onStreamFinished: if (text.trim()) big.source = "file://" + text.trim()
                        }
                    }
                    Rectangle {
                        x: 40
                        y: 40
                        width: shot.iw
                        height: shot.ih
                        color: "transparent"
                        border.width: 1
                        border.color: Tokens.line3
                    }
                    // top ruler: tenths of the width, the pixel count at the end
                    Repeater {
                        model: 11

                        Rectangle {
                            required property int index

                            x: 40 + shot.iw * index / 10
                            y: index % 5 === 0 ? 16 : 24
                            width: 1
                            height: index % 5 === 0 ? 16 : 8
                            color: Tokens.line3
                        }
                    }
                    Lbl {
                        x: 40 + shot.iw - implicitWidth
                        y: 0
                        text: `${view.e?.w ?? 0} PX`
                    }
                    Repeater {
                        model: 11

                        Rectangle {
                            required property int index

                            x: index % 5 === 0 ? 16 : 24
                            y: 40 + shot.ih * index / 10
                            width: index % 5 === 0 ? 16 : 8
                            height: 1
                            color: Tokens.line3
                        }
                    }
                    Lbl {
                        x: 0
                        y: 40 + shot.ih + 8
                        text: `${view.e?.h ?? 0} PX`
                    }
                }
            }
        }

        // ── keys ──
        Item {
            id: foot

            x: 28
            y: panel.height - height
            width: panel.width - 56
            height: 52

            Rectangle {
                width: parent.width
                height: 1
                color: Tokens.line3
            }
            Lbl {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, parent.width - (clipStatusLbl.text !== "" ? clipStatusLbl.implicitWidth + 16 : 0))
                elide: Text.ElideRight
                text: `⏎ PASTE · ⇧⏎ COPY${Config.transfer.provider === "localsend" ? " · LOCALSEND" : AirDrop.available ? " · CTRL+⏎ AIRDROP" : ""} · ↑↓ SELECT · TAB KIND · DEL REMOVE · CTRL+DEL CLEAR ALL · ESC CLOSE`
            }
            Lbl {
                id: clipStatusLbl

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                strong: true
                text: Clipboard.wipeArmed ? "CTRL+DEL AGAIN TO CLEAR THE WHOLE HISTORY" : Clipboard.target ? `PASTES INTO ${Clipboard.target.toUpperCase()}` : ""
                color: Clipboard.wipeArmed ? Tokens.warn : Tokens.fg
            }
        }
    }

    Item {
        id: keys

        focus: true
        Keys.onPressed: e => {
            const k = e.key;
            const ctrl = (e.modifiers & Qt.ControlModifier) !== 0;
            const shift = (e.modifiers & Qt.ShiftModifier) !== 0;
            e.accepted = true;
            if (k === Qt.Key_Escape)
                Clipboard.hide();
            else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && ctrl)
                Clipboard.airdrop(root.cur);
            else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                shift ? Clipboard.copy(root.cur) : Clipboard.paste(root.cur);
            else if (k === Qt.Key_Down)
                Clipboard.move(1);
            else if (k === Qt.Key_Up)
                Clipboard.move(-1);
            else if (k === Qt.Key_PageDown)
                Clipboard.move(10);
            else if (k === Qt.Key_PageUp)
                Clipboard.move(-10);
            else if (k === Qt.Key_Tab)
                Clipboard.nextFilter(1);
            else if (k === Qt.Key_Backtab)
                Clipboard.nextFilter(-1);
            else if (k === Qt.Key_Delete)
                ctrl ? Clipboard.wipe() : Clipboard.remove(root.cur);
            else if (k === Qt.Key_Backspace)
                Clipboard.query = ctrl ? "" : Clipboard.query.slice(0, -1);
            else if (e.text.length > 0 && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
                Clipboard.query += e.text;
            else
                e.accepted = false;
        }
    }
}
}
