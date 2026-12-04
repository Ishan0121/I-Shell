import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// The polkit agent's prompt as the WARNING act: every monitor goes black and
// orange, the focused one carries the dialog. The key is typed into a hidden
// field and shown as cells; the field keeps IME and editing behaviour.
PanelWindow {
    id: root

    property var flow: Polkit.flow
    property bool shown: Polkit.active
    readonly property var monitor: Compositor.monitorFor(root.screen)
    readonly property bool focused: monitor?.focused ?? false
    readonly property int cells: 20

    function p2(n: int): string {
        return String(n).padStart(2, "0");
    }

    visible: shown || act.visible
    WlrLayershell.namespace: "i-shell-polkit"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: shown && focused ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // the dialog lives on whichever monitor is focused while it is up
    readonly property bool here: shown && focused

    onHereChanged: {
        if (here) {
            input.text = "";
            input.forceActiveFocus();
            dialog.show(320);
        } else {
            dialog.progress = 0;
        }
    }

    Connections {
        target: root.flow

        function onIsResponseRequiredChanged(): void {
            if (root.flow.isResponseRequired) {
                input.text = "";
                input.forceActiveFocus();
            }
        }

        function onSupplementaryMessageChanged(): void {
            if (root.flow.supplementaryIsError)
                flash.cut(2);
        }
    }

    WarningAct {
        id: act

        shown: root.shown
        code: "POLKIT · AUTHENTICATION AGENT · ORG.FREEDESKTOP.POLICYKIT1"
        word: "AUTHORIZE"

        Column {
            visible: !root.focused
            anchors.centerIn: parent
            spacing: 22

            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "AUTHORIZATION PENDING"
                color: Tokens.warnFg
                font.family: Tokens.display
                font.weight: Tokens.heavy
                font.pixelSize: 96
            }
            Lbl {
                anchors.horizontalCenter: parent.horizontalCenter
                text: `DIALOG ON ${Compositor.focusedMonitor?.name ?? ""} · ${root.flow?.actionId ?? ""}`
                color: Tokens.alpha(Tokens.warnFg, 0.55)
            }
        }

        Wipe {
            id: dialog

            visible: root.here
            dir: "down"
            progress: 0
            anchors.centerIn: parent
            width: 920
            height: body.height

            Rectangle {
                anchors.fill: parent
                color: "#121214"
                border.width: 1
                border.color: Tokens.warn

                Corners {
                    inset: -6
                    len: 18
                    color: Tokens.warn
                }
                Flash {
                    id: flash

                    color: Tokens.warn
                }
            }

            Column {
                id: body

                width: parent.width

                Item {
                    width: parent.width
                    height: 52

                    Row {
                        x: 24
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 12

                        Tag {
                            text: "AUTHORIZATION REQUIRED"
                            accent: true
                            color: Tokens.warn
                        }
                        Txt {
                            visible: Tokens.zh
                            y: 2
                            text: "需要授權"
                            color: Tokens.alpha(Tokens.warnFg, 0.62)
                            font.family: Tokens.cjk
                            font.pixelSize: 11
                        }
                    }
                    Lbl {
                        anchors.right: parent.right
                        anchors.rightMargin: 24
                        anchors.verticalCenter: parent.verticalCenter
                        text: "POLKIT-1"
                        color: Tokens.alpha(Tokens.warnFg, 0.55)
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Tokens.alpha(Tokens.warn, 0.4)
                    }
                }

                Txt {
                    x: 24
                    width: parent.width - 48
                    topPadding: 28
                    text: root.flow?.message || "An application wants elevated privileges."
                    color: Tokens.warnFg
                    font.family: Tokens.display
                    font.weight: Tokens.bold
                    font.pixelSize: 30
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                }
                Txt {
                    visible: Tokens.zh
                    x: 24
                    topPadding: 8
                    bottomPadding: 22
                    text: "應用程式要求以管理員權限執行下列操作。"
                    color: Tokens.alpha(Tokens.warnFg, 0.55)
                    font.family: Tokens.cjk
                    font.pixelSize: 15
                }

                Repeater {
                    model: [["ACTION", root.flow?.actionId ?? ""], ["IDENTITY", root.flow?.selectedIdentity?.displayName ?? root.flow?.selectedIdentity?.name ?? Sys.user]]

                    Item {
                        required property var modelData
                        required property int index

                        x: 24
                        width: body.width - 48
                        height: 46

                        Rectangle {
                            visible: parent.index === 0
                            width: parent.width
                            height: 1
                            color: Tokens.alpha(Tokens.warnFg, 0.14)
                        }
                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.modelData[0]
                            color: Tokens.alpha(Tokens.warnFg, 0.55)
                        }
                        Txt {
                            x: 190
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 190
                            text: parent.modelData[1]
                            color: Tokens.warnFg
                            font.family: Tokens.mono
                            font.pixelSize: 14
                            elide: Text.ElideMiddle
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: Tokens.alpha(Tokens.warnFg, 0.1)
                        }
                    }
                }

                // more than one identity may answer (wheel members): pick one
                Row {
                    visible: (root.flow?.identities.length ?? 0) > 1
                    x: 24
                    topPadding: 14
                    spacing: 8

                    Repeater {
                        model: root.flow?.identities ?? []

                        WarnButton {
                            required property var modelData

                            text: (modelData.displayName ?? modelData.name ?? String(modelData)).toUpperCase()
                            picked: root.flow.selectedIdentity === modelData
                            onClicked: root.flow.selectedIdentity = modelData
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: 118

                    Lbl {
                        x: 24
                        y: 28
                        text: root.flow?.inputPrompt || `PASSWORD FOR ${Sys.user.toUpperCase()}`
                        color: Tokens.alpha(Tokens.warnFg, 0.55)
                    }
                    Lbl {
                        anchors.right: parent.right
                        anchors.rightMargin: 24
                        y: 28
                        text: `${root.p2(input.text.length)} CHAR`
                        color: Tokens.alpha(Tokens.warnFg, 0.55)
                    }
                    Row {
                        x: 24
                        y: 48
                        spacing: 4

                        Repeater {
                            model: root.cells

                            Rectangle {
                                required property int index
                                readonly property int n: input.text.length
                                readonly property bool filled: index < Math.min(n, root.cells)
                                readonly property bool caret: index === n && (root.flow?.isResponseRequired ?? false)

                                width: (920 - 48 - (root.cells - 1) * 4) / root.cells
                                height: 38
                                color: filled ? Tokens.warnFg : caret ? Tokens.warn : "transparent"
                                border.width: filled || caret ? 0 : 1
                                border.color: Tokens.alpha(Tokens.warnFg, 0.26)
                            }
                        }
                    }
                    Row {
                        x: 24
                        y: 100
                        spacing: 10

                        Rectangle {
                            y: 3
                            width: 6
                            height: 6
                            color: Tokens.warn
                        }
                        Lbl {
                            text: (root.flow?.supplementaryMessage ?? "") !== "" ? root.flow.supplementaryMessage : input.text.length ? "INPUT" : "AWAITING INPUT"
                            color: root.flow?.supplementaryIsError ? Tokens.warn : Tokens.warnFg
                            font.weight: Font.DemiBold
                        }
                    }

                    TextInput {
                        id: input

                        width: 0
                        height: 0
                        opacity: 0
                        echoMode: root.flow?.responseVisible ? TextInput.Normal : TextInput.Password
                        enabled: root.flow?.isResponseRequired ?? false
                        onAccepted: root.flow.submit(text)
                        Keys.onEscapePressed: root.flow.cancelAuthenticationRequest()
                    }
                }

                Item {
                    width: parent.width
                    height: 76

                    Rectangle {
                        y: 6
                        width: parent.width
                        height: 1
                        color: Tokens.alpha(Tokens.warn, 0.4)
                    }
                    Lbl {
                        x: 24
                        y: 34
                        text: "⏎ AUTHENTICATE · ESC CANCEL"
                        color: Tokens.alpha(Tokens.warnFg, 0.55)
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 24
                        y: 26
                        spacing: 10

                        WarnButton {
                            text: "CANCEL"
                            onClicked: root.flow.cancelAuthenticationRequest()
                        }
                        WarnButton {
                            text: "AUTHENTICATE"
                            primary: true
                            onClicked: root.flow.submit(input.text)
                        }
                    }
                }
            }
        }
    }

    component WarnButton: Rectangle {
        id: btn

        property string text
        property bool primary: false
        property bool picked: false
        signal clicked

        width: label.implicitWidth + 24
        height: 30
        color: primary ? (hov.hovered ? Tokens.warnFg : Tokens.warn) : picked || hov.hovered ? Tokens.warnFg : "transparent"
        border.width: primary || picked || hov.hovered ? 0 : 1
        border.color: Tokens.alpha(Tokens.warnFg, 0.5)

        Lbl {
            id: label

            anchors.centerIn: parent
            text: btn.text
            color: btn.primary || btn.picked || hov.hovered ? "#111214" : Tokens.warnFg
            font.weight: Font.DemiBold
        }
        HoverHandler {
            id: hov
        }
        MouseArea {
            anchors.fill: parent
            onClicked: btn.clicked()
        }
    }
}
