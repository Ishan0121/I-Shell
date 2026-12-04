import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"

// Standalone Dashboard overlay (no WM desktop shrinking).
Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
        id: root

        required property ShellScreen modelData
        readonly property bool onScreen: Requests.targetScreen !== "" ? modelData.name === Requests.targetScreen : (Compositor.monitorFor(modelData)?.focused ?? false)
        readonly property bool isActive: Requests.dashboardOpen && onScreen
        property bool up: false

        screen: modelData
        visible: up
        WlrLayershell.namespace: "i-shell-dashboard"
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

        property real k: 0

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
            word: "DASHBOARD"
            code: "D"
        }

        Loader {
            anchors.fill: parent
            active: root.up
            sourceComponent: Dashboard {
                k: root.k
                onCloseRequested: Requests.dashboardOpen = false
            }
        }

        Item {
            id: keys

            focus: true
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape) {
                    Requests.dashboardOpen = false;
                    e.accepted = true;
                }
            }
        }
    }
}
