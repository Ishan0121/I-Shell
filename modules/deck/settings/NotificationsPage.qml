import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../config"
import "../../../services"
import "../../../ui"

// Notification settings, rules, and archive.
Item {
    id: root

    readonly property var byApp: {
        const m = {};
        for (const n of Notifs.list)
            m[n.appName || "—"] = (m[n.appName || "—"] ?? 0) + 1;
        return Object.entries(m).sort((a, b) => b[1] - a[1]).slice(0, 6);
    }

    component Choice: Row {
        id: ch

        property list<var> options   // [[value, label]]
        property var value
        signal chose(var v)

        spacing: 6

        Repeater {
            model: ch.options

            Btn {
                required property var modelData

                text: modelData[1]
                picked: ch.value === modelData[0]
                onClicked: ch.chose(modelData[0])
            }
        }
    }

    Row {
        width: parent.width
        spacing: 48

        Column {
            width: (parent.width - 48) * 0.5

            Check {
                width: parent.width
                title: "DO NOT DISTURB"
                zh: "勿擾"
                note: "CARDS ARE KEPT IN HISTORY, POPUPS SILENCED"
                on: ShellState.dnd
                onToggled: ShellState.toggle("dnd")
            }
            Check {
                width: parent.width
                title: "RESPECT APP TIMEOUT"
                zh: "依來源逾時"
                note: "HONOUR EXPIRE TIMEOUT SENT BY APPLICATIONS"
                on: Config.notifications.respectExpireTimeout
                onToggled: Config.setValue("notifications", "respectExpireTimeout", !Config.notifications.respectExpireTimeout)
            }

            Flow {
                width: parent.width
                topPadding: 10
                spacing: 6

                Btn {
                    text: "ACTIVE DISPLAY"
                    picked: !Config.notifications.allMonitors && (Config.notifications.displayTarget || "active") === "active"
                    onClicked: {
                        Config.setValue("notifications", "allMonitors", false);
                        Config.setValue("notifications", "displayTarget", "active");
                    }
                }
                Btn {
                    text: "ALL DISPLAYS"
                    picked: Config.notifications.allMonitors || (Config.notifications.displayTarget || "active") === "all"
                    onClicked: {
                        Config.setValue("notifications", "allMonitors", false);
                        Config.setValue("notifications", "displayTarget", "all");
                    }
                }
                Repeater {
                    model: Quickshell.screens

                    Btn {
                        required property ShellScreen modelData
                        required property int index

                        text: `DISPLAY ${index + 1} · ${modelData.name}`
                        picked: !Config.notifications.allMonitors && (Config.notifications.displayTarget || "active") === modelData.name
                        onClicked: {
                            Config.setValue("notifications", "allMonitors", false);
                            Config.setValue("notifications", "displayTarget", modelData.name);
                        }
                    }
                }
            }

            Item {
                width: 1
                height: 18
            }

            Sub {
                width: parent.width
                en: "SOUND FEEDBACK"
                zh: "音效回饋"
                extra: Config.sounds.enabled ? `${Math.round(Config.sounds.volume * 100)}%` : "MUTED"
            }

            Check {
                width: parent.width
                title: "SOUND EFFECTS"
                zh: "啟用音效"
                note: "PLAY AUDIO FEEDBACK FOR NOTIFICATIONS & ACTIONS"
                on: Config.sounds.enabled
                onToggled: Config.setValue("sounds", "enabled", !Config.sounds.enabled)
            }

            Check {
                width: parent.width
                title: "NOTIFICATION SOUNDS"
                zh: "通知音效"
                note: Sound.available ? "PLAY AUDIO FEEDBACK ON INCOMING NOTIFICATIONS" : "INSTALL PIPEWIRE OR QTMULTIMEDIA"
                on: Config.sounds.enabled && Config.sounds.notifications
                onToggled: {
                    if (!Config.sounds.enabled)
                        Config.setValue("sounds", "enabled", true);
                    Config.setValue("sounds", "notifications", !Config.sounds.notifications);
                }
            }

            Check {
                width: parent.width
                title: "VOLUME CLICKS"
                zh: "音量提示音"
                note: "PLAY SUBTLE TICK WHEN ADJUSTING VOLUME"
                on: Config.sounds.volumeFeedback
                onToggled: Config.setValue("sounds", "volumeFeedback", !Config.sounds.volumeFeedback)
            }

            Level {
                width: parent.width
                title: "MASTER SOUND VOLUME"
                zh: "音效音量"
                readout: `${Math.round(Config.sounds.volume * 100)}%`
                segments: 20
                value: Config.sounds.volume
                defaultValue: 0.50
                onPicked: v => Config.setValue("sounds", "volume", Math.round(v * 20) / 20)
            }

            Level {
                width: parent.width
                title: "NOTIFICATION SOUND LEVEL"
                zh: "通知音量"
                readout: `${Math.round(Config.sounds.notificationVolume * 100)}%`
                segments: 20
                value: Config.sounds.notificationVolume
                defaultValue: 0.70
                onPicked: v => Config.setValue("sounds", "notificationVolume", Math.round(v * 20) / 20)
            }

            Level {
                width: parent.width
                title: "VOLUME CLICK LEVEL"
                zh: "按鍵音量"
                readout: `${Math.round(Config.sounds.volumeFeedbackVolume * 100)}%`
                segments: 20
                value: Config.sounds.volumeFeedbackVolume
                defaultValue: 0.55
                onPicked: v => Config.setValue("sounds", "volumeFeedbackVolume", Math.round(v * 20) / 20)
            }

            Row {
                topPadding: 8
                spacing: 8

                Btn {
                    text: "TEST SOUND"
                    icon: "volume_up"
                    onClicked: Sound.playFile(Config.sounds.normalSound, Config.sounds.notificationVolume)
                }
            }
            Check {
                width: parent.width
                title: "OVERLAY LAYER"
                zh: "覆蓋層"
                note: "SHOW POPUPS ABOVE FULLSCREEN WINDOWS"
                on: Config.notifications.overlayLayer
                onToggled: Config.setValue("notifications", "overlayLayer", !Config.notifications.overlayLayer)
            }
            Check {
                width: parent.width
                title: "COUNTDOWN PROGRESS"
                zh: "進度條"
                note: "SHOW REMAINING TIME BAR ON POPUP CARDS"
                on: Config.notifications.showProgress
                onToggled: Config.setValue("notifications", "showProgress", !Config.notifications.showProgress)
            }

            Item {
                width: 1
                height: 16
            }
            Sub {
                width: parent.width
                en: "DURATION"
                zh: "停留時間"
                extra: "CONFIG · NOTIFICATIONS"
            }
            Lbl {
                topPadding: 14
                bottomPadding: 8
                text: Tokens.bi("LOW URGENCY", "低優先")
            }
            Choice {
                options: [[2000, "2 S"], [3500, "3.5 S"], [5000, "5 S"], [8000, "8 S"]]
                value: Config.notifications.lowTimeout
                onChose: v => Config.setValue("notifications", "lowTimeout", v)
            }
            Lbl {
                topPadding: 14
                bottomPadding: 8
                text: Tokens.bi("NORMAL", "一般")
            }
            Choice {
                options: [[3000, "3 S"], [5000, "5 S"], [8000, "8 S"], [12000, "12 S"], [0, "STAY"]]
                value: Config.notifications.timeout
                onChose: v => Config.setValue("notifications", "timeout", v)
            }
            Lbl {
                topPadding: 16
                bottomPadding: 8
                text: Tokens.bi("CRITICAL", "緊急")
            }
            Choice {
                options: [[0, "STAY"], [10000, "10 S"], [30000, "30 S"]]
                value: Config.notifications.criticalTimeout
                onChose: v => Config.setValue("notifications", "criticalTimeout", v)
            }
            Level {
                width: parent.width
                title: "POPUP WIDTH"
                zh: "通知寬度"
                readout: `${Config.notifications.width} PX`
                segments: 18
                value: Math.max(0, Math.min(1, (Config.notifications.width - 300) / 180))
                defaultValue: (380 - 300) / 180
                onPicked: v => Config.setValue("notifications", "width", Math.round((300 + v * 180) / 10) * 10)
            }
            Level {
                width: parent.width
                title: "HISTORY LIMIT"
                zh: "歷史上限"
                readout: `${Config.notifications.maxHistory}`
                segments: 18
                value: Math.max(0, Math.min(1, (Config.notifications.maxHistory - 50) / 450))
                defaultValue: (200 - 50) / 450
                onPicked: v => Config.setValue("notifications", "maxHistory", Math.round((50 + v * 450) / 25) * 25)
            }

            Item {
                width: 1
                height: 20
            }
            Sub {
                width: parent.width
                en: "POSITION"
                zh: "位置"
                extra: Config.notifications.position.toUpperCase()
            }
            Rectangle {
                width: Math.min(480, parent.width)
                height: 180
                color: "transparent"
                border.width: 1
                border.color: Tokens.line3

                Repeater {
                    model: ["top-left", "top-center", "top-right", "bottom-left", "bottom-center", "bottom-right"]

                    Rectangle {
                        id: corner

                        required property string modelData
                        readonly property bool cur: Config.notifications.position === modelData

                        x: modelData.endsWith("left") ? 14 : modelData.endsWith("center") ? (parent.width - width) / 2 : parent.width - width - 14
                        y: modelData.startsWith("top") ? 14 : parent.height - height - 14
                        width: Math.max(64, Math.min(136, (parent.width - 56) / 3))
                        height: 68
                        color: cur ? Tokens.inv : cHov.hovered ? Tokens.surface2 : "transparent"
                        border.width: cur ? 0 : 1
                        border.color: Tokens.line2

                        Column {
                            x: 10
                            y: 10
                            spacing: 5

                            Repeater {
                                model: [96, 68]

                                Rectangle {
                                    required property int modelData

                                    width: Math.max(16, Math.min(modelData, corner.width - 20))
                                    height: 5
                                    color: corner.cur ? Tokens.invFg : Tokens.line3
                                }
                            }
                        }
                        Lbl {
                            x: 10
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 8
                            text: corner.modelData
                            color: corner.cur ? Tokens.accent : Tokens.mute
                            size: 9
                        }
                        HoverHandler {
                            id: cHov
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: Config.setValue("notifications", "position", corner.modelData)
                        }
                    }
                }
            }
        }

        Column {
            width: (parent.width - 48) * 0.5

            Sub {
                width: parent.width
                en: "ARCHIVE"
                zh: "紀錄"
                extra: `${Notifs.list.length} / ${Config.notifications.maxHistory} KEPT · ${Notifs.unread} UNREAD`
            }
            Flow {
                width: parent.width
                topPadding: 14
                bottomPadding: 14
                spacing: 8

                Btn {
                    text: "TEST POPUP"
                    icon: "notifications_active"
                    onClicked: Quickshell.execDetached(["notify-send", "-a", "I-Shell", "-i", "notifications", "Notification Test", "Popups, actions, and history are operational."])
                }
                Btn {
                    text: "MARK ALL READ"
                    enabled: Notifs.unread > 0
                    onClicked: Notifs.markAllRead()
                }
                Btn {
                    text: "CLEAR ALL"
                    icon: "delete_sweep"
                    enabled: Notifs.list.length > 0
                    onClicked: Notifs.clearAll()
                }
            }

            Sub {
                width: parent.width
                en: "FILTER RULES"
                zh: "過濾規則"
                extra: `${(Config.notifications.rules ?? []).length} ACTIVE`
            }
            Lbl {
                visible: (Config.notifications.rules ?? []).length === 0
                topPadding: 10
                bottomPadding: 14
                text: "NO MUTED APPS OR RULES · CLICK BELL-OFF ON ANY POPUP OR ADD ONE BELOW"
            }
            RowLayout {
                width: parent.width
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 100
                    Layout.topMargin: 10
                    Layout.bottomMargin: 12
                    height: 32
                    color: Tokens.surface2
                    border.width: 1
                    border.color: ruleInput.activeFocus ? Tokens.accent : Tokens.line2

                    TextInput {
                        id: ruleInput

                        anchors.fill: parent
                        anchors.margins: 8
                        verticalAlignment: TextInput.AlignVCenter
                        renderType: Text.NativeRendering
                        color: Tokens.fg
                        font.family: Tokens.mono
                        font.pixelSize: 12
                        onAccepted: {
                            if (text.trim()) {
                                Notifs.addRule(text, "mute");
                                text = "";
                            }
                        }

                        Lbl {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: !ruleInput.text
                            text: "APP OR /REGEX/ OR *GLOB*..."
                            color: Tokens.mute
                        }
                    }
                }
                Btn {
                    Layout.topMargin: 10
                    Layout.bottomMargin: 12
                    text: "MUTE"
                    enabled: ruleInput.text.trim() !== ""
                    onClicked: {
                        Notifs.addRule(ruleInput.text, "mute");
                        ruleInput.text = "";
                    }
                }
                Btn {
                    Layout.topMargin: 10
                    Layout.bottomMargin: 12
                    text: "HIDE"
                    enabled: ruleInput.text.trim() !== ""
                    onClicked: {
                        Notifs.addRule(ruleInput.text, "hide");
                        ruleInput.text = "";
                    }
                }
                Btn {
                    Layout.topMargin: 10
                    Layout.bottomMargin: 12
                    text: "BLOCK"
                    enabled: ruleInput.text.trim() !== ""
                    onClicked: {
                        Notifs.addRule(ruleInput.text, "block");
                        ruleInput.text = "";
                    }
                }
            }
            Repeater {
                model: Config.notifications.rules ?? []

                Item {
                    required property var modelData
                    required property int index

                    width: (root.width - 48) * 0.5
                    height: 32

                    Tag {
                        y: 6
                        text: ((parent.modelData.field === "app" ? "APP " : "") + (parent.modelData.action || "mute")).toUpperCase()
                    }
                    Txt {
                        x: 106
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, parent.width - 106 - removeBtn.width - 12)
                        elide: Text.ElideRight
                        text: parent.modelData.pattern ?? ""
                        font.family: Tokens.mono
                        font.pixelSize: 12
                    }
                    Btn {
                        id: removeBtn
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "REMOVE"
                        onClicked: Notifs.removeRule(parent.index)
                    }
                }
            }

            Item {
                width: 1
                height: 16
            }
            Lbl {
                bottomPadding: 8
                text: Tokens.bi("BY APPLICATION", "依來源")
            }
            Repeater {
                model: root.byApp

                Item {
                    required property var modelData

                    width: (root.width - 48) * 0.5
                    height: 30

                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 200
                        text: parent.modelData[0]
                        font.family: Tokens.display
                        font.weight: Tokens.bold
                    }
                    Rectangle {
                        x: 210
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, (parent.width - 290) * parent.modelData[1] / Math.max(1, root.byApp[0][1]))
                        height: 12
                        color: Tokens.fg
                    }
                    Lbl {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        strong: true
                        text: String(parent.modelData[1]).padStart(3, "0")
                    }
                }
            }
            Item {
                width: 1
                height: 14
            }
            Lbl {
                bottomPadding: 6
                text: Tokens.bi("LATEST", "最近")
            }
            Repeater {
                model: Notifs.list.slice(0, 6)

                Item {
                    required property var modelData

                    width: (root.width - 48) * 0.5
                    height: 34

                    Rectangle {
                        visible: !parent.modelData.read
                        y: 14
                        width: 6
                        height: 6
                        color: Tokens.accent
                    }
                    Lbl {
                        x: 16
                        anchors.verticalCenter: parent.verticalCenter
                        text: Config.formatDateTimeShort(new Date(parent.modelData.time))
                    }
                    Lbl {
                        x: 120
                        anchors.verticalCenter: parent.verticalCenter
                        width: 120
                        elide: Text.ElideRight
                        strong: true
                        text: parent.modelData.appName || "—"
                    }
                    Txt {
                        x: 250
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, parent.width - 250)
                        elide: Text.ElideRight
                        text: parent.modelData.summary
                        font.pixelSize: 13
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Tokens.line
                    }
                }
            }
        }
    }
}
