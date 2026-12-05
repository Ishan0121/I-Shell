pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// Centered Swiss/lab Session Power Popup (Mod+Escape).
// 1: Lock, 2: Sleep (immediate); 3: Logout, 4: Reboot, 5: Shutdown (armed 5s countdown or double-press).
Scope {
    id: root

    property bool open: false
    property bool mounted: false
    property string targetScreen: ""
    property int focusedIdx: 0
    property string armedId: ""
    property int secondsLeft: 0

    readonly property var actions: [
        { id: "lock",     key: "1", label: "LOCK",     icon: "lock",               danger: false },
        { id: "suspend",  key: "2", label: "SLEEP",    icon: "bedtime",            danger: false },
        { id: "logout",   key: "3", label: "LOGOUT",   icon: "logout",             danger: true  },
        { id: "reboot",   key: "4", label: "REBOOT",   icon: "restart_alt",        danger: true  },
        { id: "shutdown", key: "5", label: "SHUTDOWN", icon: "power_settings_new", danger: true  }
    ]

    function show(screenName = ""): void {
        mounted = true;
        targetScreen = screenName || (Compositor.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "");
        focusedIdx = 0;
        disarm();
        open = true;
    }

    function hide(): void {
        disarm();
        open = false;
    }

    function toggle(screenName = ""): void {
        if (open)
            hide();
        else
            show(screenName);
    }

    function disarm(): void {
        countdownTimer.stop();
        armedId = "";
        secondsLeft = 0;
    }

    function execute(id: string): void {
        hide();
        if (id === "lock")
            Session.lock();
        else if (id === "suspend")
            Session.suspend();
        else if (id === "logout")
            Session.logout();
        else if (id === "reboot")
            Session.reboot();
        else if (id === "shutdown")
            Session.shutdown();
    }

    function triggerIndex(idx: int): void {
        if (idx < 0 || idx >= actions.length)
            return;
        focusedIdx = idx;
        const act = actions[idx];
        if (!act.danger) {
            execute(act.id);
            return;
        }
        if (armedId === act.id) {
            execute(act.id);
            return;
        }
        armedId = act.id;
        secondsLeft = 5;
        countdownTimer.restart();
    }

    Timer {
        id: countdownTimer

        interval: 1000
        repeat: true
        onTriggered: {
            if (root.secondsLeft <= 1) {
                const id = root.armedId;
                stop();
                if (id)
                    root.execute(id);
            } else {
                root.secondsLeft -= 1;
            }
        }
    }

    IpcHandler {
        target: "sessionMenu"

        function open(): void {
            root.show();
        }

        function close(): void {
            root.hide();
        }

        function toggle(): void {
            root.toggle();
        }
    }

    Variants {
        model: root.mounted ? Quickshell.screens : []

        delegate: PanelWindow {
            id: win

            required property ShellScreen modelData
            readonly property var monitor: Compositor.monitorFor(modelData)
            readonly property bool onScreen: root.targetScreen !== "" ? (modelData?.name ?? "") === root.targetScreen : (monitor?.focused ?? false)
            readonly property bool active: root.open && onScreen

            property real reveal: 0

            onActiveChanged: {
                revealAnim.stop();
                revealAnim.to = active ? 1 : 0;
                revealAnim.duration = Tokens.ms(active ? 190 : 130);
                revealAnim.easing.bezierCurve = active ? Tokens.ease : Tokens.easeIn;
                revealAnim.start();
            }

            NumberAnimation {
                id: revealAnim

                target: win
                property: "reveal"
                easing.type: Easing.BezierSpline
                onFinished: {
                    if (!root.open)
                        root.mounted = false;
                }
            }

            screen: modelData
            visible: active || reveal > 0.01
            color: "transparent"

            WlrLayershell.namespace: "i-shell-session"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            // Dimmed lab backdrop
            Rectangle {
                anchors.fill: parent
                opacity: win.reveal
                color: Tokens.alpha(Tokens.bg, 0.84)

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.armedId !== "")
                            root.disarm();
                        else
                            root.hide();
                    }
                }
            }

            // Keyboard handling
            Item {
                anchors.fill: parent
                focus: win.active
                Keys.onPressed: e => {
                    const k = e.key;
                    e.accepted = true;
                    if (k === Qt.Key_Escape) {
                        if (root.armedId !== "")
                            root.disarm();
                        else
                            root.hide();
                    } else if (k >= Qt.Key_1 && k <= Qt.Key_5) {
                        root.triggerIndex(k - Qt.Key_1);
                    } else if (k === Qt.Key_Right || k === Qt.Key_L || k === Qt.Key_Tab) {
                        root.focusedIdx = (root.focusedIdx + 1) % root.actions.length;
                    } else if (k === Qt.Key_Left || k === Qt.Key_H || k === Qt.Key_Backtab) {
                        root.focusedIdx = (root.focusedIdx - 1 + root.actions.length) % root.actions.length;
                    } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
                        root.triggerIndex(root.focusedIdx);
                    } else {
                        e.accepted = false;
                    }
                }
            }

            // Centered Session Card
            Rectangle {
                id: card

                anchors.centerIn: parent
                opacity: win.reveal
                scale: 0.96 + 0.04 * win.reveal
                width: Math.min(win.width - 64, 740)
                height: cardCol.implicitHeight + 36
                color: Tokens.surface
                border.width: 2
                border.color: root.armedId !== "" ? Tokens.warn : Tokens.fg

                Behavior on border.color {
                    ColorAnimation { duration: Tokens.ms(140) }
                }

                Corners {
                    inset: -10
                    len: 16
                    color: root.armedId !== "" ? Tokens.warn : Tokens.fg
                }

                Rectangle {
                    width: parent.width
                    height: 3
                    color: root.armedId !== "" ? Tokens.warn : Tokens.accent
                }

                Column {
                    id: cardCol

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 20
                    spacing: 16

                    // Header row
                    Item {
                        width: parent.width
                        height: 28

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 10

                            Tag {
                                text: "SESSION"
                                accent: root.armedId === ""
                                color: root.armedId !== "" ? Tokens.warn : Tokens.accent
                            }
                            Lbl {
                                anchors.verticalCenter: parent.verticalCenter
                                text: `${Sys.host.toUpperCase()} · ${Compositor.compositor.toUpperCase()}`
                                color: Tokens.fg2
                                size: 10
                            }
                        }

                        Lbl {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.armedId !== "" ? `EXECUTING IN ${root.secondsLeft}S · ESC CANCEL` : "PRESS 1–5 OR CLICK"
                            color: root.armedId !== "" ? Tokens.warn : Tokens.mute
                            size: 9
                            font.weight: root.armedId !== "" ? Font.Bold : Font.Normal
                        }
                    }

                    // 5 numbered tiles
                    Row {
                        width: parent.width
                        spacing: 10

                        Repeater {
                            model: root.actions

                            Rectangle {
                                id: tile

                                required property var modelData
                                required property int index

                                readonly property bool isArmed: root.armedId === modelData.id
                                readonly property bool isFocused: root.focusedIdx === index
                                readonly property bool lit: isArmed || tileHov.hovered || isFocused

                                width: Math.floor((parent.width - 40) / 5)
                                height: 118
                                color: isArmed ? Tokens.alpha(Tokens.warn, 0.14) : (lit ? Tokens.surface2 : Tokens.sunk)
                                border.width: isArmed || isFocused ? 2 : 1
                                border.color: isArmed ? Tokens.warn : (isFocused ? Tokens.fg : (tileHov.hovered ? Tokens.line3 : Tokens.line2))
                                clip: true

                                Behavior on color { ColorAnimation { duration: Tokens.ms(110) } }
                                Behavior on border.color { ColorAnimation { duration: Tokens.ms(110) } }

                                // Top-left number badge
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.margins: 8
                                    width: 22
                                    height: 20
                                    color: tile.isArmed ? Tokens.warn : (tile.isFocused ? Tokens.accent : Tokens.inv)

                                    Lbl {
                                        anchors.centerIn: parent
                                        text: tile.modelData.key
                                        color: tile.isArmed ? Tokens.warnFg : (tile.isFocused ? Tokens.accentFg : Tokens.invFg)
                                        size: 9
                                        font.weight: Font.Bold
                                    }
                                }

                                // Top-right countdown badge when armed
                                Rectangle {
                                    visible: tile.isArmed
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: 8
                                    width: cntLbl.implicitWidth + 10
                                    height: 20
                                    color: Tokens.warn

                                    Lbl {
                                        id: cntLbl

                                        anchors.centerIn: parent
                                        text: `${root.secondsLeft}S`
                                        color: Tokens.warnFg
                                        size: 9
                                        font.weight: Font.Bold
                                    }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: 6
                                    spacing: 8

                                    Icon {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: tile.modelData.icon
                                        font.pixelSize: 26
                                        color: tile.isArmed ? Tokens.warn : (tile.lit ? Tokens.fg : Tokens.fg2)
                                    }

                                    Lbl {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: tile.isArmed ? "SURE?" : tile.modelData.label
                                        color: tile.isArmed ? Tokens.warn : (tile.lit ? Tokens.fg : Tokens.fg2)
                                        size: 9
                                        font.weight: Font.Bold
                                    }
                                }

                                // Bottom 5s countdown drain bar when armed
                                Rectangle {
                                    visible: tile.isArmed
                                    anchors.left: parent.left
                                    anchors.bottom: parent.bottom
                                    height: 3
                                    width: tile.isArmed ? parent.width * (root.secondsLeft / 5.0) : 0
                                    color: Tokens.warn

                                    Behavior on width {
                                        NumberAnimation { duration: 950 }
                                    }
                                }

                                HoverHandler { id: tileHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.triggerIndex(tile.index)
                                }
                            }
                        }
                    }

                    // Bottom legend
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 16

                        Lbl { text: "1 LOCK · 2 SLEEP"; color: Tokens.mute; size: 9 }
                        Lbl { text: "·"; color: Tokens.line3; size: 9 }
                        Lbl { text: "3–5 PRESS TWICE OR WAIT 5S"; color: Tokens.mute; size: 9 }
                        Lbl { text: "·"; color: Tokens.line3; size: 9 }
                        Lbl { text: "ESC CANCEL"; color: Tokens.mute; size: 9 }
                    }
                }
            }
        }
    }
}
