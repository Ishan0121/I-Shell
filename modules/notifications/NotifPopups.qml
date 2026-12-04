import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"

// Dedicated per-screen popup window for live notifications.
// Keeps one PanelWindow per ShellScreen and diffs cards via ScriptModel
// so active popups preserve hover, swipe, and inline reply state across updates.
Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
        id: root

        required property ShellScreen modelData
        readonly property string activeScreenName: (Compositor.focusedMonitor?.name ?? "") || ShellState.activeScreen
        readonly property string targetPref: Config.notifications.allMonitors ? "all" : (Config.notifications.displayTarget || "active")
        readonly property bool targetMonitor: targetPref === "all"
            || (targetPref === "active"
                ? (activeScreenName !== "" ? (modelData?.name ?? "") === activeScreenName : (Compositor.monitorFor(modelData)?.focused ?? false))
                : (modelData?.name ?? "") === targetPref)
        readonly property list<var> entries: targetMonitor ? Notifs.popups.slice(0, 5).map(key => Notifs.find(key)).filter(e => e !== null) : []
        readonly property bool needsKeyboard: entries.some(e => e.hasInlineReply && e.notif)
        readonly property string position: Config.notifications.position || "top-right"
        readonly property bool atBottom: position.startsWith("bottom")
        readonly property bool atLeft: position.endsWith("left")
        readonly property bool atCenter: position === "top-center" || position === "bottom-center"
        readonly property int edgeMargin: 16

        screen: modelData
        visible: targetMonitor && entries.length > 0
        WlrLayershell.namespace: "i-shell-notifications"
        WlrLayershell.layer: Config.notifications.overlayLayer ? WlrLayer.Overlay : WlrLayer.Top
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: (targetMonitor && needsKeyboard) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"

        anchors {
            top: !atBottom
            bottom: atBottom
            left: atLeft
            right: !atLeft && !atCenter
        }

        margins {
            top: !atBottom ? edgeMargin : 0
            bottom: atBottom ? edgeMargin : 0
            left: atLeft ? edgeMargin + (!Theme.barTop && !Theme.barRight && (ShellState.barPinned || !Config.bar.autoHide) ? Config.barWidth : 0) : 0
            right: (!atLeft && !atCenter) ? edgeMargin + (Theme.barRight && (ShellState.barPinned || !Config.bar.autoHide) ? Config.barWidth : 0) : 0
        }

        implicitWidth: Config.notifications.width + 16
        implicitHeight: Math.max(1, column.implicitHeight + 16)

        mask: Region {
            item: (targetMonitor && entries.length > 0) ? stackWrap : emptyMask
        }

        Item {
            id: emptyMask
            width: 0
            height: 0
        }

        Item {
            id: stackWrap

            x: 8
            y: 8
            width: Config.notifications.width
            height: column.implicitHeight

            Column {
                id: column

                width: parent.width
                spacing: 8

                add: Transition {
                    NumberAnimation {
                        properties: "opacity"
                        from: 0
                        to: 1
                        duration: Tokens.ms(180)
                    }
                    NumberAnimation {
                        properties: "x"
                        from: root.atLeft ? -60 : 60
                        to: 0
                        duration: Tokens.ms(240)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.ease
                    }
                }

                move: Transition {
                    NumberAnimation {
                        properties: "y"
                        duration: Tokens.ms(200)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.ease
                    }
                }

                Repeater {
                    model: ScriptModel {
                        values: root.entries
                        objectProp: "key"
                    }

                    NotifCard {
                        required property var modelData

                        width: column.width
                        entry: modelData
                        onDismissed: Notifs.dismiss(entry.key)
                        onSwiped: Notifs.hidePopup(entry.key)
                    }
                }
            }
        }
    }
}
