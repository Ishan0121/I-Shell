pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// Startup reveal: starts sealed in Tokens.bg, draws the accent seam line
// from bottom to top, then splits the two solid doors open like Lock.qml.
Scope {
    id: root

    property bool active: true
    property real doors: 1
    property real seam: 0
    property real seamOpacity: 1
    property real ui: 1

    Component.onCompleted: openAnim.restart()

    SequentialAnimation {
        id: openAnim

        PauseAnimation {
            duration: Tokens.ms(150)
        }
        // 1. Draw the center seam from bottom to top
        NumberAnimation {
            target: root
            property: "seam"
            to: 1
            duration: Tokens.ms(320)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.ease
        }
        PauseAnimation {
            duration: Tokens.ms(140)
        }
        // 2. Fade seam & door labels (just like Lock.qml before doors open)
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "ui"
                to: 0
                duration: Tokens.ms(160)
            }
            NumberAnimation {
                target: root
                property: "seamOpacity"
                to: 0
                duration: Tokens.ms(160)
            }
        }
        // 3. Slide the two solid doors apart to reveal the desktop
        NumberAnimation {
            target: root
            property: "doors"
            to: 0
            duration: Tokens.ms(520)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.7, 0, 0.2, 1, 1, 1]
        }
        ScriptAction {
            script: root.active = false
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: win

            required property ShellScreen modelData

            screen: modelData
            visible: root.active
            color: "transparent"
            mask: Region {}

            WlrLayershell.namespace: "i-shell-startup"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            // Left door (Door A)
            Rectangle {
                x: -width * (1 - root.doors)
                width: Math.ceil(win.width / 2) + 1
                height: win.height
                color: Tokens.bg

                // Subtle vertical rule
                Rectangle {
                    x: 48
                    width: 1
                    height: parent.height
                    color: Tokens.line
                }

                // Inner seam hairline
                Rectangle {
                    anchors.right: parent.right
                    width: 1
                    height: parent.height
                    color: Tokens.line2
                }

                // Top-left host & compositor badge
                Column {
                    x: 64
                    y: 52
                    spacing: 6
                    opacity: root.ui

                    Txt {
                        text: Sys.host.toUpperCase()
                        color: Tokens.fg
                        font.family: Tokens.display
                        font.weight: Tokens.bold
                        font.pixelSize: 34
                        font.letterSpacing: 2
                    }
                    Lbl {
                        text: `${Compositor.compositor.toUpperCase()} · WAYLAND SESSION`
                        color: Tokens.mute
                        size: 10
                    }
                    Rectangle {
                        width: 36
                        height: 3
                        color: Tokens.accent
                    }
                }

                // Right-aligned door label near center seam
                Column {
                    anchors.right: parent.right
                    anchors.rightMargin: 28
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    opacity: root.ui

                    Txt {
                        anchors.right: parent.right
                        text: "I-SHELL"
                        color: Tokens.fg
                        font.family: Tokens.display
                        font.weight: Tokens.heavy
                        font.pixelSize: 30
                        font.letterSpacing: 4
                    }
                    Lbl {
                        anchors.right: parent.right
                        text: "DOOR A · INIT"
                        color: Tokens.mute
                        size: 9
                    }
                }

                // Bottom-left status mark
                Lbl {
                    x: 64
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 44
                    text: "PAPER & INK // SHELL"
                    color: Tokens.mute
                    size: 9
                    opacity: root.ui
                }
            }

            // Right door (Door B)
            Rectangle {
                x: win.width / 2 + width * (1 - root.doors)
                width: Math.ceil(win.width / 2) + 1
                height: win.height
                color: Tokens.bg

                // Subtle vertical rule
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 48
                    width: 1
                    height: parent.height
                    color: Tokens.line
                }

                // Inner seam hairline
                Rectangle {
                    anchors.left: parent.left
                    width: 1
                    height: parent.height
                    color: Tokens.line2
                }

                // Top-right screen & mode badge
                Column {
                    anchors.right: parent.right
                    anchors.rightMargin: 64
                    y: 52
                    spacing: 6
                    opacity: root.ui

                    Lbl {
                        anchors.right: parent.right
                        text: `${win.modelData?.name ?? ""} · ${win.width}×${win.height}`
                        color: Tokens.fg2
                        size: 10
                    }
                    Lbl {
                        anchors.right: parent.right
                        text: `${Config.appearance.mode.toUpperCase()} // ${Config.appearance.style.toUpperCase()}`
                        color: Tokens.mute
                        size: 9
                    }
                }

                // Left-aligned door label near center seam
                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 28
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    opacity: root.ui

                    Txt {
                        text: "ONLINE"
                        color: Tokens.accent
                        font.family: Tokens.display
                        font.weight: Tokens.thin
                        font.pixelSize: 30
                        font.letterSpacing: 4
                    }
                    Lbl {
                        text: "DOOR B · READY"
                        color: Tokens.mute
                        size: 9
                    }
                }
            }

            // Bottom-up seam line
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: 2
                height: win.height * root.seam
                opacity: root.seamOpacity
                color: Tokens.accent
            }
        }
    }
}
