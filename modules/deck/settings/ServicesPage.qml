pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../../config"
import "../../../services"
import "../../../ui"

// Background services & integrations: Calendar (Google iCal + local .ics + reminders),
// Media lyrics, and system telemetry polling.
Item {
    id: root

    Row {
        width: parent.width
        spacing: 48

        // Left column: Calendar & Sync
        Column {
            width: (parent.width - 48) * 0.5
            spacing: 0

            Sub {
                width: parent.width
                en: "CALENDAR & SYNC"
                zh: "行事曆同步"
                extra: Calendar.syncing ? "SYNCING..." : `${Calendar.events.length} EVENTS`
            }
            Level {
                width: parent.width
                title: "UPCOMING WINDOW"
                zh: "顯示天數"
                readout: `${Config.calendar.upcomingDays} D`
                segments: 14
                value: Math.max(0, Math.min(1, (Config.calendar.upcomingDays - 1) / 29))
                defaultValue: (7 - 1) / 29
                onPicked: v => Config.setValue("calendar", "upcomingDays", Math.round(1 + v * 29))
            }
            Level {
                width: parent.width
                title: "REFRESH INTERVAL"
                zh: "更新間隔"
                readout: `${Config.calendar.refreshMinutes} M`
                segments: 11
                value: Math.max(0, Math.min(1, (Config.calendar.refreshMinutes - 5) / 55))
                defaultValue: (10 - 5) / 55
                onPicked: v => Config.setValue("calendar", "refreshMinutes", Math.round((5 + v * 55) / 5) * 5)
            }
            Check {
                width: parent.width
                title: "EVENT NOTIFICATIONS"
                zh: "行事曆通知"
                note: "NOTIFY FOR BIRTHDAYS, HOLIDAYS & UPCOMING EVENTS"
                on: Config.calendar.notifications
                onToggled: Config.setValue("calendar", "notifications", !Config.calendar.notifications)
            }
            Level {
                visible: Config.calendar.notifications
                width: parent.width
                title: "REMINDER LEAD TIME"
                zh: "提前提醒"
                readout: `${Config.calendar.reminderMinutes} MIN`
                segments: 5
                value: Math.max(0, Math.min(1, (Config.calendar.reminderMinutes - 5) / 25))
                defaultValue: (10 - 5) / 25
                onPicked: v => Config.setValue("calendar", "reminderMinutes", Math.round((5 + v * 25) / 5) * 5)
            }

            Item {
                width: 1
                height: 18
            }

            Sub {
                width: parent.width
                en: "GOOGLE CALENDAR (.ICS)"
                zh: "GOOGLE 行事曆"
                extra: `${Calendar.allGoogleIcsUrls().length} FEED(S)`
            }
            Lbl {
                topPadding: 8
                bottomPadding: 8
                text: Calendar.error !== ""
                    ? Calendar.error
                    : "PASTE GOOGLE CALENDAR SECRET .ICS ADDRESS OR PICK A HOLIDAY PRESET"
                color: Calendar.error !== "" ? Tokens.warn : Tokens.mute
                size: 9
            }
            Column {
                visible: Calendar.allGoogleIcsUrls().length > 0
                width: parent.width
                bottomPadding: 8
                spacing: 6

                Repeater {
                    model: Calendar.allGoogleIcsUrls()

                    Rectangle {
                        required property string modelData
                        required property int index

                        width: parent.width
                        height: 30
                        color: Tokens.surface2
                        border.width: 1
                        border.color: Tokens.line

                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 10
                            width: parent.width - 52
                            elide: Text.ElideRight
                            text: {
                                const m = modelData.match(/\/calendar\/ical\/([^/]+)\//i);
                                if (m && m[1])
                                    return `CALENDAR #${index + 1} · ${decodeURIComponent(m[1])}`;
                                const hm = modelData.match(/^https?:\/\/([^/]+)/i);
                                return `CALENDAR #${index + 1} · ${hm ? hm[1] : "PRIVATE FEED"}`;
                            }
                            color: Tokens.fg2
                            size: 9
                        }
                        Btn {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: ""
                            icon: "close"
                            onClicked: {
                                const target = modelData;
                                const next = Array.from(Config.calendar.googleIcsUrls ?? []).filter(u => String(u).trim() !== target);
                                Config.setValue("calendar", "googleIcsUrls", next);
                                if (String(Config.calendar.googleIcsUrl ?? "").trim() === target)
                                    Config.setValue("calendar", "googleIcsUrl", "");
                            }
                        }
                    }
                }
            }
            Flow {
                width: parent.width
                spacing: 8

                Rectangle {
                    width: Math.max(180, parent.width - 190)
                    height: 32
                    clip: true
                    color: Tokens.surface2
                    border.width: 1
                    border.color: gcalInput.activeFocus ? Tokens.accent : Tokens.line2

                    TextInput {
                        id: gcalInput

                        anchors.fill: parent
                        anchors.margins: 8
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        color: Tokens.fg
                        font.family: Tokens.mono
                        font.pixelSize: 11
                        onAccepted: {
                            const v = text.trim();
                            if (v === "")
                                return;
                            const cur = Calendar.allGoogleIcsUrls();
                            if (!cur.includes(v))
                                cur.push(v);
                            Config.setValue("calendar", "googleIcsUrls", cur);
                            text = "";
                        }

                        Lbl {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: !gcalInput.text
                            text: "HTTPS://CALENDAR.GOOGLE.COM/CALENDAR/ICAL/.../BASIC.ICS"
                            color: Tokens.mute
                            size: 9
                        }
                    }
                }

                Btn {
                    text: "ADD"
                    icon: "add"
                    onClicked: {
                        const v = gcalInput.text.trim();
                        if (v === "")
                            return;
                        const cur = Calendar.allGoogleIcsUrls();
                        if (!cur.includes(v))
                            cur.push(v);
                        Config.setValue("calendar", "googleIcsUrls", cur);
                        gcalInput.text = "";
                    }
                }
                Btn {
                    text: Calendar.syncing ? "SYNCING..." : "SYNC"
                    icon: "sync"
                    onClicked: Calendar.refresh()
                }
            }
            Flow {
                width: parent.width
                topPadding: 8
                spacing: 8

                Lbl {
                    height: 32
                    verticalAlignment: Text.AlignVCenter
                    text: "PRESETS:"
                    color: Tokens.mute
                    size: 9
                }
                Repeater {
                    model: [
                        ["INDIA HOLIDAYS", "https://calendar.google.com/calendar/ical/en.indian%23holiday%40group.v.calendar.google.com/public/basic.ics"],
                        ["US HOLIDAYS", "https://calendar.google.com/calendar/ical/en.usa%23holiday%40group.v.calendar.google.com/public/basic.ics"],
                        ["UK HOLIDAYS", "https://calendar.google.com/calendar/ical/en.uk%23holiday%40group.v.calendar.google.com/public/basic.ics"]
                    ]

                    Btn {
                        required property var modelData
                        readonly property bool added: Calendar.allGoogleIcsUrls().includes(modelData[1])
                        text: modelData[0]
                        icon: added ? "check" : "add"
                        picked: added
                        onClicked: {
                            const cur = Calendar.allGoogleIcsUrls();
                            if (!cur.includes(modelData[1])) {
                                cur.push(modelData[1]);
                                Config.setValue("calendar", "googleIcsUrls", cur);
                            }
                        }
                    }
                }
            }
        }

        // Right column: Local .ics imports + Media & Telemetry services
        Column {
            width: (parent.width - 48) * 0.5
            spacing: 0

            Sub {
                width: parent.width
                en: "LOCAL .ICS IMPORTS"
                zh: "本機行事曆匯入"
                extra: `${Calendar.localFiles.length} FILE(S)`
            }
            Lbl {
                topPadding: 8
                bottomPadding: 8
                text: `BIRTHDAYS & EXPORTS · STORED IN ${Calendar.dir}`
                color: Tokens.mute
                size: 9
            }
            Column {
                visible: Calendar.localFiles.length > 0
                width: parent.width
                bottomPadding: 8
                spacing: 6

                Repeater {
                    model: Calendar.localFiles

                    Rectangle {
                        required property string modelData

                        width: parent.width
                        height: 30
                        color: Tokens.surface2
                        border.width: 1
                        border.color: Tokens.line

                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 10
                            width: parent.width - 52
                            elide: Text.ElideRight
                            text: modelData
                            color: Tokens.fg2
                            size: 9
                        }
                        Btn {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: ""
                            icon: "close"
                            onClicked: Calendar.removeLocalIcs(modelData)
                        }
                    }
                }
            }
            Flow {
                width: parent.width
                spacing: 8

                Rectangle {
                    width: Math.max(180, parent.width - 210)
                    height: 32
                    clip: true
                    color: Tokens.surface2
                    border.width: 1
                    border.color: icsPathInput.activeFocus ? Tokens.accent : Tokens.line2

                    TextInput {
                        id: icsPathInput

                        anchors.fill: parent
                        anchors.margins: 8
                        verticalAlignment: TextInput.AlignVCenter
                        color: Tokens.fg
                        font.family: Tokens.mono
                        font.pixelSize: 11
                        onAccepted: {
                            Calendar.importIcs(text);
                            text = "";
                        }

                        Lbl {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: !icsPathInput.text
                            text: "~/DOWNLOADS/BIRTHDAYS.ICS"
                            color: Tokens.mute
                            size: 9
                        }
                    }
                }

                Btn {
                    text: "BROWSE"
                    icon: "folder_open"
                    onClicked: {
                        if (!icsPickProc.running)
                            icsPickProc.running = true;
                    }
                }
                Btn {
                    text: "IMPORT"
                    icon: "upload_file"
                    onClicked: {
                        Calendar.importIcs(icsPathInput.text);
                        icsPathInput.text = "";
                    }
                }
            }
            Process {
                id: icsPickProc

                command: [
                    "sh", "-c",
                    'if command -v zenity >/dev/null 2>&1; then zenity --file-selection --title="Select .ics Calendar" --file-filter="iCalendar (*.ics)|*.ics"; ' +
                    'elif command -v kdialog >/dev/null 2>&1; then kdialog --getopenfilename "$HOME/Downloads" "*.ics|iCalendar Files"; ' +
                    'else exit 2; fi'
                ]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const p = text.trim();
                        if (p !== "") {
                            icsPathInput.text = p;
                            Calendar.importIcs(p);
                            icsPathInput.text = "";
                        }
                    }
                }
                onExited: code => {
                    if (code === 2)
                        icsPathInput.forceActiveFocus();
                }
            }

            Item {
                width: 1
                height: 24
            }

            Sub {
                width: parent.width
                en: "MEDIA & TELEMETRY"
                zh: "媒體與監控"
                extra: `${Config.resources.interval} MS`
            }
            Check {
                width: parent.width
                title: "SYNCED LYRICS (LRCLIB)"
                zh: "同步歌詞"
                note: "FETCH TIMED LYRICS FOR CURRENT TRACK"
                on: Config.player.lyrics
                onToggled: Config.setValue("player", "lyrics", !Config.player.lyrics)
            }
            Level {
                width: parent.width
                title: "TELEMETRY INTERVAL"
                zh: "監控間隔"
                readout: `${(Config.resources.interval / 1000).toFixed(1)} S`
                segments: 18
                value: Math.max(0, Math.min(1, (Config.resources.interval - 500) / 4500))
                defaultValue: (2000 - 500) / 4500
                onPicked: v => Config.setValue("resources", "interval", Math.round((500 + v * 4500) / 250) * 250)
            }
        }
    }
}
