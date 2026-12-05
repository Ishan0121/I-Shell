pragma ComponentBehavior: Bound

import QtQuick
import "../../../config"
import "../../../services"
import "../../../ui"

// Lock screen, auto-lock idle monitor, auto-suspend, and PAM authentication settings.
Item {
    id: root

    Row {
        width: parent.width
        spacing: 48

        // ── Left Column: Auto-Lock & Auto-Suspend ───────────────────────────
        Column {
            width: (parent.width - 48) * 0.5

            Sub {
                width: parent.width
                en: "AUTO-LOCK & IDLE"
                zh: "自動鎖定"
                extra: Idle.inhibited
                    ? "INHIBITED"
                    : (Config.lock.autoLock ? `${Math.round(Config.lock.lockTimeout / 60)} MIN` : "DISABLED")
            }

            Check {
                width: parent.width
                title: "AUTO-LOCK ON IDLE"
                zh: "閒置自動鎖定"
                note: "LOCK SCREEN AUTOMATICALLY AFTER INACTIVITY"
                on: Config.lock.autoLock
                onToggled: Config.setValue("lock", "autoLock", !Config.lock.autoLock)
            }

            Level {
                visible: Config.lock.autoLock
                width: parent.width
                title: "LOCK TIMEOUT"
                zh: "鎖定時間"
                readout: `${Math.round(Config.lock.lockTimeout / 60)} MIN`
                segments: 19
                value: Math.max(0, Math.min(1, (Config.lock.lockTimeout - 60) / 1740))
                defaultValue: (300 - 60) / 1740
                onPicked: v => Config.setValue("lock", "lockTimeout", Math.round((60 + v * 1740) / 60) * 60)
            }

            Level {
                width: parent.width
                title: "SCREEN OFF (DPMS) · 0 = OFF"
                zh: "螢幕關閉"
                readout: Config.lock.dpmsTimeout > 0 ? `${Math.round(Config.lock.dpmsTimeout / 60)} MIN` : "OFF"
                segments: 15
                value: Math.max(0, Math.min(1, Config.lock.dpmsTimeout / 900))
                defaultValue: 180 / 900
                onPicked: v => Config.setValue("lock", "dpmsTimeout", Math.round((v * 900) / 60) * 60)
            }

            Level {
                width: parent.width
                title: "AUTO-SUSPEND · 0 = OFF"
                zh: "自動睡眠"
                readout: Config.lock.suspendTimeout > 0 ? `${Math.round(Config.lock.suspendTimeout / 60)} MIN` : "OFF"
                segments: 12
                value: Math.max(0, Math.min(1, Config.lock.suspendTimeout / 3600))
                defaultValue: 2100 / 3600
                onPicked: v => Config.setValue("lock", "suspendTimeout", Math.round((v * 3600) / 300) * 300)
            }

            Check {
                width: parent.width
                title: "LOCK BEFORE SUSPEND"
                zh: "睡眠前鎖定"
                note: "ENGAGE LOCK SCREEN WHEN AUTO-SUSPENDING"
                on: Config.lock.lockBeforeSuspend
                onToggled: Config.setValue("lock", "lockBeforeSuspend", !Config.lock.lockBeforeSuspend)
            }

            Check {
                width: parent.width
                title: "KEEP AWAKE"
                zh: "保持喚醒"
                note: "TEMPORARILY INHIBIT AUTO-LOCK & AUTO-SUSPEND"
                on: Idle.keepAwake
                onToggled: Idle.toggle()
            }
        }

        // ── Right Column: Lock Screen Appearance & PAM Auth ─────────────────
        Column {
            width: (parent.width - 48) * 0.5

            Sub {
                width: parent.width
                en: "LOCK SCREEN & AUTH"
                zh: "鎖定畫面設定"
                extra: `PAM · ${Config.lock.pam.toUpperCase()}`
            }

            Check {
                width: parent.width
                title: "SHOW SECONDS ON CLOCK"
                zh: "顯示秒數"
                note: "DISPLAY SECONDS BADGE NEXT TO LOCK SCREEN CLOCK"
                on: Config.lock.showSeconds
                onToggled: Config.setValue("lock", "showSeconds", !Config.lock.showSeconds)
            }

            Item {
                width: 1
                height: 14
            }

            Lbl {
                text: Tokens.bi("PAM SERVICE", "PAM 驗證服務")
                color: Tokens.fg
                size: 10
            }
            Lbl {
                topPadding: 2
                bottomPadding: 8
                text: "PAM CONFIGURATION NAME UNDER /ETC/PAM.D (DEFAULT: LOGIN)"
                color: Tokens.mute
                size: 9
            }
            Flow {
                width: parent.width
                spacing: 8

                Rectangle {
                    width: Math.max(160, parent.width - 110)
                    height: 32
                    clip: true
                    color: Tokens.surface2
                    border.width: 1
                    border.color: pamInput.activeFocus ? Tokens.accent : Tokens.line2

                    TextInput {
                        id: pamInput

                        anchors.fill: parent
                        anchors.margins: 8
                        verticalAlignment: TextInput.AlignVCenter
                        color: Tokens.fg
                        font.family: Tokens.mono
                        font.pixelSize: 12
                        text: Config.lock.pam
                        onAccepted: {
                            const v = text.trim() || "login";
                            Config.setValue("lock", "pam", v);
                        }
                    }
                }

                Btn {
                    text: "APPLY"
                    onClicked: {
                        const v = pamInput.text.trim() || "login";
                        Config.setValue("lock", "pam", v);
                    }
                }
            }

            Item {
                width: 1
                height: 16
            }

            Lbl {
                text: Tokens.bi("CUSTOM PAM DIRECTORY", "自訂 PAM 目錄")
                color: Tokens.fg
                size: 10
            }
            Lbl {
                topPadding: 2
                bottomPadding: 8
                text: "OPTIONAL · LEAVE EMPTY FOR SYSTEM /ETC/PAM.D"
                color: Tokens.mute
                size: 9
            }
            Flow {
                width: parent.width
                spacing: 8

                Rectangle {
                    width: Math.max(160, parent.width - 110)
                    height: 32
                    clip: true
                    color: Tokens.surface2
                    border.width: 1
                    border.color: pamDirInput.activeFocus ? Tokens.accent : Tokens.line2

                    TextInput {
                        id: pamDirInput

                        anchors.fill: parent
                        anchors.margins: 8
                        verticalAlignment: TextInput.AlignVCenter
                        color: Tokens.fg
                        font.family: Tokens.mono
                        font.pixelSize: 11
                        text: Config.lock.pamDir
                        onAccepted: Config.setValue("lock", "pamDir", text.trim())

                        Lbl {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: !pamDirInput.text
                            text: "/ETC/PAM.D"
                            color: Tokens.mute
                            size: 9
                        }
                    }
                }

                Btn {
                    text: "APPLY"
                    onClicked: Config.setValue("lock", "pamDir", pamDirInput.text.trim())
                }
            }

            Item {
                width: 1
                height: 22
            }

            Row {
                spacing: 8

                Btn {
                    text: "LOCK NOW"
                    icon: "lock"
                    primary: true
                    onClicked: Session.lock()
                }
            }
        }
    }
}
