import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"

// Standalone Settings overlay.
Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
        id: root

        required property ShellScreen modelData
        readonly property bool onScreen: Requests.targetScreen !== "" ? modelData.name === Requests.targetScreen : (Compositor.monitorFor(modelData)?.focused ?? false)
        readonly property bool isActive: Requests.settingsOpen && onScreen
        property bool up: false
        property real k: 0

        screen: modelData
        visible: up
        WlrLayershell.namespace: "i-shell-settings"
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
                anim.to = 1;
                anim.restart();
                keys.forceActiveFocus();
            } else if (up) {
                anim.to = 0;
                anim.restart();
            }
        }

        NumberAnimation {
            id: anim

            target: root
            property: "k"
            duration: Tokens.ms(260)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.ease
            onFinished: {
                if (!root.isActive)
                    root.up = false;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: Tokens.sunk
            opacity: root.k * 0.96
        }

        StationBackdrop {
            anchors.fill: parent
            k: root.k
            word: "SETTINGS"
            code: "S"
        }

        Loader {
            id: body

            anchors.fill: parent
            active: root.up
            sourceComponent: Settings {
                k: root.k
                onCloseRequested: Requests.settingsOpen = false
                onFocusNavRequested: keys.forceActiveFocus()
            }
        }

        Item {
            id: keys

            focus: true
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape) {
                    Requests.settingsOpen = false;
                    e.accepted = true;
                    return;
                }
                if (body.item?.key?.(e))
                    e.accepted = true;
            }
        }
    }
}
