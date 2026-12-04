import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../components"

// Quick Control Deck summoned at pointer or screen center (pure shell controls, no WM KGrid).
Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
        id: root

        required property ShellScreen modelData
        readonly property var monitor: Compositor.monitorFor(modelData)
        readonly property bool onScreen: monitor?.focused ?? false
        readonly property bool isActive: Summon.open && onScreen
        property bool closing: false

        readonly property real lx: Summon.x - (monitor?.x ?? 0)
        readonly property real ly: Summon.y - (monitor?.y ?? 0)
        readonly property int margin: 8

        screen: modelData
        visible: isActive || closing
    WlrLayershell.namespace: "i-shell-summon"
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
            closing = false;
            closeTimer.stop();
        } else {
            closing = true;
            closeTimer.restart();
        }
    }

    Timer {
        id: closeTimer

        interval: 220
        onTriggered: root.closing = false
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.isActive
        onActivated: Summon.hide()
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Summon.hide()
    }

    Surface {
        id: deck

        readonly property int pad: 18

        x: Math.round(Summon.centered ? (root.width - width) / 2 : Math.max(root.margin, Math.min(root.width - width - root.margin, root.lx - width / 2)))
        y: Math.round(Summon.centered ? (root.height - height) / 2 : Math.max(root.margin, Math.min(root.height - height - root.margin, root.ly - height / 2)))
        width: Math.max(480, Math.min(root.width - root.margin * 2, body.implicitWidth + pad * 2))
        height: body.implicitHeight + pad * 2
        clip: true
        radius: Theme.radius + 8

        transformOrigin: Item.Center
        scale: root.isActive ? 1 : 0.55
        opacity: root.isActive ? 1 : 0

        Behavior on scale {
            NumberAnimation {
                duration: root.isActive ? 350 : 200
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.isActive ? [0.42, 1.67, 0.21, 0.9, 1, 1] : [0.34, 0.8, 0.34, 1, 1, 1]
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 180
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.34, 0.8, 0.34, 1, 1, 1]
            }
        }

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: body

            x: deck.pad
            y: deck.pad
            width: deck.width - deck.pad * 2
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                ColumnLayout {
                    spacing: 0

                    StyledText {
                        text: Config.formatTime(clock.date)
                        font.family: Theme.fontLabel
                        font.pixelSize: 28
                        font.weight: Font.DemiBold
                    }

                    StyledText {
                        text: Qt.formatDateTime(clock.date, "ddd d MMM")
                        color: Colours.surfaceVariantText
                        font.pixelSize: Config.fontSize - 1
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                Chip {
                    icon: Net.activeWifi ? Net.signalIcon(Net.activeWifi.signalStrength ?? 0) : Net.wiredConnected ? "lan" : "wifi_off"
                    text: {
                        if (!Net.activeWifi)
                            return Net.wiredConnected ? "Wired" : "Offline";
                        const n = Net.activeWifi.name ?? "Wi-Fi";
                        return n.length > 14 ? n.slice(0, 13) + "…" : n;
                    }
                }

                Chip {
                    visible: Battery.laptop
                    icon: "battery_5_bar"
                    text: `${Battery.percent}%`
                }

                Chip {
                    icon: Notifs.dnd ? "notifications_off" : "notifications"
                    text: Notifs.dnd ? "Silent" : Notifs.unread > 0 ? `${Notifs.unread} New` : "Notify"
                    checked: Notifs.dnd
                    onClicked: ShellState.toggle("dnd")
                }
            }

            SliderRow {
                icon: Audio.muted ? "volume_off" : "volume_up"
                value: Math.max(0, Math.min(1, Audio.volume / Audio.maxVolume))
                max: Audio.maxVolume
                onMoved: v => Audio.setVolume(Audio.sink, v * Audio.maxVolume)
            }

            SliderRow {
                readonly property string mon: root.screen.name

                visible: Brightness.valueFor(mon) >= 0
                icon: "brightness_6"
                value: Brightness.valueFor(mon)
                onMoved: v => Brightness.set(mon, v)
            }

            RowLayout {
                visible: Players.active !== null
                Layout.fillWidth: true
                spacing: 10

                MaterialIcon {
                    text: "music_note"
                    color: Theme.accent
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: Players.active?.trackTitle || "Nothing playing"
                    }

                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: Players.active?.trackArtist ?? ""
                        color: Colours.surfaceVariantText
                        font.pixelSize: Config.fontSize - 2
                    }
                }

                IconButton {
                    icon: Players.active?.isPlaying ? "pause" : "play_arrow"
                    fill: true
                    onClicked: Players.active?.togglePlaying()
                }

                IconButton {
                    icon: "skip_next"
                    onClicked: Players.active?.next()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Chip {
                    visible: NightLight.available
                    icon: NightLight.enabled ? "nightlight" : "light_mode"
                    text: NightLight.enabled ? `${NightLight.currentTemp}K` : "Night"
                    checked: NightLight.enabled
                    onClicked: NightLight.toggle()
                }
                Chip {
                    icon: Idle.keepAwake ? "coffee" : "bedtime_off"
                    text: "Awake"
                    checked: Idle.keepAwake
                    onClicked: Idle.toggle()
                }
                Chip {
                    icon: Notifs.dnd ? "do_not_disturb_on" : "do_not_disturb_off"
                    text: "DND"
                    checked: Notifs.dnd
                    onClicked: ShellState.toggle("dnd")
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Chip {
                    icon: "dashboard"
                    text: "Dashboard"
                    onClicked: {
                        Summon.hide();
                        Requests.openDashboard(root.screen.name);
                    }
                }
                Chip {
                    icon: "settings"
                    text: "Settings"
                    onClicked: {
                        Summon.hide();
                        Requests.openSettings(root.screen.name);
                    }
                }
                Chip {
                    icon: "screenshot_region"
                    text: "Shot"
                    onClicked: {
                        Summon.hide();
                        Picker.start("save");
                    }
                }
                Chip {
                    icon: Recorder.recording ? "stop_circle" : "screen_record"
                    text: Recorder.recording ? Recorder.formatted : "Record"
                    checked: Recorder.recording
                    onClicked: {
                        Summon.hide();
                        Recorder.toggle();
                    }
                }
                Chip {
                    icon: "lock"
                    text: "Lock"
                    onClicked: {
                        Summon.hide();
                        Session.lock();
                    }
                }
            }

            Clickable {
                Layout.fillWidth: true
                implicitHeight: 40
                radius: Theme.radiusItem
                baseColor: Theme.panelRaised
                onClicked: {
                    Summon.hide();
                    Launcher.show(root.screen.name);
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    MaterialIcon {
                        text: "search"
                        color: Colours.surfaceVariantText
                    }

                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: "Search apps & actions"
                        color: Colours.surfaceVariantText
                    }

                    StyledText {
                        text: `${Config.launcher.actionPrefix} actions  ·  ${Config.launcher.calcPrefix} calc`
                        color: Colours.surfaceVariantText
                        font.family: Theme.fontMono
                        font.pixelSize: Config.fontSize - 2
                    }
                }
            }
        }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    component SliderRow: RowLayout {
        id: sliderRow

        property string icon
        property real value
        property real max: 1.0
        signal moved(real value)

        Layout.fillWidth: true
        spacing: 10

        MaterialIcon {
            text: sliderRow.icon
            color: Colours.surfaceVariantText
        }

        Slider {
            Layout.fillWidth: true
            value: sliderRow.value
            onMoved: v => sliderRow.moved(v)
        }

            StyledText {
                Layout.preferredWidth: 30
                horizontalAlignment: Text.AlignRight
                text: Math.round(sliderRow.value * sliderRow.max * 100)
                color: Colours.surfaceVariantText
                font.family: Theme.fontMono
                font.pixelSize: Config.fontSize - 2
            }
        }
    }
}
