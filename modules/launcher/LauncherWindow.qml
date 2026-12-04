import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "../../config"
import "../../services"
import "../../ui"

// Standalone command palette & application launcher in I-Shell's lab style.
Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
        id: root

        required property ShellScreen modelData
        readonly property bool onScreen: Launcher.targetScreen !== "" ? modelData.name === Launcher.targetScreen : (Compositor.monitorFor(modelData)?.focused ?? false)
        readonly property bool isActive: Launcher.open && onScreen
        property bool up: false

        readonly property real panelW: Math.min(1120, Math.max(640, width - 160))
        readonly property real panelH: Math.min(680, Math.max(460, height - 160))
        readonly property real listW: Math.round(panelW * 0.62)
        readonly property var currentEntry: Launcher.results[Launcher.selected] ?? null

        readonly property string prefix: {
            const p = Config.launcher;
            const q = Launcher.query;
            for (const x of [p.actionPrefix, p.calcPrefix, p.clipPrefix, p.emojiPrefix, p.windowPrefix, p.webPrefix, p.shellPrefix])
                if (x && q.startsWith(x) && Launcher.mode !== "apps")
                    return x;
            return "";
        }
        readonly property string shownQuery: Launcher.query.slice(prefix.length)

        function p2(n: int): string {
            return String(n).padStart(2, "0");
        }

        screen: modelData
        visible: up
        WlrLayershell.namespace: "i-shell-launcher"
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

        onIsActiveChanged: {
            if (isActive) {
                ShellState.touchScreen(modelData.name);
                up = true;
                veil.opacity = 1;
                panel.show(240);
                keys.forceActiveFocus();
            } else if (up) {
                veil.opacity = 0;
                panel.hide(150);
            }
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
            onClicked: Launcher.hide()
        }

        Wipe {
            id: panel

            dir: "down"
            progress: 0
            x: Math.round((root.width - root.panelW) / 2)
            y: Math.round((root.height - root.panelH) / 2)
            width: root.panelW
            height: root.panelH
            onFinished: {
                if (!root.isActive)
                    root.up = false;
            }

            Rectangle {
                anchors.fill: parent
                color: Tokens.bg
                border.width: 1
                border.color: Tokens.line3

                MouseArea {
                    anchors.fill: parent
                }

                Corners {
                    inset: -8
                    len: 18
                }
            }

            // ── Header + Mode Tabs ──
            Item {
                id: head

                x: 24
                width: parent.width - 48
                height: 58

                Tag {
                    id: modeTag

                    anchors.verticalCenter: parent.verticalCenter
                    text: Launcher.mode.toUpperCase()
                    accent: Launcher.mode !== "apps"
                }

                Flickable {
                    id: tabsScroll

                    anchors.left: modeTag.right
                    anchors.leftMargin: 10
                    anchors.right: rightHeadRow.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    height: 26
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.HorizontalFlick
                    contentWidth: tabsRow.implicitWidth
                    contentHeight: height

                    Row {
                        id: tabsRow

                        spacing: 6

                        Repeater {
                            model: [
                                ["apps", "", "APPS"],
                                ["actions", Config.launcher.actionPrefix, "ACTIONS"],
                                ["calc", Config.launcher.calcPrefix, "CALC"],
                                ["clip", Config.launcher.clipPrefix, "CLIP"],
                                ["emoji", Config.launcher.emojiPrefix, "EMOJI"],
                                ["windows", Config.launcher.windowPrefix, "WINDOWS"],
                                ["web", Config.launcher.webPrefix, "WEB"],
                                ["shell", Config.launcher.shellPrefix, "CMD"]
                            ]

                            Rectangle {
                                id: tab

                                required property var modelData
                                readonly property bool on: Launcher.mode === modelData[0] || (modelData[0] === "actions" && ["mode", "accent", "type", "hdr", "wall"].includes(Launcher.mode))

                                width: tabLbl.implicitWidth + (panel.width < 860 ? 14 : 20)
                                height: 26
                                color: on ? Tokens.inv : tabHov.hovered ? Tokens.surface2 : "transparent"
                                border.width: on ? 0 : 1
                                border.color: Tokens.line2

                                Lbl {
                                    id: tabLbl

                                    anchors.centerIn: parent
                                    strong: tab.on
                                    text: (tab.modelData[1] ? tab.modelData[1] + " " : "") + tab.modelData[2]
                                    color: tab.on ? Tokens.invFg : Tokens.mute
                                }

                                HoverHandler {
                                    id: tabHov
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        Launcher.query = tab.modelData[1];
                                        keys.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }

                Row {
                    id: rightHeadRow

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14

                    Row {
                        visible: panel.width >= 920
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Roll {
                            value: String(Launcher.results.length).padStart(3, "0")
                            family: Tokens.mono
                            pixelSize: 11
                            color: Tokens.mute
                        }
                        Lbl {
                            text: "ENTRIES"
                        }
                    }

                    Btn {
                        text: "ESC"
                        icon: "close"
                        onClicked: Launcher.hide()
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tokens.line3
                }
            }

            // ── Query Line ──
            Item {
                id: queryBar

                x: 24
                y: head.height
                width: parent.width - 48
                height: 62

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        height: 34
                        color: root.prefix !== "" ? Tokens.accent : Tokens.surface2
                        border.width: root.prefix !== "" ? 0 : 1
                        border.color: Tokens.line2

                        Txt {
                            anchors.centerIn: parent
                            text: root.prefix || "›"
                            color: root.prefix !== "" ? Tokens.accentFg : Tokens.fg
                            font.family: Tokens.mono
                            font.weight: Font.Bold
                            font.pixelSize: 22
                        }
                    }

                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.shownQuery !== ""
                        width: Math.min(implicitWidth, Math.max(0, queryBar.width - 34 - 12 - 10 - 12))
                        elide: Text.ElideLeft
                        text: root.shownQuery
                        font.family: Tokens.display
                        font.weight: Tokens.bold
                        font.pixelSize: 26
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 10
                        height: 26
                        color: Tokens.accent
                    }

                    Lbl {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Launcher.query === ""
                        width: Math.max(0, queryBar.width - 72)
                        elide: Text.ElideRight
                        text: `TYPE TO SEARCH · ${Config.launcher.actionPrefix} ACTIONS · ${Config.launcher.calcPrefix} CALC · ${Config.launcher.clipPrefix} CLIP · ${Config.launcher.windowPrefix} WIN · ${Config.launcher.webPrefix} WEB · ${Config.launcher.shellPrefix} CMD`
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tokens.line2
                }
            }

            // ── Results List ──
            ListView {
                id: list

                x: 24
                y: head.height + queryBar.height + 10
                width: root.listW - 24
                height: panel.height - y - foot.height - 10
                clip: true
                model: Launcher.results
                currentIndex: Launcher.selected
                boundsBehavior: Flickable.StopAtBounds
                highlightFollowsCurrentItem: false
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                delegate: Rectangle {
                    id: row

                    required property var modelData
                    required property int index
                    readonly property bool sel: index === Launcher.selected

                    width: list.width
                    height: 54
                    color: sel ? Tokens.inv : rowHov.hovered ? Tokens.surface2 : "transparent"

                    Rectangle {
                        visible: row.sel
                        width: 4
                        height: parent.height
                        color: Tokens.accent
                    }

                    Lbl {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.p2(row.index + 1)
                        color: row.sel ? Tokens.invMute : Tokens.mute
                    }

                    Item {
                        x: 48
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26
                        height: 26

                        IconImage {
                            id: rowIconImg

                            anchors.fill: parent
                            visible: (row.modelData.iconSource ?? "") !== "" && status !== Image.Error
                            source: row.modelData.iconSource ?? ""
                            asynchronous: true
                        }

                        Txt {
                            anchors.centerIn: parent
                            visible: (row.modelData.emoji ?? "") !== ""
                            text: row.modelData.emoji ?? ""
                            font.pixelSize: 20
                        }

                        Icon {
                            anchors.centerIn: parent
                            visible: !rowIconImg.visible && (row.modelData.emoji ?? "") === ""
                            text: row.modelData.icon ?? "terminal"
                            color: row.sel ? Tokens.invFg : (row.modelData.danger ? Tokens.warn : Tokens.fg)
                            font.pixelSize: 20
                        }
                    }

                    Column {
                        x: 88
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - 88
                        spacing: 2

                        Txt {
                            width: parent.width
                            text: row.modelData.title ?? ""
                            color: row.sel ? Tokens.invFg : (row.modelData.danger ? Tokens.warn : Tokens.fg)
                            font.family: Tokens.display
                            font.weight: Tokens.bold
                            font.pixelSize: 15
                            elide: Text.ElideRight
                        }

                        Lbl {
                            width: parent.width
                            visible: text !== ""
                            text: row.modelData.subtitle ?? ""
                            color: row.sel ? Tokens.invMute : Tokens.mute
                            elide: Text.ElideRight
                            size: 10
                        }
                    }

                    Lbl {
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: (row.modelData.hint ?? "").toUpperCase()
                        color: row.sel ? Tokens.accent : Tokens.mute
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Tokens.line
                    }

                    HoverHandler {
                        id: rowHov

                        property point last: Qt.point(-1, -1)

                        onPointChanged: {
                            const p = point.scenePosition;
                            if (!hovered || (p.x === last.x && p.y === last.y))
                                return;
                            last = p;
                            Launcher.selected = row.index;
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: Launcher.activate(row.index)
                    }
                }

                Lbl {
                    visible: Launcher.results.length === 0
                    anchors.centerIn: parent
                    text: Tokens.bi("NO MATCHING ENTRIES", "查無結果")
                }
            }

            // Vertical divider
            Rectangle {
                x: root.listW + 16
                y: head.height + queryBar.height + 16
                width: 1
                height: panel.height - y - foot.height - 16
                color: Tokens.line2
            }

            // ── Detail Inspector ──
            Item {
                id: inspector

                x: root.listW + 32
                y: head.height + queryBar.height + 16
                width: panel.width - x - 24
                height: panel.height - y - foot.height - 16

                Rectangle {
                    anchors.fill: parent
                    color: Tokens.surface
                    border.width: 1
                    border.color: Tokens.line2
                }

                Column {
                    visible: root.currentEntry !== null
                    x: 22
                    y: 22
                    width: parent.width - 44
                    spacing: 14

                    Row {
                        spacing: 12

                        Tag {
                            text: (root.currentEntry?.kind ?? "").toUpperCase()
                        }
                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            text: (root.currentEntry?.hint ?? "").toUpperCase()
                        }
                    }

                    Item {
                        width: 72
                        height: 72

                        Rectangle {
                            anchors.fill: parent
                            color: Tokens.surface2
                            border.width: 1
                            border.color: Tokens.line2
                        }

                        IconImage {
                            id: inspIconImg

                            anchors.centerIn: parent
                            implicitSize: 48
                            visible: (root.currentEntry?.iconSource ?? "") !== "" && status !== Image.Error
                            source: root.currentEntry?.iconSource ?? ""
                            asynchronous: true
                        }

                        Txt {
                            anchors.centerIn: parent
                            visible: (root.currentEntry?.emoji ?? "") !== ""
                            text: root.currentEntry?.emoji ?? ""
                            font.pixelSize: 42
                        }

                        Icon {
                            anchors.centerIn: parent
                            visible: !inspIconImg.visible && (root.currentEntry?.emoji ?? "") === ""
                            text: root.currentEntry?.icon ?? "terminal"
                            color: Tokens.fg
                            font.pixelSize: 36
                        }
                    }

                    // Clipboard image preview when inspecting an image clip
                    Rectangle {
                        id: clipPreviewBox

                        readonly property bool isImg: root.currentEntry?.kind === "clip" && !!root.currentEntry?.image

                        visible: isImg
                        width: parent.width
                        height: 180
                        color: Tokens.sunk
                        border.width: 1
                        border.color: Tokens.line2
                        clip: true

                        Image {
                            id: clipImg

                            anchors.fill: parent
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }

                        Process {
                            id: clipDecode

                            stdout: StdioCollector {
                                onStreamFinished: {
                                    const p = text.trim();
                                    if (p)
                                        clipImg.source = "file://" + p;
                                }
                            }
                        }

                        Connections {
                            target: Launcher

                            function onSelectedChanged(): void {
                                clipImg.source = "";
                                clipDecode.running = false;
                                if (root.currentEntry?.kind === "clip" && root.currentEntry?.image) {
                                    clipDecode.command = Launcher.clipDecodeCommand(root.currentEntry.clipId);
                                    clipDecode.running = true;
                                }
                            }
                        }
                    }

                    Txt {
                        width: parent.width
                        text: root.currentEntry?.title ?? ""
                        font.family: Tokens.display
                        font.weight: Tokens.heavy
                        font.pixelSize: root.currentEntry?.kind === "calc" ? 36 : 24
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                    }

                    Txt {
                        width: parent.width
                        visible: text !== ""
                        text: root.currentEntry?.subtitle ?? ""
                        color: Tokens.fg2
                        font.family: root.currentEntry?.kind === "calc" ? Tokens.mono : Tokens.body
                        font.pixelSize: 13
                        wrapMode: Text.Wrap
                        maximumLineCount: 6
                    }
                }

                Row {
                    visible: root.currentEntry !== null
                    anchors.left: parent.left
                    anchors.leftMargin: 22
                    anchors.right: parent.right
                    anchors.rightMargin: 22
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 20
                    spacing: 8

                    Btn {
                        text: Launcher.mode === "windows" ? "FOCUS" : Launcher.mode === "calc" ? "COPY" : "EXECUTE"
                        primary: true
                        onClicked: Launcher.activate(Launcher.selected)
                    }

                    Btn {
                        visible: root.currentEntry?.kind === "clip"
                        text: "DELETE"
                        icon: "delete"
                        onClicked: {
                            if (root.currentEntry?.clipLine)
                                Launcher.deleteClip(root.currentEntry.clipLine);
                        }
                    }
                }
            }

            // ── Footer ──
            Item {
                id: foot

                x: 24
                y: panel.height - height
                width: parent.width - 48
                height: 44

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Tokens.line3
                }

                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "↑↓ SELECT · ⏎ ACTIVATE · TAB SWITCH MODE · ESC CLOSE"
                }

                Lbl {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${root.screen.name.toUpperCase()} · I-SHELL`
                }
            }

            Item {
                id: keys

                focus: true
                Keys.onPressed: e => {
                    const k = e.key;
                    const ctrl = (e.modifiers & Qt.ControlModifier) !== 0;
                    e.accepted = true;
                    if (k === Qt.Key_Escape) {
                        Launcher.hide();
                    } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                        Launcher.activate(Launcher.selected);
                    } else if (k === Qt.Key_Down || (ctrl && k === Qt.Key_J) || (ctrl && k === Qt.Key_N)) {
                        Launcher.move(1);
                    } else if (k === Qt.Key_Up || (ctrl && k === Qt.Key_K) || (ctrl && k === Qt.Key_P)) {
                        Launcher.move(-1);
                    } else if (k === Qt.Key_PageDown) {
                        Launcher.move(8);
                    } else if (k === Qt.Key_PageUp) {
                        Launcher.move(-8);
                    } else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
                        if ((e.modifiers & Qt.AltModifier) !== 0 || Launcher.altTabActive) {
                            Launcher.cycleWindows((k === Qt.Key_Backtab || (e.modifiers & Qt.ShiftModifier)) ? -1 : 1);
                            return;
                        }
                        const order = [
                            "",
                            Config.launcher.actionPrefix,
                            Config.launcher.calcPrefix,
                            Config.launcher.clipPrefix,
                            ...(Config.launcher.emojiPrefix !== "" && Launcher.emojis.length > 0 ? [Config.launcher.emojiPrefix] : []),
                            Config.launcher.windowPrefix,
                            Config.launcher.webPrefix,
                            Config.launcher.shellPrefix
                        ].filter((v, i, a) => (i === 0 || v !== "") && a.indexOf(v) === i);
                        const cur = order.indexOf(root.prefix);
                        Launcher.query = order[(cur + 1) % order.length];
                    } else if (ctrl && k === Qt.Key_V) {
                        if (!pasteProc.running)
                            pasteProc.running = true;
                    } else if (k === Qt.Key_Backspace) {
                        Launcher.query = ctrl ? "" : Launcher.query.slice(0, -1);
                    } else if (e.text.length > 0 && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                        Launcher.query += e.text;
                    } else {
                        e.accepted = false;
                    }
                }
                Keys.onReleased: e => {
                    if (e.key === Qt.Key_Alt && Launcher.altTabActive && Launcher.open && Launcher.mode === "windows") {
                        Launcher.activate(Launcher.selected);
                        e.accepted = true;
                    }
                }
            }

            Process {
                id: pasteProc

                command: ["wl-paste", "--no-newline"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const clean = text.replace(/[\r\n]+/g, " ");
                        if (clean.length > 0)
                            Launcher.query += clean;
                    }
                }
            }
        }
    }
}
