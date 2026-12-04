import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.UPower
import "../../config"
import "../../services"
import "../../components"
import "../../ui"

// Control Center & Session popout: quick toggles, audio/brightness sliders,
// shell utilities (screenshot, color picker, focus, wallpaper), and armed session power.
ColumnLayout {
    id: root

    property string armed: ""
    readonly property bool laptop: UPower.displayDevice?.isLaptopBattery ?? false
    readonly property string primaryScreen: Compositor.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? ""
    readonly property BluetoothAdapter btAdapter: Bluetooth.defaultAdapter
    readonly property int btConnectedCount: Bluetooth.devices.values.filter(d => d.connected).length

    width: Math.max(400, Config.popouts.width + 60)
    spacing: 8

    Timer {
        id: disarm

        interval: 3000
        onTriggered: root.armed = ""
    }

    function profileIcon(p: int): string {
        return p === PowerProfile.Performance ? "speed" : p === PowerProfile.PowerSaver ? "energy_savings_leaf" : "balance";
    }

    function profileName(p: int): string {
        return p === PowerProfile.Performance ? "Performance" : p === PowerProfile.PowerSaver ? "Power saver" : "Balanced";
    }

    component ToggleTile: Clickable {
        id: tile

        property string icon: ""
        property string label: ""
        property string detail: ""
        property bool checked: false

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: Theme.capsule ? 60 : 54
        radius: checked && Theme.activePill ? height / 2 : Theme.radiusTile
        baseColor: checked ? (Theme.outlined ? Colours.alpha(Theme.accent, Theme.signal ? 0.14 : 0) : Theme.solid ? Colours.primaryContainer : Theme.accent) : Theme.outlined ? "transparent" : Theme.panelRaised
        hoverColor: Colours.mix(baseColor, Colours.surfaceText, 0.08)
        pressColor: Colours.mix(baseColor, Colours.surfaceText, 0.14)
        border.width: Theme.outlined ? 1 : 0
        border.color: checked ? Theme.accent : Colours.outlineVariant

        RowLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10

            MaterialIcon {
                text: tile.icon
                fill: tile.checked
                color: tile.checked ? (Theme.outlined ? Theme.accent : Theme.solid ? Colours.primaryContainerText : Theme.accentText) : Colours.surfaceVariantText
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: tile.label
                    color: tile.checked ? (Theme.outlined ? Theme.accent : Theme.solid ? Colours.primaryContainerText : Theme.accentText) : Colours.surfaceText
                    font.weight: Font.DemiBold
                }

                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: tile.detail
                    color: tile.checked ? (Theme.outlined ? Colours.alpha(Theme.accent, 0.8) : Theme.solid ? Colours.alpha(Colours.primaryContainerText, 0.8) : Colours.alpha(Theme.accentText, 0.8)) : Colours.surfaceVariantText
                    font.pixelSize: Config.fontSize - 2
                }
            }
        }
    }

    component SessionButton: Clickable {
        id: sbtn

        property string icon: ""
        property string label: ""
        property bool danger: false
        readonly property bool isArmed: root.armed === label

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: Theme.capsule ? 54 : 58
        radius: Theme.capsule ? height / 2 : Theme.radiusTile
        baseColor: isArmed ? Colours.error : Theme.outlined ? "transparent" : Theme.panelRaised
        hoverColor: Colours.mix(baseColor, Colours.surfaceText, 0.08)
        pressColor: Colours.mix(baseColor, Colours.surfaceText, 0.14)
        border.width: Theme.outlined ? 1 : 0
        border.color: isArmed ? Colours.error : danger ? Colours.alpha(Colours.error, 0.5) : Colours.outlineVariant

        signal activated()

        onClicked: {
            if (!danger || isArmed) {
                root.armed = "";
                activated();
            } else {
                root.armed = label;
                disarm.restart();
            }
        }

        Column {
            anchors.centerIn: parent
            spacing: 2

            MaterialIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                text: sbtn.isArmed ? "check" : sbtn.icon
                color: sbtn.isArmed ? Colours.errorText : sbtn.danger ? Colours.error : Colours.surfaceText
            }

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: sbtn.isArmed ? "Sure?" : sbtn.label
                color: sbtn.isArmed ? Colours.errorText : Colours.surfaceVariantText
                font.pixelSize: Config.fontSize - ((Theme.outlined || Theme.solid) ? 3 : 2)
                font.capitalization: (Theme.outlined || Theme.solid) ? Font.AllUppercase : Font.MixedCase
                font.letterSpacing: (Theme.outlined || Theme.solid) ? 0.6 : 0
                font.weight: Theme.solid ? Font.DemiBold : Font.Normal
            }
        }
    }

    SectionLabel {
        Layout.fillWidth: true
        text: "Control Center"

        Chip {
            icon: "settings"
            text: "Settings"
            onClicked: {
                Requests.closePopouts();
                Requests.openSettings();
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 8
        rowSpacing: 8

        ToggleTile {
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            icon: Net.wifiEnabled ? (Net.activeWifi ? Net.signalIcon(Net.activeWifi.signal) : "wifi") : "wifi_off"
            label: "Wi-Fi"
            detail: Net.wifiEnabled ? (Net.activeWifi ? Net.activeWifi.name : "Disconnected") : "Off"
            checked: Net.wifiEnabled
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    Requests.popout("network");
                    return;
                }
                if (!Networking.wifiEnabled && !Net.wifi) {
                    Toast.showWarning("Wi-Fi", "No Wi-Fi adapter found");
                    return;
                }
                Networking.wifiEnabled = !Networking.wifiEnabled;
            }
        }

        ToggleTile {
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            icon: root.btAdapter?.enabled ? (root.btConnectedCount > 0 ? "bluetooth_connected" : "bluetooth") : "bluetooth_disabled"
            label: "Bluetooth"
            detail: !root.btAdapter ? "No adapter" : !root.btAdapter.enabled ? "Off" : root.btConnectedCount > 0 ? `${root.btConnectedCount} connected` : "On"
            checked: root.btAdapter?.enabled ?? false
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    Requests.popout("bluetooth");
                    return;
                }
                if (root.btAdapter)
                    root.btAdapter.enabled = !root.btAdapter.enabled;
            }
        }

        ToggleTile {
            icon: "coffee"
            label: "Keep awake"
            detail: Idle.keepAwake ? "Idle lock disabled" : Idle.inhibited ? "Inhibited by " + (Idle.joystickActive ? "controller" : "audio") : "Normal"
            checked: Idle.keepAwake
            onClicked: Idle.toggle()
        }

        ToggleTile {
            icon: "do_not_disturb_on"
            label: "Do not disturb"
            detail: ShellState.dnd ? "Popups silenced" : "Popups shown"
            checked: ShellState.dnd
            onClicked: {
                ShellState.toggle("dnd");
                Toast.showNotice(ShellState.dnd ? "Do Not Disturb enabled" : "Do Not Disturb disabled", "", ShellState.dnd ? "notifications_off" : "notifications");
            }
        }

        ToggleTile {
            icon: Config.appearance.mode === "paper" ? "light_mode" : "dark_mode"
            label: Config.appearance.mode === "paper" ? "Paper (Light)" : "Ink (Dark)"
            detail: "Look mode"
            checked: Config.appearance.mode === "paper"
            onClicked: Config.setAppearance("mode", Config.appearance.mode === "paper" ? "ink" : "paper", ["paper", "ink"])
        }

        ToggleTile {
            icon: root.profileIcon(PowerProfiles.profile)
            label: root.profileName(PowerProfiles.profile)
            detail: "Power profile"
            checked: PowerProfiles.profile === PowerProfile.Performance
            onClicked: {
                const order = [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance];
                let i = (order.indexOf(PowerProfiles.profile) + 1) % order.length;
                if (order[i] === PowerProfile.Performance && !PowerProfiles.hasPerformanceProfile)
                    i = 0;
                PowerProfiles.profile = order[i];
                Toast.showNotice("Power Profile", root.profileName(order[i]), root.profileIcon(order[i]));
            }
        }

        ToggleTile {
            icon: "nightlight"
            label: "Night light"
            detail: NightLight.available ? (NightLight.enabled ? `${NightLight.temp}K warm` : "Off") : "Not installed"
            checked: NightLight.enabled
            onClicked: NightLight.toggle()
        }

        ToggleTile {
            icon: "push_pin"
            label: "Pin rail"
            detail: ShellState.barPinned ? "Always out" : "Auto-hide"
            checked: ShellState.barPinned
            onClicked: ShellState.toggle("barPinned")
        }

        ToggleTile {
            icon: "sports_esports"
            label: "Game mode"
            detail: GameMode.enabled ? "Popups off" : "Normal"
            checked: GameMode.enabled
            onClicked: GameMode.toggle()
        }

        ToggleTile {
            icon: "schedule"
            label: "Desk clock"
            detail: ShellState.desktopClock ? "Shown" : "Hidden"
            checked: ShellState.desktopClock
            onClicked: ShellState.toggle("desktopClock")
        }

        ToggleTile {
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            icon: Recorder.recording ? "stop_circle" : "screen_record"
            label: Recorder.recording ? "Recording" : "Screen record"
            detail: Recorder.recording ? `${Recorder.formatted} · Click to stop` : (Recorder.available ? `${Recorder.backend} · R-click region` : "Not installed")
            checked: Recorder.recording
            onClicked: mouse => Recorder.toggle(mouse.button === Qt.RightButton)
        }

        ToggleTile {
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            icon: FocusTimer.running ? "timer" : "hourglass_empty"
            label: FocusTimer.totalSecs > 0 ? `Focus ${FocusTimer.formatted}` : "Focus 25m"
            detail: FocusTimer.running ? "Running · R-click stop" : (FocusTimer.totalSecs > 0 ? "Paused · R-click stop" : "Pomodoro timer")
            checked: FocusTimer.running
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    FocusTimer.stop();
                    return;
                }
                if (FocusTimer.totalSecs > 0)
                    FocusTimer.togglePause();
                else
                    FocusTimer.startMinutes(25);
            }
        }

        ToggleTile {
            visible: Hdr.active !== null
            Layout.columnSpan: 2
            icon: Hdr.active?.on ? "hdr_on" : "hdr_off"
            label: "HDR"
            detail: `${Hdr.activeName} · ${Hdr.active?.on ? "HDR" : "SDR"}`
            checked: Hdr.active?.on ?? false
            onClicked: Hdr.toggle(Hdr.activeName)
        }
    }

    // Inline quick levels
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        IconButton {
            icon: Audio.muted ? "volume_off" : "volume_up"
            onClicked: Audio.toggleMute(Audio.sink)
        }

        Slider {
            Layout.fillWidth: true
            value: Math.max(0, Math.min(1, Audio.volume / Audio.maxVolume))
            onMoved: v => Audio.setVolume(Audio.sink, v * Audio.maxVolume)
        }

        StyledText {
            Layout.preferredWidth: 34
            horizontalAlignment: Text.AlignRight
            text: Math.round(Audio.volume * 100) + "%"
            font.family: Config.fontFamilyMono
            font.pixelSize: Config.fontSize - 2
            color: Colours.surfaceVariantText
        }

        IconButton {
            visible: Audio.source !== null
            icon: Audio.sourceMuted ? "mic_off" : "mic"
            checked: Audio.sourceMuted
            size: 28
            iconSize: Config.iconSize - 4
            onClicked: Audio.toggleMute(Audio.source)
        }
    }

    RowLayout {
        visible: Brightness.valueFor(root.primaryScreen) >= 0 || Brightness.monitors.length > 0
        Layout.fillWidth: true
        spacing: 8

        readonly property string monName: Brightness.valueFor(root.primaryScreen) >= 0 ? root.primaryScreen : (Brightness.monitors[0]?.name ?? "")

        IconButton {
            icon: "brightness_6"
        }

        Slider {
            Layout.fillWidth: true
            value: Math.max(0, Brightness.valueFor(parent.monName))
            onMoved: v => Brightness.set(parent.monName, v)
        }

        StyledText {
            Layout.preferredWidth: 34
            horizontalAlignment: Text.AlignRight
            text: Math.round(Math.max(0, Brightness.valueFor(parent.monName)) * 100) + "%"
            font.family: Config.fontFamilyMono
            font.pixelSize: Config.fontSize - 2
            color: Colours.surfaceVariantText
        }
    }

    // Quick tools
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Chip {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            icon: "screenshot_region"
            text: "Region"
            onClicked: {
                Requests.closePopouts();
                Picker.start("save");
            }
        }
        Chip {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            icon: "screenshot_monitor"
            text: "Screen"
            onClicked: {
                Requests.closePopouts();
                Picker.fullscreen();
            }
        }
        Chip {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            icon: "colorize"
            text: "Color"
            onClicked: {
                Requests.closePopouts();
                Picker.pickColor();
            }
        }
        Chip {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            icon: "content_paste"
            text: "Clips"
            onClicked: {
                Requests.closePopouts();
                Clipboard.show();
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Chip {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            icon: "wallpaper"
            text: "Wall"
            onClicked: Wallpaper.next()
        }
        Chip {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            icon: FocusTimer.running ? "pause" : FocusTimer.totalSecs > 0 ? "play_arrow" : "timer"
            text: FocusTimer.totalSecs > 0 ? FocusTimer.formatted : "Focus"
            checked: FocusTimer.running
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    FocusTimer.stop();
                    return;
                }
                if (FocusTimer.totalSecs > 0)
                    FocusTimer.togglePause();
                else
                    FocusTimer.startMinutes(25);
            }
        }
        Chip {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            icon: "dashboard"
            text: "Dash"
            onClicked: {
                Requests.closePopouts();
                Requests.openDashboard();
            }
        }
        Chip {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            icon: KeyboardLayout.layouts.length > 0 ? "keyboard" : "vpn_key"
            text: KeyboardLayout.layouts.length > 0 ? KeyboardLayout.shortName : "VPN"
            checked: KeyboardLayout.layouts.length === 0 && Vpn.active.length > 0
            onClicked: {
                if (KeyboardLayout.layouts.length > 0)
                    KeyboardLayout.switchNext();
                else
                    Requests.popout("network");
            }
        }
    }

    ListItem {
        visible: root.laptop
        Layout.fillWidth: true
        icon: UPower.onBattery ? "battery_5_bar" : "battery_charging_full"
        title: `Battery ${Math.round((UPower.displayDevice?.percentage ?? 0) * 100)}%`
        subtitle: {
            const d = UPower.displayDevice;
            if (!d)
                return "";
            const secs = UPower.onBattery ? d.timeToEmpty : d.timeToFull;
            if (!secs)
                return UPower.onBattery ? "Discharging" : "Charging";
            const h = Math.floor(secs / 3600), m = Math.round((secs % 3600) / 60);
            return (UPower.onBattery ? "" : "Full in ") + (h ? `${h} h ` : "") + `${m} min` + (UPower.onBattery ? " left" : "");
        }
    }

    SectionLabel {
        Layout.fillWidth: true
        Layout.topMargin: 2
        text: "Session"
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        SessionButton {
            icon: "lock"
            label: "Lock"
            onActivated: Session.lock()
        }

        SessionButton {
            icon: "bedtime"
            label: "Sleep"
            onActivated: Session.suspend()
        }

        SessionButton {
            icon: "logout"
            label: "Log out"
            danger: true
            onActivated: Session.logout()
        }

        SessionButton {
            icon: "restart_alt"
            label: "Reboot"
            danger: true
            onActivated: Session.reboot()
        }

        SessionButton {
            icon: "power_settings_new"
            label: "Shut down"
            danger: true
            onActivated: Session.shutdown()
        }
    }
}
