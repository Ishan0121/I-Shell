import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import "../../config"
import "../../services"
import "../../components"
import "../../ui"
import "../notifications"

// Notification Center popout: filterable history (ALL / UNREAD / CRITICAL),
// live search, mark-all-read, DND toggle, and clear.
ColumnLayout {
    id: root

    property string filterText: ""
    property string category: "all"   // "all" | "unread" | "critical"
    readonly property bool needsKeyboard: filterInput.activeFocus
    readonly property var filteredList: {
        const q = filterText.trim().toLowerCase();
        return Notifs.list.filter(e => {
            if (category === "unread" && e.read)
                return false;
            if (category === "critical" && e.urgency !== NotificationUrgency.Critical)
                return false;
            if (!q)
                return true;
            return (e.summary ?? "").toLowerCase().includes(q)
                || (e.body ?? "").toLowerCase().includes(q)
                || (e.appName ?? "").toLowerCase().includes(q);
        });
    }

    width: Config.notifications.width + 20
    spacing: 8

    Component.onCompleted: Notifs.checkConflict()

    Rectangle {
        visible: Notifs.conflictDaemon !== ""
        Layout.fillWidth: true
        implicitHeight: conflictCol.implicitHeight + 16
        color: Tokens.warnBg
        border.width: 1
        border.color: Tokens.warn

        ColumnLayout {
            id: conflictCol

            anchors.fill: parent
            anchors.margins: 8
            spacing: 4

            Lbl {
                Layout.fillWidth: true
                text: `CONFLICT: ${Notifs.conflictDaemon.toUpperCase()} OWNS NOTIFICATIONS`
                color: Tokens.warnFg
                font.weight: Font.Bold
            }

            Txt {
                Layout.fillWidth: true
                text: `Stop ${Notifs.conflictDaemon} (e.g. systemctl --user disable --now ${Notifs.conflictDaemon}.service) so I-Shell can receive notifications.`
                color: Tokens.warnFg
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Tag {
            text: "NOTIFICATIONS"
        }

        Lbl {
            Layout.fillWidth: true
            text: Notifs.unread > 0 ? `${Notifs.unread} NEW · ${Notifs.list.length}` : `${Notifs.list.length} SAVED`
        }

        Btn {
            visible: Notifs.unread > 0
            icon: "done_all"
            text: "READ"
            onClicked: Notifs.markAllRead()
        }

        Btn {
            visible: Notifs.list.length > 0
            icon: "clear_all"
            text: "CLEAR"
            onClicked: Notifs.clearAll()
        }

        Btn {
            icon: ShellState.dnd ? "do_not_disturb_on" : "do_not_disturb_off"
            text: ShellState.dnd ? "DND ON" : "DND"
            picked: ShellState.dnd
            onClicked: {
                ShellState.toggle("dnd");
                Toast.showNotice(
                    ShellState.dnd ? "Do Not Disturb enabled" : "Do Not Disturb disabled",
                    "",
                    ShellState.dnd ? "notifications_off" : "notifications"
                );
            }
        }
    }

    // Category filter tabs
    RowLayout {
        visible: Notifs.list.length > 0
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: [
                ["all", `ALL (${Notifs.list.length})`],
                ["unread", `UNREAD (${Notifs.unread})`],
                ["critical", "CRITICAL"]
            ]

            Btn {
                required property var modelData

                text: modelData[1]
                picked: root.category === modelData[0]
                onClicked: root.category = modelData[0]
            }
        }

        Item {
            Layout.fillWidth: true
        }
    }

    // Search / filter field
    Rectangle {
        visible: Notifs.list.length > 0
        Layout.fillWidth: true
        implicitHeight: 32
        color: Tokens.surface2
        border.width: 1
        border.color: filterInput.activeFocus ? Tokens.accent : Tokens.line2

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 6

            Icon {
                text: "search"
                color: Tokens.mute
                font.pixelSize: 16
            }

            TextInput {
                id: filterInput

                Layout.fillWidth: true
                renderType: Text.NativeRendering
                color: Tokens.fg
                font.family: Tokens.mono
                font.pixelSize: 12
                onTextChanged: root.filterText = text

                Lbl {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: !filterInput.text
                    text: "FILTER BY APP OR TEXT..."
                    color: Tokens.mute
                }
            }

            Icon {
                visible: filterInput.text !== ""
                text: "close"
                color: Tokens.mute
                font.pixelSize: 15

                MouseArea {
                    anchors.fill: parent
                    onClicked: filterInput.text = ""
                }
            }
        }
    }

    Rectangle {
        visible: root.filteredList.length === 0
        Layout.fillWidth: true
        implicitHeight: 110
        color: "transparent"
        border.width: 1
        border.color: Tokens.line2

        Column {
            anchors.centerIn: parent
            spacing: 6

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                text: ShellState.dnd ? "notifications_off" : "notifications_none"
                color: Tokens.mute
                font.pixelSize: 26
            }

            Lbl {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Notifs.list.length === 0 ? (ShellState.dnd ? "DO NOT DISTURB · SILENT" : "NO NOTIFICATIONS") : "NO MATCHING NOTIFICATIONS"
            }
        }
    }

    ListView {
        id: list

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(540, contentHeight)
        visible: root.filteredList.length > 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel {
            values: root.filteredList
            objectProp: "key"
        }
        spacing: 6

        delegate: NotifCard {
            required property var modelData

            width: list.width
            entry: modelData
            compact: true
            onDismissed: Notifs.remove(entry.key)
        }
    }
}
