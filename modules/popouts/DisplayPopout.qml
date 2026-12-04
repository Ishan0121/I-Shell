import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"
import "../../components"

ColumnLayout {
    id: root

    readonly property string internalLabel: Compositor.monitors.find(u => /^(eDP|LVDS|DSI)/i.test(u.name))?.name ?? "Built-in Display"

    width: Config.popouts.width
    spacing: 6

    SectionLabel {
        Layout.fillWidth: true
        text: "Brightness"

        Chip {
            icon: "settings"
            text: "Display"
            onClicked: {
                Requests.closePopouts();
                Requests.openSettings();
            }
        }
    }

    StyledText {
        visible: Brightness.monitors.length === 0
        Layout.fillWidth: true
        text: "No controllable displays found"
        color: Colours.surfaceVariantText
        font.pixelSize: Config.fontSize - 1
    }

    Repeater {
        model: Brightness.monitors

        RowLayout {
            required property var modelData

            Layout.fillWidth: true
            spacing: 8

            IconButton {
                icon: modelData.kind === "backlight" ? "brightness_6" : "monitor"
                onClicked: Brightness.set(modelData.name, modelData.value > 0.5 ? 0.35 : 0.8)
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: modelData.name === "internal" ? root.internalLabel : modelData.name
                    font.pixelSize: Config.fontSize - 1
                    color: Colours.surfaceVariantText
                }

                Slider {
                    Layout.fillWidth: true
                    value: Math.max(0, Math.min(1, modelData.value))
                    onMoved: v => Brightness.set(modelData.name, v)
                }
            }

            StyledText {
                Layout.preferredWidth: 44
                horizontalAlignment: Text.AlignRight
                text: modelData.value >= 0 ? Math.round(modelData.value * 100) + "%" : "—"
                font.family: Config.fontFamilyMono
                font.pixelSize: Config.fontSize - 1
                color: Colours.surfaceVariantText
            }
        }
    }

    SectionLabel {
        Layout.fillWidth: true
        Layout.topMargin: 6
        text: "Night Light"
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        MaterialIcon {
            text: "nightlight"
            font.pixelSize: Config.iconSize - 2
            color: NightLight.enabled ? Theme.accent : Colours.surfaceVariantText
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: "Blue light filter"
                color: Colours.surfaceText
                font.pixelSize: Config.fontSize
            }

            StyledText {
                Layout.fillWidth: true
                text: NightLight.available ? `${NightLight.backend} · ${NightLight.temp}K` : "Install wlsunset, hyprsunset, or gammastep"
                color: Colours.surfaceVariantText
                font.pixelSize: Config.fontSize - 2
                elide: Text.ElideRight
            }
        }

        Toggle {
            checked: NightLight.enabled
            onToggled: NightLight.toggle()
        }
    }

    RowLayout {
        visible: NightLight.available
        Layout.fillWidth: true
        spacing: 8

        IconButton {
            icon: "thermostat"
            onClicked: NightLight.setTemp(4500)
        }

        Slider {
            Layout.fillWidth: true
            value: Math.max(0, Math.min(1, (NightLight.temp - 2500) / 4000))
            onMoved: v => NightLight.setTemp(Math.round(2500 + v * 4000))
        }

        StyledText {
            Layout.preferredWidth: 52
            horizontalAlignment: Text.AlignRight
            text: `${NightLight.temp}K`
            font.family: Config.fontFamilyMono
            font.pixelSize: Config.fontSize - 1
            color: Colours.surfaceVariantText
        }
    }
}
