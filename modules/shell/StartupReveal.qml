pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// Startup reveal with 6 Swiss/industrial lab animations:
// doors | curtain | drop | split_v | iris | wipe
Scope {
    id: root

    property bool active: true
    readonly property string startupStyle: Config.appearance.startupStyle || "doors"
    property real doors: 1
    property real ui: 1

    function replay(): void {
        openAnim.stop();
        doors = 1;
        ui = 1;
        active = true;
        openAnim.restart();
    }

    Component.onCompleted: replay()

    Connections {
        target: Requests

        function onPreviewStartup(): void {
            root.replay();
        }
    }

    IpcHandler {
        target: "startup"

        function preview(): void {
            root.replay();
        }
    }

    SequentialAnimation {
        id: openAnim

        PauseAnimation {
            duration: Tokens.ms(140)
        }
        NumberAnimation {
            target: root
            property: "ui"
            to: 0
            duration: Tokens.ms(140)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.ease
        }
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
        model: root.active ? Quickshell.screens : []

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

            // --- 1. SPLIT DOORS (center seam already present, doors part horizontally) ---
            Rectangle {
                visible: root.startupStyle === "doors"
                x: -width * (1 - root.doors)
                width: Math.ceil(win.width / 2) + 1
                height: win.height
                color: Tokens.bg

                Rectangle { x: 48; width: 1; height: parent.height; color: Tokens.line }
                Rectangle { anchors.right: parent.right; width: 2; height: parent.height; color: Tokens.accent; opacity: 0.4 + 0.6 * root.ui }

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
                    Rectangle { width: 36; height: 3; color: Tokens.accent }
                }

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
            }

            Rectangle {
                visible: root.startupStyle === "doors"
                x: win.width / 2 + width * (1 - root.doors)
                width: Math.ceil(win.width / 2) + 1
                height: win.height
                color: Tokens.bg

                Rectangle { anchors.right: parent.right; anchors.rightMargin: 48; width: 1; height: parent.height; color: Tokens.line }
                Rectangle { anchors.left: parent.left; width: 1; height: parent.height; color: Tokens.line2 }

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

            // --- 2. CURTAIN UP (pure solid black/bg screen sweeping upward) ---
            Rectangle {
                visible: root.startupStyle === "curtain"
                x: 0
                y: -height * (1 - root.doors)
                width: win.width
                height: win.height
                color: Tokens.bg

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 2
                    color: Tokens.accent
                }
            }

            // --- 3. SHUTTER DOWN (solid screen sweeping downward) ---
            Rectangle {
                visible: root.startupStyle === "drop"
                x: 0
                y: height * (1 - root.doors)
                width: win.width
                height: win.height
                color: Tokens.bg

                Rectangle {
                    anchors.top: parent.top
                    width: parent.width
                    height: 2
                    color: Tokens.accent
                }
            }

            // --- 4. VERTICAL SPLIT (top & bottom shutters parting from center seam) ---
            Rectangle {
                visible: root.startupStyle === "split_v"
                x: 0
                y: -height * (1 - root.doors)
                width: win.width
                height: Math.ceil(win.height / 2) + 1
                color: Tokens.bg

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 2
                    color: Tokens.accent
                    opacity: 0.4 + 0.6 * root.ui
                }

                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 20
                    opacity: root.ui
                    text: "I-SHELL"
                    color: Tokens.fg
                    font.family: Tokens.display
                    font.weight: Tokens.heavy
                    font.pixelSize: 28
                    font.letterSpacing: 6
                }
            }

            Rectangle {
                visible: root.startupStyle === "split_v"
                x: 0
                y: win.height / 2 + height * (1 - root.doors)
                width: win.width
                height: Math.ceil(win.height / 2) + 1
                color: Tokens.bg

                Rectangle {
                    anchors.top: parent.top
                    width: parent.width
                    height: 1
                    color: Tokens.line2
                }

                Lbl {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 20
                    opacity: root.ui
                    text: `${Sys.host.toUpperCase()} · ${Compositor.compositor.toUpperCase()} · ONLINE`
                    color: Tokens.mute
                    size: 10
                }
            }

            // --- 5. APERTURE FADE (expanding Corners reticle + scrim fade) ---
            Rectangle {
                visible: root.startupStyle === "iris"
                anchors.fill: parent
                color: Tokens.bg
                opacity: root.doors

                Item {
                    anchors.centerIn: parent
                    width: 400 + (1 - root.doors) * 320
                    height: 170 + (1 - root.doors) * 180
                    opacity: root.ui

                    Corners {
                        inset: 0
                        len: 24
                        color: Tokens.accent
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 10

                        Tag {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: `${Sys.host.toUpperCase()} · ONLINE`
                            accent: true
                        }
                        Txt {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "I-SHELL"
                            color: Tokens.fg
                            font.family: Tokens.display
                            font.weight: Tokens.heavy
                            font.pixelSize: 38
                            font.letterSpacing: 6
                        }
                        Lbl {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: `${Compositor.compositor.toUpperCase()} · ${Config.appearance.style.toUpperCase()}`
                            color: Tokens.mute
                            size: 9
                        }
                    }
                }
            }

            // --- 6. LAB WIPE (horizontal sweep with accent leading edge) ---
            Rectangle {
                visible: root.startupStyle === "wipe"
                x: -width * (1 - root.doors)
                width: win.width
                height: win.height
                color: Tokens.bg

                Rectangle {
                    anchors.right: parent.right
                    width: 4
                    height: parent.height
                    color: Tokens.accent
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 8
                    opacity: root.ui

                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Sys.host.toUpperCase()
                        color: Tokens.fg
                        font.family: Tokens.display
                        font.weight: Tokens.heavy
                        font.pixelSize: 40
                        font.letterSpacing: 4
                    }
                    Lbl {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "I-SHELL // SESSION READY"
                        color: Tokens.accent
                        size: 10
                    }
                }
            }
        }
    }
}
