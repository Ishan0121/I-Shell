import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"
import "../../components"

// Month view with event dots; the selected day's events underneath.
ColumnLayout {
    id: root

    width: 7 * 38 + 6 * 2
    spacing: 8

    CalendarView {
        id: cal

        Layout.fillWidth: true
        Layout.preferredWidth: root.width
    }

    RowLayout {
        visible: Weather.ready
        Layout.fillWidth: true
        spacing: 8

        MaterialIcon {
            text: Weather.icon
            font.pixelSize: Config.iconSize - 3
            color: Theme.accent
        }

        StyledText {
            Layout.fillWidth: true
            text: `${Weather.tempC}°C · ${Weather.condition}` + (Weather.city ? ` (${Weather.city})` : "")
            font.pixelSize: Config.fontSize - 1
            color: Colours.surfaceVariantText
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        MaterialIcon {
            text: "timer"
            font.pixelSize: Config.iconSize - 4
            color: FocusTimer.running ? Theme.accent : Colours.surfaceVariantText
        }

        StyledText {
            Layout.fillWidth: true
            text: FocusTimer.remainingSecs > 0 ? FocusTimer.formatted : "Focus Timer"
            font.family: FocusTimer.remainingSecs > 0 ? Config.fontFamilyMono : Config.fontFamily
            font.weight: FocusTimer.running ? Font.DemiBold : Font.Normal
        }

        Chip {
            visible: FocusTimer.remainingSecs === 0
            text: "5m"
            onClicked: FocusTimer.startMinutes(5)
        }
        Chip {
            visible: FocusTimer.remainingSecs === 0
            text: "25m"
            onClicked: FocusTimer.startMinutes(25)
        }
        Chip {
            visible: FocusTimer.remainingSecs > 0
            text: FocusTimer.running ? "Pause" : "Resume"
            onClicked: FocusTimer.togglePause()
        }
        Chip {
            visible: FocusTimer.remainingSecs > 0
            text: "Stop"
            onClicked: FocusTimer.stop()
        }
    }

    EventList {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(implicitHeight, 4 * rowHeight)
        events: Calendar.eventsOn(cal.selected)
        grouped: false
        emptyText: Qt.formatDate(cal.selected, "d MMM") + " · nothing scheduled"
    }
}
