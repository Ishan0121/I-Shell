pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../../../config"
import "../../../services"
import "../../../ui"

// On-screen displays, corner telemetry HUD, and screen-edge overlays.
Item {
    id: root

    Row {
        width: parent.width
        spacing: 48

        // ── Left Column: OSD + 2px Hairline Meter ───────────────────────────
        Column {
            width: (parent.width - 48) * 0.5

            Sub {
                width: parent.width
                en: "OSD"
                zh: "螢幕顯示"
                extra: Config.osd.enabled ? `${(Config.osd.size || "normal").toUpperCase()} · ${Config.osd.position.toUpperCase()}` : "DISABLED"
            }

            Check {
                width: parent.width
                title: "ON-SCREEN DISPLAY"
                zh: "螢幕提示"
                note: "SHOW VOLUME · MIC · BRIGHTNESS OVERLAY"
                on: Config.osd.enabled
                onToggled: Config.setValue("osd", "enabled", !Config.osd.enabled)
            }

            Check {
                width: parent.width
                title: "LOCK KEYS OSD"
                zh: "鎖定鍵提示"
                note: "SHOW CAPS LOCK · NUM LOCK · SCROLL LOCK CHANGES"
                on: Config.osd.lockKeys
                onToggled: Config.setValue("osd", "lockKeys", !Config.osd.lockKeys)
            }

            Check {
                width: parent.width
                title: "VOLUME OSD"
                zh: "音量提示"
                note: "SHOW OSD WHEN OUTPUT VOLUME CHANGES"
                on: Config.osd.volume
                onToggled: Config.setValue("osd", "volume", !Config.osd.volume)
            }

            Check {
                width: parent.width
                title: "BRIGHTNESS OSD"
                zh: "亮度提示"
                note: "SHOW OSD WHEN DISPLAY BRIGHTNESS CHANGES"
                on: Config.osd.brightness
                onToggled: Config.setValue("osd", "brightness", !Config.osd.brightness)
            }

            Check {
                width: parent.width
                title: "MIC OSD"
                zh: "麥克風提示"
                note: "SHOW OSD WHEN INPUT VOLUME OR MUTE CHANGES"
                on: Config.osd.mic
                onToggled: Config.setValue("osd", "mic", !Config.osd.mic)
            }

            Level {
                width: parent.width
                title: "OSD HIDE DELAY"
                zh: "顯示時間"
                readout: `${(Config.osd.hideDelay / 1000).toFixed(1)} S`
                segments: 16
                value: Math.max(0, Math.min(1, (Config.osd.hideDelay - 800) / 4200))
                defaultValue: (2020 - 800) / 4200
                onPicked: v => Config.setValue("osd", "hideDelay", Math.round(800 + v * 4200))
            }

            Row {
                topPadding: 10
                spacing: 6

                Repeater {
                    model: [["minimal", "MINIMAL"], ["normal", "NORMAL"], ["large", "LARGE"]]

                    Btn {
                        required property var modelData

                        text: modelData[1]
                        picked: (Config.osd.size || "normal") === modelData[0]
                        onClicked: Config.setValue("osd", "size", modelData[0])
                    }
                }
            }

            Flow {
                width: parent.width
                topPadding: 8
                spacing: 6

                Repeater {
                    model: [["bottom-center", "BOTTOM"], ["top-center", "TOP"], ["top-right", "TOP-R"], ["bottom-right", "BOT-R"]]

                    Btn {
                        required property var modelData

                        text: modelData[1]
                        picked: Config.osd.position === modelData[0]
                        onClicked: Config.setValue("osd", "position", modelData[0])
                    }
                }
                Btn {
                    text: "TEST OSD"
                    icon: "tune"
                    onClicked: Requests.osd("OSD TEST", "volume_up", Audio.volume || 0.65)
                }
            }

            Flow {
                width: parent.width
                topPadding: 8
                spacing: 6

                Btn {
                    text: "ACTIVE DISPLAY"
                    picked: (Config.osd.displayTarget || "active") === "active"
                    onClicked: Config.setValue("osd", "displayTarget", "active")
                }
                Btn {
                    text: "ALL DISPLAYS"
                    picked: (Config.osd.displayTarget || "active") === "all"
                    onClicked: Config.setValue("osd", "displayTarget", "all")
                }
                Repeater {
                    model: Quickshell.screens

                    Btn {
                        required property ShellScreen modelData
                        required property int index

                        text: `DISPLAY ${index + 1} · ${modelData.name}`
                        picked: (Config.osd.displayTarget || "active") === modelData.name
                        onClicked: Config.setValue("osd", "displayTarget", modelData.name)
                    }
                }
            }

            Item { width: 1; height: 22 }

            Sub {
                width: parent.width
                en: "2PX HAIRLINE METER"
                zh: "極細進度線"
                extra: Config.hairline.enabled ? `${(Config.hairline.edge || "top").toUpperCase()} · ${(Config.hairline.source || "battery").toUpperCase()}` : "OFF"
            }

            Check {
                width: parent.width
                title: "HAIRLINE EDGE METER"
                zh: "顯示極細進度線"
                note: "2 PX RAZOR LINE ALONG TOP OR BOTTOM EDGE"
                on: Config.hairline.enabled
                onToggled: Config.setValue("hairline", "enabled", !Config.hairline.enabled)
            }

            Flow {
                width: parent.width
                topPadding: 8
                spacing: 6

                Repeater {
                    model: [["top", "TOP EDGE"], ["bottom", "BOTTOM EDGE"]]

                    Btn {
                        required property var modelData

                        text: modelData[1]
                        picked: (Config.hairline.edge || "top") === modelData[0]
                        onClicked: Config.setValue("hairline", "edge", modelData[0])
                    }
                }
            }

            Flow {
                width: parent.width
                topPadding: 8
                spacing: 6

                Repeater {
                    model: [["battery", "BATTERY"], ["time", "DAY TIME"], ["media", "MEDIA"], ["cpu", "CPU"]]

                    Btn {
                        required property var modelData

                        text: modelData[1]
                        picked: (Config.hairline.source || "battery") === modelData[0]
                        onClicked: Config.setValue("hairline", "source", modelData[0])
                    }
                }
            }
        }

        // ── Right Column: Corner HUD, Edge Ruler & Micro Notch ──────────────
        Column {
            width: (parent.width - 48) * 0.5

            Sub {
                width: parent.width
                en: "CORNER HUD"
                zh: "角落資訊列"
                extra: Config.hud.enabled ? `${(Config.hud.style || "minimal").toUpperCase()} · ${(Config.hud.position || "top-right").toUpperCase()}` : "OFF"
            }

            Check {
                width: parent.width
                title: "CORNER TELEMETRY HUD"
                zh: "顯示角落資訊"
                note: "CLICK-THROUGH OVERLAY · DOES NOT RESERVE SPACE"
                on: Config.hud.enabled
                onToggled: Config.setValue("hud", "enabled", !Config.hud.enabled)
            }

            Check {
                width: parent.width
                title: "HIDE ON EMPTY DESKTOP"
                zh: "空桌面隱藏"
                note: "HIDE HUD WHEN NO WINDOWS ARE OPEN ON WORKSPACE"
                on: Config.hud.hideOnEmptyDesktop
                onToggled: Config.setValue("hud", "hideOnEmptyDesktop", !Config.hud.hideOnEmptyDesktop)
            }

            Check {
                width: parent.width
                title: "FADE ON APPROACH"
                zh: "接近淡出"
                note: "FADE & PASS CLICKS THROUGH WHEN POINTER HOVERS HUD"
                on: Config.hud.fadeOnHover
                onToggled: Config.setValue("hud", "fadeOnHover", !Config.hud.fadeOnHover)
            }

            Level {
                width: parent.width
                title: "AUTO-HIDE PEEK · 0 = STAY"
                zh: "切換後自動隱藏"
                readout: Config.hud.autoHideSeconds > 0 ? `${Config.hud.autoHideSeconds} S` : "STAY"
                segments: 10
                value: Math.max(0, Math.min(1, Config.hud.autoHideSeconds / 10))
                defaultValue: 0
                onPicked: v => Config.setValue("hud", "autoHideSeconds", Math.round(v * 10))
            }

            Level {
                width: parent.width
                title: "HUD BACKGROUND OPACITY"
                zh: "背景透明度"
                readout: `${Math.round(Config.hud.opacity * 100)}%`
                segments: 20
                value: Math.max(0, Math.min(1, Config.hud.opacity))
                defaultValue: 0.65
                onPicked: v => Config.setValue("hud", "opacity", Math.round(v * 20) / 20)
            }

            Flow {
                width: parent.width
                topPadding: 8
                spacing: 6

                Repeater {
                    model: [["minimal", "MINIMAL"], ["gauge", "GAUGE"]]

                    Btn {
                        required property var modelData

                        text: modelData[1]
                        picked: (Config.hud.style || "minimal") === modelData[0]
                        onClicked: Config.setValue("hud", "style", modelData[0])
                    }
                }
            }

            Flow {
                width: parent.width
                topPadding: 8
                spacing: 6

                Repeater {
                    model: [["top-right", "TOP-R"], ["top-center", "TOP-C"], ["top-left", "TOP-L"], ["bottom-right", "BOT-R"], ["bottom-center", "BOT-C"], ["bottom-left", "BOT-L"]]

                    Btn {
                        required property var modelData

                        text: modelData[1]
                        picked: (Config.hud.position || "top-right") === modelData[0]
                        onClicked: Config.setValue("hud", "position", modelData[0])
                    }
                }
            }

            Lbl {
                topPadding: 14
                bottomPadding: 8
                text: Tokens.bi("HUD ITEMS", "顯示項目")
            }

            Flow {
                width: parent.width
                spacing: 6

                Repeater {
                    model: [
                        ["time", "TIME"],
                        ["battery", "BATTERY"],
                        ["cpu", "CPU"],
                        ["temp", "TEMP"],
                        ["mem", "MEM"],
                        ["net", "NET"],
                        ["netspeed", "NET SPEED"],
                        ["vol", "VOL"],
                        ["ws", "WS"]
                    ]

                    Btn {
                        required property var modelData

                        text: modelData[1]
                        picked: Config.hud.items.includes(modelData[0])
                        onClicked: Config.toggleHudItem(modelData[0])
                    }
                }
            }

            Item { width: 1; height: 22 }

            Sub {
                width: parent.width
                en: "EDGE RULER"
                zh: "邊緣刻度尺"
                extra: Config.edgeRuler.enabled ? (Config.edgeRuler.side || "right").toUpperCase() : "OFF"
            }

            Check {
                width: parent.width
                title: "EDGE RULER OVERLAY"
                zh: "顯示刻度尺"
                note: "100-TICK RULER FOR BATTERY · TIME · BCD DOTS"
                on: Config.edgeRuler.enabled
                onToggled: Config.setValue("edgeRuler", "enabled", !Config.edgeRuler.enabled)
            }

            Check {
                width: parent.width
                title: "RULER BATTERY TICKS"
                zh: "電量刻度"
                note: "SHOW 0–100 LABELED BATTERY LEVEL TICKS"
                on: Config.edgeRuler.showBattery
                onToggled: Config.setValue("edgeRuler", "showBattery", !Config.edgeRuler.showBattery)
            }

            Check {
                width: parent.width
                title: "RULER DIGITAL TIME"
                zh: "數位時間"
                note: "SHOW HH:MM BADGE AT TOP OF RULER"
                on: Config.edgeRuler.showTime
                onToggled: Config.setValue("edgeRuler", "showTime", !Config.edgeRuler.showTime)
            }

            Check {
                width: parent.width
                title: "RULER BCD BINARY CLOCK"
                zh: "二進位點陣時鐘"
                note: "4×4 BINARY-CODED DECIMAL TIME MATRIX"
                on: Config.edgeRuler.binaryClock
                onToggled: Config.setValue("edgeRuler", "binaryClock", !Config.edgeRuler.binaryClock)
            }

            Flow {
                width: parent.width
                topPadding: 8
                spacing: 6

                Repeater {
                    model: [["left", "LEFT EDGE"], ["right", "RIGHT EDGE"]]

                    Btn {
                        required property var modelData

                        text: modelData[1]
                        picked: (Config.edgeRuler.side || "right") === modelData[0]
                        onClicked: Config.setValue("edgeRuler", "side", modelData[0])
                    }
                }
            }

            Item { width: 1; height: 22 }

            Sub {
                width: parent.width
                en: "MICRO NOTCH"
                zh: "側邊微凹口"
                extra: Config.notch.enabled ? "ACTIVE" : "OFF"
            }

            Check {
                width: parent.width
                title: "EDGE MICRO-NOTCH"
                zh: "顯示側邊微凹口"
                note: "COMPACT EDGE TAB · HIDES WHEN RAIL OPENS"
                on: Config.notch.enabled
                onToggled: Config.setValue("notch", "enabled", !Config.notch.enabled)
            }

            Check {
                width: parent.width
                title: "NOTCH TIME"
                zh: "凹口時間"
                on: Config.notch.showTime
                onToggled: Config.setValue("notch", "showTime", !Config.notch.showTime)
            }

            Check {
                width: parent.width
                title: "NOTCH BCD BINARY DOTS"
                zh: "凹口二進位時鐘"
                on: Config.notch.binaryClock
                onToggled: Config.setValue("notch", "binaryClock", !Config.notch.binaryClock)
            }

            Check {
                width: parent.width
                title: "NOTCH BATTERY"
                zh: "凹口電量"
                on: Config.notch.showBattery
                onToggled: Config.setValue("notch", "showBattery", !Config.notch.showBattery)
            }
        }
    }
}
