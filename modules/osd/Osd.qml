import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// Standalone overlay OSD per screen for volume, mic, brightness, lock keys, and custom IPC.
Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
        id: root

        required property ShellScreen modelData

        property string kind: "volume"   // volume | mic | brightness | lock | custom
        property string icon: ""
        property string label: ""
        property string detail: ""
        property real value: 0
        property real rawValue: 0
        property bool muted: false
        property bool lockOn: false
        property bool ready: false

        readonly property string osdSize: Config.osd.size || "normal"   // minimal | normal | large
        readonly property bool isMinimal: osdSize === "minimal"
        readonly property bool isNormal: osdSize === "normal"
        readonly property bool isLarge: osdSize === "large"
        readonly property string focusedScreen: (Compositor.focusedMonitor?.name ?? "") || ShellState.activeScreen
        readonly property string targetPref: Config.osd.displayTarget || "active"
        readonly property bool focused: targetPref === "all"
            || (targetPref === "active"
                ? (focusedScreen !== "" ? ((modelData?.name ?? "") === focusedScreen) : (Compositor.monitorFor(modelData)?.focused ?? false))
                : (modelData?.name ?? "") === targetPref)
        readonly property string position: Config.osd.position || "bottom-center"
        readonly property bool atTop: position.startsWith("top")
        readonly property bool atLeft: position.endsWith("left")
        readonly property bool atRight: position.endsWith("right")
        readonly property bool barPinned: ShellState.barPinned || !Config.bar.autoHide
        readonly property int segments: isMinimal ? 14 : isNormal ? 28 : 50
        readonly property bool overdrive: kind === "volume" && rawValue > 1.001

        function show(k: string, ic: string, val: real, isMuted: bool, det: string, force = false): void {
            if ((!ready && !force) || !Config.osd.enabled)
                return;
            root.kind = k;
            root.icon = ic;
            root.detail = det || "";
            const cap = k === "volume" ? Audio.maxVolume : 1.0;
            root.rawValue = Math.max(0, Math.min(cap, val));
            root.value = Math.max(0, Math.min(1, root.rawValue / cap));
            root.muted = isMuted;
            if (!panel.shown || panel.hiding)
                panel.show(200);
            hide.restart();
        }

        function showVolume(force = false): void {
            if (!focused || !Config.osd.volume)
                return;
            const ic = Audio.muted ? "volume_off" : Audio.volume > 0.5 ? "volume_up" : Audio.volume > 0 ? "volume_down" : "volume_mute";
            const desc = Audio.displayName(Audio.sink) || "";
            show("volume", ic, Audio.volume, Audio.muted, desc ? `PIPEWIRE · ${desc}` : "PIPEWIRE", force);
        }

        function showMic(force = false): void {
            if (!focused || !Config.osd.mic)
                return;
            const ic = Audio.sourceMuted ? "mic_off" : "mic";
            const desc = Audio.displayName(Audio.source) || "";
            show("mic", ic, Audio.sourceVolume, Audio.sourceMuted, desc ? `PIPEWIRE · ${desc}` : "PIPEWIRE", force);
        }

        function showBrightness(name: string, val: real): void {
            if (!Config.osd.brightness)
                return;
            const mine = name === modelData.name || (name === "internal" && (modelData.name.startsWith("eDP") || root.focused));
            if (!mine)
                return;
            const ic = val <= 0.01 ? "brightness_low" : val > 0.66 ? "brightness_high" : val > 0.33 ? "brightness_medium" : "brightness_low";
            show("brightness", ic, val, false, Brightness.backendFor(name) || `DISPLAY · ${modelData.name}`);
        }

        function showLock(name: string, on: bool): void {
            if (!focused || !Config.osd.lockKeys)
                return;
            root.label = name;
            root.lockOn = on;
            const ic = name.startsWith("CAPS") ? "keyboard_capslock" : name.startsWith("NUM") ? "pin" : "keyboard";
            show("lock", ic, on ? 1.0 : 0.0, !on, "KEYBOARD · LED", true);
        }

        screen: modelData
        visible: panel.shown || panel.hiding
        WlrLayershell.namespace: "i-shell-osd"
        WlrLayershell.layer: Config.osd.overlayLayer ? WlrLayer.Overlay : WlrLayer.Top
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"
        mask: Region {}

        anchors {
            top: atTop
            bottom: !atTop
            left: atLeft
            right: atRight
        }

        margins {
            top: atTop ? 24 + (Theme.barTop && barPinned ? Config.barWidth : 0) : 0
            bottom: !atTop ? 48 : 0
            left: atLeft ? 20 + (!Theme.barTop && !Theme.barRight && barPinned ? Config.barWidth : 0) : 0
            right: atRight ? 20 + (Theme.barRight && barPinned ? Config.barWidth : 0) : 0
        }

        implicitWidth: root.isMinimal ? (root.kind === "lock" ? 210 : 272) : root.isNormal ? (root.kind === "lock" ? 290 : 416) : (root.kind === "lock" ? 380 : 600)
        implicitHeight: root.isMinimal ? 44 : root.isNormal ? 68 : 106

        onVisibleChanged: {
            if (focused) {
                ShellState.osdActive = visible;
                ShellState.osdHeight = visible ? implicitHeight : 0;
            }
        }
        onImplicitHeightChanged: {
            if (focused && visible)
                ShellState.osdHeight = implicitHeight;
        }

        Timer {
            id: hide

            interval: Math.max(600, Config.osd.hideDelay || 2000)
            onTriggered: panel.hide(160)
        }

        // Ignore values that arrive while services initialise
        Timer {
            interval: 1500
            running: true
            onTriggered: root.ready = true
        }

        Connections {
            target: Audio

            function onVolumeChanged(): void {
                root.showVolume();
            }

            function onMutedChanged(): void {
                root.showVolume();
            }

            function onSourceVolumeChanged(): void {
                root.showMic();
            }

            function onSourceMutedChanged(): void {
                root.showMic();
            }

            function onOsdRequested(k: string): void {
                if (k === "mic")
                    root.showMic(true);
                else
                    root.showVolume(true);
            }
        }

        Connections {
            target: Brightness

            function onChanged(name: string, val: real): void {
                root.showBrightness(name, val);
            }
        }

        Connections {
            target: LockKeys

            function onCapsLockChanged(on: bool): void {
                root.showLock("CAPS LOCK", on);
            }

            function onNumLockChanged(on: bool): void {
                root.showLock("NUM LOCK", on);
            }

            function onScrollLockChanged(on: bool): void {
                root.showLock("SCROLL LOCK", on);
            }
        }

        Connections {
            target: Requests

            function onOsd(label: string, icon: string, val: real): void {
                if (!root.focused)
                    return;
                root.label = label;
                root.show("custom", icon || "tune", val, false, "I-SHELL · OSD", true);
            }
        }

        Wipe {
            id: panel

            dir: root.atTop ? "down" : "up"
            progress: 0
            anchors.fill: parent

            Rectangle {
                anchors.fill: parent
                color: Tokens.surface
                border.width: 1
                border.color: root.overdrive ? Tokens.warn : Tokens.line2

                Corners {
                    color: root.overdrive ? Tokens.warn : Tokens.accent
                }
            }

            Rectangle {
                id: iconBlock

                width: root.isMinimal ? 44 : root.isNormal ? 54 : 72
                height: parent.height
                color: (root.muted && root.kind !== "lock") || root.overdrive ? Tokens.warn : (root.kind === "lock" && !root.lockOn) ? Tokens.surface2 : Tokens.inv

                Icon {
                    anchors.centerIn: parent
                    text: root.icon
                    color: (root.muted && root.kind !== "lock") || root.overdrive ? "#111214" : (root.kind === "lock" && !root.lockOn) ? Tokens.mute : Tokens.invFg
                    font.pixelSize: root.isMinimal ? 19 : root.isNormal ? 23 : 28
                }
            }

            Item {
                id: middle

                x: iconBlock.width + (root.isMinimal ? 12 : root.isNormal ? 14 : 18)
                width: parent.width - iconBlock.width - number.width - (root.isMinimal ? 24 : root.isNormal ? 28 : 36)
                height: parent.height

                Row {
                    visible: !root.isMinimal
                    y: root.isNormal ? 9 : 13
                    spacing: 10

                    Tag {
                        text: root.kind === "lock" ? root.label : root.muted ? "MUTED" : root.kind === "volume" ? (root.overdrive ? "BOOST" : "VOLUME") : root.kind === "mic" ? "INPUT" : root.kind === "brightness" ? "BRIGHTNESS" : root.label
                        accent: root.kind === "lock" && root.lockOn
                    }
                    Txt {
                        visible: Tokens.zh && root.kind !== "lock" && root.isLarge
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.muted ? "靜音" : root.kind === "volume" ? "音量" : root.kind === "mic" ? "麥克風" : root.kind === "brightness" ? "亮度" : ""
                        color: Tokens.mute
                        font.family: Tokens.cjk
                        font.pixelSize: 11
                    }
                }
                Lbl {
                    visible: !root.isMinimal
                    anchors.right: parent.right
                    y: root.isNormal ? 13 : 17
                    width: Math.min(implicitWidth, Math.max(40, parent.width - (root.isNormal ? 110 : 170)))
                    elide: Text.ElideRight
                    text: root.detail
                }

                // Segmented meter for volume / mic / brightness / custom
                Row {
                    visible: root.kind !== "lock"
                    y: root.isMinimal ? Math.round((parent.height - 10) / 2) : root.isNormal ? 38 : 44
                    spacing: root.isMinimal ? 2 : 3

                    Repeater {
                        model: root.segments

                        Rectangle {
                            required property int index
                            readonly property int k: Math.round(root.value * root.segments)
                            readonly property real segGap: root.isMinimal ? 2 : 3

                            width: Math.max(2, (middle.width - (root.segments - 1) * segGap) / root.segments)
                            height: root.isMinimal ? 10 : root.isNormal ? 16 : 22
                            color: root.muted ? "transparent" : index < k ? (index === k - 1 ? Tokens.accent : (root.overdrive && index >= Math.round(root.segments / 1.5)) ? Tokens.warn : Tokens.fg) : Tokens.line2
                            border.width: root.muted ? 1 : 0
                            border.color: Tokens.line2
                        }
                    }
                }
                Repeater {
                    model: root.isLarge && root.kind !== "lock" ? 5 : 0

                    Lbl {
                        required property int index
                        readonly property int maxPct: root.kind === "volume" && Audio.maxVolume > 1.0 ? 150 : 100

                        x: index * (middle.width / 4) - (index === 4 ? implicitWidth : index === 0 ? 0 : implicitWidth / 2)
                        y: 74
                        text: Math.round(index * (maxPct / 4))
                        size: 9
                    }
                }

                // Lock key status banner
                Rectangle {
                    visible: root.kind === "lock"
                    y: root.isMinimal ? Math.round((parent.height - 20) / 2) : root.isNormal ? 36 : 48
                    width: parent.width
                    height: root.isMinimal ? 20 : 22
                    color: root.lockOn ? Tokens.alpha(Tokens.accent, 0.16) : Tokens.surface2
                    border.width: 1
                    border.color: root.lockOn ? Tokens.accent : Tokens.line2

                    Lbl {
                        anchors.centerIn: parent
                        strong: true
                        text: root.isMinimal ? root.label : (root.lockOn ? "STATE · ACTIVE" : "STATE · INACTIVE")
                        color: root.lockOn ? Tokens.fg : Tokens.mute
                        size: root.isMinimal ? 9 : 10
                    }
                }
            }

            Rectangle {
                x: number.x
                width: 1
                height: parent.height
                color: Tokens.line2
            }
            Item {
                id: number

                anchors.right: parent.right
                width: root.isMinimal ? (root.kind === "lock" ? 54 : 62) : root.isNormal ? (root.kind === "lock" ? 72 : 92) : (root.kind === "lock" ? 96 : 140)
                height: parent.height

                Roll {
                    visible: root.kind !== "lock"
                    anchors.centerIn: parent
                    value: String(Math.round(root.rawValue * 100)).padStart(3, "0")
                    family: Tokens.display
                    weight: Tokens.heavy
                    pixelSize: root.isMinimal ? 20 : root.isNormal ? 32 : 52
                    color: root.muted ? Tokens.mute : root.overdrive ? Tokens.warn : Tokens.fg
                }

                Txt {
                    visible: root.kind === "lock"
                    anchors.centerIn: parent
                    text: root.lockOn ? "ON" : "OFF"
                    font.family: Tokens.display
                    font.weight: Tokens.heavy
                    font.pixelSize: root.isMinimal ? 15 : root.isNormal ? 21 : 28
                    color: root.lockOn ? Tokens.accent : Tokens.mute
                }
            }
        }
    }
}
