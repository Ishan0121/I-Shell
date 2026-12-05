import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "../../../config"
import "../../../services"
import "../../../ui"

// What keeps the machine awake, the power profile, and the session itself.
// Reboot, shut down and log out arm on the first press and act on the second.
Item {
    id: root

    property string armed: ""

    Timer {
        id: disarm

        interval: 3000
        onTriggered: root.armed = ""
    }

    Row {
        width: parent.width
        spacing: 48

        Column {
            width: (parent.width - 48) / 2

            Sub {
                width: parent.width
                en: "IDLE"
                zh: "閒置"
                extra: Idle.inhibited ? `INHIBITED · ${[Idle.keepAwake ? "KEEP AWAKE" : "", Idle.audioActive ? "AUDIO" : "", Idle.joystickActive ? "PAD" : ""].filter(s => s).join(" · ")}` : "IDLE WATCHER ARMED"
            }
            Check {
                width: parent.width
                title: "KEEP AWAKE"
                zh: "保持喚醒"
                note: "NO DIM, LOCK OR SUSPEND UNTIL TURNED OFF"
                on: Idle.keepAwake
                onToggled: Idle.toggle()
            }
            Check {
                width: parent.width
                title: "AWAKE WHILE AUDIO PLAYS"
                zh: "播放時不閒置"
                note: "A STREAM LINKED TO A SINK HOLDS IDLE OFF"
                on: Config.idle.inhibitWhenAudio
                onToggled: Config.setValue("idle", "inhibitWhenAudio", !Config.idle.inhibitWhenAudio)
            }
            Check {
                width: parent.width
                title: "GAME MODE"
                zh: "遊戲模式"
                note: "ANIMATIONS, BLUR AND CARDS OFF"
                on: GameMode.enabled
                onToggled: GameMode.toggle()
            }
            Level {
                width: parent.width
                title: "GAMEPAD HOLD"
                zh: "手把防休眠"
                readout: `${Config.idle.joystickHold} S`
                segments: 15
                value: Math.max(0, Math.min(1, (Config.idle.joystickHold - 10) / 290))
                defaultValue: (60 - 10) / 290
                onPicked: v => Config.setValue("idle", "joystickHold", Math.round((10 + v * 290) / 10) * 10)
            }

            Item {
                width: 1
                height: 24
            }
            Sub {
                width: parent.width
                en: "PROFILE"
                zh: "電源設定檔"
                extra: "POWER-PROFILES-DAEMON"
            }
            Row {
                topPadding: 18
                spacing: 12

                Repeater {
                    model: [[PowerProfile.PowerSaver, "eco", "SAVER", "省電"], [PowerProfile.Balanced, "balance", "BALANCED", "平衡"], [PowerProfile.Performance, "speed", "PERFORMANCE", "效能"]]

                    Rectangle {
                        id: prof

                        required property var modelData
                        readonly property bool cur: PowerProfiles.profile === modelData[0]
                        readonly property bool can: modelData[0] !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile

                        width: ((root.width - 48) / 2 - 24) / 3
                        height: 150
                        opacity: can ? 1 : 0.35
                        color: cur ? Tokens.inv : pHov.hovered ? Tokens.surface2 : "transparent"
                        border.width: cur ? 0 : 1
                        border.color: Tokens.line2

                        Icon {
                            x: 16
                            y: 16
                            text: prof.modelData[1]
                            color: prof.cur ? Tokens.accent : Tokens.fg
                            font.pixelSize: 34
                        }
                        Column {
                            x: 16
                            width: parent.width - 32
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 16
                            spacing: 4

                            Txt {
                                width: parent.width
                                elide: Text.ElideRight
                                text: prof.modelData[2]
                                color: prof.cur ? Tokens.invFg : Tokens.fg
                                font.family: Tokens.display
                                font.weight: Tokens.bold
                                font.pixelSize: 17
                                font.letterSpacing: 1.5
                            }
                            Txt {
                                visible: Tokens.zh
                                text: prof.modelData[3]
                                color: prof.cur ? Tokens.invMute : Tokens.mute
                                font.family: Tokens.cjk
                                font.pixelSize: 11
                            }
                        }
                        HoverHandler {
                            id: pHov
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: prof.can
                            onClicked: PowerProfiles.profile = prof.modelData[0]
                        }
                    }
                }
            }
            Item {
                width: 1
                height: 24
                visible: Battery.laptop
            }
            Sub {
                visible: Battery.laptop
                width: parent.width
                en: "BATTERY ANALYTICS"
                zh: "電池資訊"
                extra: `${Battery.percent}% · ${UPower.onBattery ? "ON BATTERY" : "AC POWER"}`
            }
            Repeater {
                model: Battery.laptop ? [
                    ["POWER DRAW", `${Battery.watts > 0.05 ? Battery.watts.toFixed(1) + " W" : (Battery.voltageV > 0 ? Battery.voltageV.toFixed(2) + " V" : "—")} · ${UPower.onBattery ? "DISCHARGING" : (Battery.watts > 0.1 ? "CHARGING" : "AC / IDLE")}`],
                    ["ESTIMATE", UPower.onBattery ? (Battery.effectiveTimeToEmpty > 0 ? `${Battery.formatDuration(Battery.effectiveTimeToEmpty)} LEFT` : "AWAITING DRAIN SAMPLE") : (Battery.effectiveTimeToFull > 0 ? `${Battery.formatDuration(Battery.effectiveTimeToFull)} TO FULL` : "CHARGED / AC")],
                    ["CAPACITY", `${Battery.energyWh.toFixed(1)} / ${Battery.capacityWh.toFixed(1)} WH`],
                    ["HEALTH", `${Battery.healthPercent >= 0 ? Battery.healthPercent + "%" : "—"}${Battery.cycleCount > 0 ? " · " + Battery.cycleCount + " CYCLES" : " · CYCLES N/A"}`]
                ] : []

                KV {
                    required property var modelData
                    width: (root.width - 48) / 2
                    k: modelData[0]
                    v: modelData[1]
                }
            }
            Flow {
                visible: Battery.laptop && Battery.thresholdSupported
                width: parent.width
                topPadding: 12
                spacing: 8

                Lbl {
                    height: 32
                    verticalAlignment: Text.AlignVCenter
                    text: "CHARGE LIMIT:"
                    color: Tokens.mute
                    size: 9
                }
                Repeater {
                    model: [60, 80, 90, 100]

                    Btn {
                        required property int modelData
                        text: `${modelData}%`
                        picked: Battery.chargeThreshold === modelData
                        onClicked: Battery.setChargeThreshold(modelData)
                    }
                }
            }
            Lbl {
                visible: Battery.laptop && !Battery.thresholdSupported
                topPadding: 10
                text: "CHARGE THRESHOLD NOT EXPOSED BY KERNEL / BIOS"
                color: Tokens.mute
                size: 9
            }
        }

        Column {
            width: (parent.width - 48) / 2

            Sub {
                width: parent.width
                en: "SESSION"
                zh: "工作階段"
                extra: `${Sys.user.toUpperCase()}@${Sys.host.toUpperCase()} · UP ${Sys.uptime}`
            }
            Repeater {
                model: [["lock", "LOCK", "鎖定", false, () => Session.lock()], ["bedtime", "SUSPEND", "睡眠", false, () => Session.suspend()], ["logout", "LOG OUT", "登出", true, () => Session.logout()], ["restart_alt", "REBOOT", "重新開機", true, () => Session.reboot()], ["power_settings_new", "SHUT DOWN", "關機", true, () => Session.shutdown()]]

                Rectangle {
                    id: act

                    required property var modelData
                    readonly property bool isArmed: root.armed === modelData[1]

                    width: (root.width - 48) / 2
                    height: 92
                    color: isArmed ? Tokens.warn : aHov.hovered ? Tokens.inv : "transparent"

                    Icon {
                        x: 22
                        anchors.verticalCenter: parent.verticalCenter
                        text: act.modelData[0]
                        color: act.isArmed ? Tokens.accentFg : aHov.hovered ? Tokens.invFg : Tokens.fg
                        font.pixelSize: 32
                    }
                    Txt {
                        x: 76
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, parent.width - 76 - (Tokens.zh ? 96 : 22))
                        elide: Text.ElideRight
                        text: act.isArmed ? `${act.modelData[1]} — PRESS AGAIN` : act.modelData[1]
                        color: act.isArmed ? Tokens.accentFg : aHov.hovered ? Tokens.invFg : Tokens.fg
                        font.family: Tokens.display
                        font.weight: Tokens.heavy
                        font.pixelSize: 26
                        font.letterSpacing: 2
                    }
                    Txt {
                        visible: Tokens.zh
                        anchors.right: parent.right
                        anchors.rightMargin: 22
                        anchors.verticalCenter: parent.verticalCenter
                        text: act.modelData[2]
                        color: act.isArmed ? Tokens.accentFg : aHov.hovered ? Tokens.invMute : Tokens.mute
                        font.family: Tokens.cjk
                        font.pixelSize: 13
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Tokens.line2
                    }
                    HoverHandler {
                        id: aHov
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (act.modelData[3] && !act.isArmed) {
                                root.armed = act.modelData[1];
                                disarm.restart();
                                return;
                            }
                            root.armed = "";
                            act.modelData[4]();
                        }
                    }
                }
            }
        }
    }
}
