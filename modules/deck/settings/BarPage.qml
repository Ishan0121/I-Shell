import QtQuick
import Quickshell
import "../../../config"
import "../../../services"
import "../../../ui"

// Bar, rail, overlays, and shell behaviour settings.
Item {
    id: root

    Row {
        width: parent.width
        spacing: 48

        // ── Left Column: Rail, Rail Content & OSD ──
        Column {
            width: (parent.width - 48) * 0.5

            Sub {
                width: parent.width
                en: "RAIL"
                zh: "側欄"
                extra: Config.bar.autoHide ? (ShellState.barPinned ? "PINNED" : "AUTO-HIDE") : "ALWAYS VISIBLE"
            }

            Check {
                width: parent.width
                title: "PIN RAIL"
                zh: "固定側欄"
                note: "KEEP THE RAIL VISIBLE AND RESERVE ITS WIDTH"
                on: ShellState.barPinned
                onToggled: ShellState.toggle("barPinned")
            }

            Check {
                width: parent.width
                title: "AUTO-HIDE RAIL"
                zh: "自動隱藏"
                note: "REVEAL ON SCREEN EDGE HOVER WHEN UNPINNED"
                on: Config.bar.autoHide
                onToggled: Config.setValue("bar", "autoHide", !Config.bar.autoHide)
            }

            Check {
                width: parent.width
                title: "POPOUTS ON HOVER"
                zh: "懸停展開"
                note: "SHOW ROW POPOUT WHEN MOVING ACROSS THE RAIL"
                on: Config.popouts.showOnHover
                onToggled: Config.setValue("popouts", "showOnHover", !Config.popouts.showOnHover)
            }

            Check {
                width: parent.width
                title: "RESOURCE METERS"
                zh: "系統資源"
                note: "SHOW CPU · GPU · MEM SEGMENTED BARS IN RAIL"
                on: Config.bar.showResources
                onToggled: Config.setValue("bar", "showResources", !Config.bar.showResources)
            }
        }

        // ── Right Column: Rail Content, Clock & Launcher ──
        Column {
            width: (parent.width - 48) * 0.5

            Sub {
                width: parent.width
                en: "RAIL CONTENT"
                zh: "側欄內容"
                extra: `${Config.bar.railStatus.length} ROWS · ${Config.bar.railButtons.length} BUTTONS`
            }

            Check {
                width: parent.width
                title: "CLOCK & PIN HEADER"
                zh: "時鐘與固定"
                note: "SHOW LARGE CLOCK AND PIN BUTTON AT TOP"
                on: Config.bar.showClock
                onToggled: Config.setValue("bar", "showClock", !Config.bar.showClock)
            }

            Check {
                width: parent.width
                title: "WORKSPACES & KEYBOARD"
                zh: "工作區與鍵盤"
                note: "SHOW WORKSPACE SWITCHER AND LAYOUT BADGE"
                on: Config.bar.showWorkspaces
                onToggled: Config.setValue("bar", "showWorkspaces", !Config.bar.showWorkspaces)
            }

            Check {
                width: parent.width
                title: "SYSTEM TRAY ITEMS"
                zh: "系統列圖示"
                note: "SHOW RUNNING TRAY APPLETS IN SYSTEM SECTION"
                on: Config.bar.showTray
                onToggled: Config.setValue("bar", "showTray", !Config.bar.showTray)
            }

            Lbl {
                topPadding: 14
                bottomPadding: 8
                text: Tokens.bi("STATUS ROWS", "狀態列")
            }

            Flow {
                width: parent.width
                spacing: 6

                Repeater {
                    model: [
                        ["network", "NETWORK"],
                        ["bluetooth", "BLUETOOTH"],
                        ["audio", "AUDIO"],
                        ["display", "DISPLAY"],
                        ["notify", "NOTIFY"],
                        ["agenda", "AGENDA"],
                        ["player", "PLAYER"],
                        ["battery", "BATTERY"]
                    ]

                    Btn {
                        required property var modelData

                        text: modelData[1]
                        picked: Config.bar.railStatus.includes(modelData[0])
                        onClicked: Config.toggleBarItem("railStatus", modelData[0])
                    }
                }
            }

            Lbl {
                topPadding: 16
                bottomPadding: 8
                text: Tokens.bi("BOTTOM BUTTONS", "底部按鈕")
            }

            Flow {
                width: parent.width
                spacing: 6

                Repeater {
                    model: [
                        ["launch", "LAUNCH"],
                        ["deck", "DECK"],
                        ["dash", "DASH"],
                        ["clip", "CLIP"],
                        ["shot", "SHOT"],
                        ["send", Config.transfer.provider === "localsend" ? "SEND" : "SHARE"],
                        ["summon", "SUMMON"],
                        ["rec", "REC"],
                        ["keys", "KEYS"]
                    ]

                    Btn {
                        required property var modelData

                        text: modelData[1]
                        picked: Config.bar.railButtons.includes(modelData[0])
                        onClicked: Config.toggleBarItem("railButtons", modelData[0])
                    }
                }
            }

            Item { width: 1; height: 22 }

            Sub {
                width: parent.width
                en: "CLOCK & LAUNCHER"
                zh: "時鐘與啟動"
                extra: Config.appearance.use12Hour ? "12-HOUR" : "24-HOUR"
            }

            Check {
                width: parent.width
                title: "12-HOUR CLOCK"
                zh: "12小時制"
                note: "DISPLAY AM/PM 12-HOUR FORMAT INSTEAD OF 24-HOUR"
                on: Config.appearance.use12Hour
                onToggled: Config.setValue("appearance", "use12Hour", !Config.appearance.use12Hour)
            }

            Level {
                width: parent.width
                title: "EDGE HOVER ZONE"
                zh: "觸發寬度"
                readout: `${Config.borderThickness} PX`
                segments: 20
                value: Config.borderThickness / 20
                defaultValue: 12 / 20
                onPicked: v => Config.setValue("border", "thickness", Math.max(2, Math.round(v * 20)))
            }

            Check {
                width: parent.width
                title: "FUZZY SEARCH"
                zh: "模糊搜尋"
                note: "SUBSEQUENCE MATCHING IN APP LAUNCHER"
                on: Config.launcher.fuzzy
                onToggled: Config.setValue("launcher", "fuzzy", !Config.launcher.fuzzy)
            }

            Check {
                width: parent.width
                title: "DANGEROUS ACTIONS"
                zh: "危險操作"
                note: "INCLUDE LOGOUT · REBOOT · SHUTDOWN IN > ACTIONS"
                on: Config.launcher.showDangerous
                onToggled: Config.setValue("launcher", "showDangerous", !Config.launcher.showDangerous)
            }
        }
    }
}
