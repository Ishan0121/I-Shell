import QtQuick
import Quickshell
import Quickshell.Io
import "../../../config"
import "../../../services"
import "../../../ui"

// The node itself: versions read once when the page opens, and where the
// shell keeps its files.
Item {
    id: root

    property var info: ({})

    function read(key: string, cmd: list<string>): void {
        const p = probe.createObject(root, { key, command: cmd });
        p.running = true;
    }

    Component.onCompleted: {
        read("compositor", Compositor.isHyprland
            ? ["sh", "-c", "hyprctl version 2>/dev/null | head -1"]
            : Compositor.isNiri
            ? ["sh", "-c", "niri --version 2>/dev/null | head -1"]
            : Compositor.isUmbriel
            ? ["sh", "-c", "umbriel --version 2>/dev/null | head -1"]
            : ["sh", "-c", "printf '%s' \"${XDG_CURRENT_DESKTOP:-${XDG_SESSION_DESKTOP:-Wayland}}\""]);
        read("quickshell", ["sh", "-c", "qs --version 2>/dev/null | head -1"]);
        read("qt", ["sh", "-c", "pacman -Q qt6-base 2>/dev/null | cut -d' ' -f2"]);
        read("packages", ["sh", "-c", "command -v pacman >/dev/null 2>&1 && { pacman -Qq 2>/dev/null | wc -l; pacman -Qqe 2>/dev/null | wc -l; pacman -Qqm 2>/dev/null | wc -l; }"]);
        read("cpu", ["sh", "-c", "sed -n 's/^model name\\s*: //p' /proc/cpuinfo | head -1"]);
        read("gpu", ["sh", "-c", "nvidia-smi --query-gpu=name,driver_version --format=csv,noheader 2>/dev/null | head -1 || lspci 2>/dev/null | sed -n 's/.*VGA compatible controller: //p; s/.*3D controller: //p' | head -1"]);
        read("mem", ["sh", "-c", "free -b | awk '/Mem:/{print $2}'"]);
        read("os", ["sh", "-c", ". /etc/os-release; echo \"$PRETTY_NAME\""]);
    }

    Component {
        id: probe

        Process {
            id: proc

            property string key

            stdout: StdioCollector {
                onStreamFinished: {
                    const copy = Object.assign({}, root.info);
                    copy[proc.key] = text.trim();
                    root.info = copy;
                    proc.destroy();
                }
            }
        }
    }

    Row {
        width: parent.width
        spacing: 48

        Column {
            width: (parent.width - 48) * 0.5

            Lbl {
                text: Tokens.bi("NODE", "節點")
            }
            Txt {
                width: parent.width
                topPadding: 4
                text: Sys.host.toUpperCase()
                font.family: Tokens.display
                font.weight: Tokens.heavy
                font.pixelSize: 120
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 36
                elide: Text.ElideRight
                font.letterSpacing: -2
            }
            Lbl {
                bottomPadding: 24
                strong: true
                text: `${Sys.user} · ${root.info.os ?? "…"} · UP ${Sys.uptime}`
            }
            Sub {
                width: parent.width
                en: "HARDWARE"
                zh: "硬體"
            }
            Repeater {
                model: [["CPU", root.info.cpu ?? "…"], ["GPU", root.info.gpu ? root.info.gpu.replace(",", " · DRIVER") : "—"], ["MEMORY", root.info.mem ? `${(parseFloat(root.info.mem) / 1073741824).toFixed(1)} GIB` : "…"], ["DISPLAYS", Array.from(Quickshell.screens).map(s => `${s.name} ${s.width}×${s.height}`).join(" · ")]]

                KV {
                    required property var modelData

                    width: (root.width - 48) * 0.5
                    k: modelData[0]
                    v: modelData[1]
                }
            }
        }

        Column {
            width: (parent.width - 48) * 0.5

            Sub {
                width: parent.width
                en: "SOFTWARE"
                zh: "軟體"
            }
            Repeater {
                model: {
                    const p = (root.info.packages ?? "").split("\n");
                    const compLabel = Compositor.compositor.toUpperCase();
                    return [["KERNEL", Sys.kernel], [compLabel, root.info.compositor || "—"], ["QUICKSHELL", (root.info.quickshell ?? "…").replace(/^quickshell\s*/i, "")], ["QT", root.info.qt === undefined ? "…" : (root.info.qt || "—")], ["PACKAGES", root.info.packages === undefined ? "…" : (p.length === 3 && +p[0] > 0 ? `${p[0]} · ${p[1]} EXPLICIT · ${p[2]} FOREIGN` : "—")]];
                }

                KV {
                    required property var modelData

                    width: (root.width - 48) * 0.5
                    k: modelData[0]
                    v: modelData[1]
                }
            }
            Item {
                width: 1
                height: 30
            }
            Sub {
                width: parent.width
                en: "SHELL"
                zh: "桌面殼層"
                extra: "QS -C I-SHELL"
            }
            KV {
                width: parent.width
                k: "CONFIG DIR"
                v: Quickshell.shellDir
            }
            KV {
                width: parent.width
                k: "SETTINGS"
                v: Quickshell.shellDir + "/config.json"
            }
            KV {
                width: parent.width
                k: "STATE"
                v: ShellState.dir
            }
            KV {
                width: parent.width
                k: "STYLE"
                v: `${Config.appearance.style.toUpperCase()} · ${Config.appearance.mode.toUpperCase()} · ${Config.appearance.accent.toUpperCase()} · ${Config.appearance.type.toUpperCase()}`
            }
            KV {
                width: parent.width
                k: "SCREENSHOTS"
                v: Config.screenshot.directory
            }
            Row {
                topPadding: 18
                spacing: 8

                Btn {
                    text: "OPEN CONFIG DIR"
                    icon: "folder_open"
                    onClicked: Launcher.run(["xdg-open", Quickshell.shellDir])
                }
                Btn {
                    text: "RELOAD SHELL"
                    icon: "refresh"
                    onClicked: Quickshell.reload(false)
                }
            }

            Item {
                width: 1
                height: 24
            }
            Sub {
                width: parent.width
                en: "SERVICES & PREFERENCES"
                zh: "服務設定"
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
                onPicked: v => Config.setValue("resources", "interval", Math.round((500 + v * 4500) / 250) * 250)
            }
            Level {
                width: parent.width
                title: "CALENDAR UPCOMING DAYS"
                zh: "行事曆天數"
                readout: `${Config.calendar.upcomingDays} D`
                segments: 14
                value: Math.max(0, Math.min(1, (Config.calendar.upcomingDays - 1) / 29))
                onPicked: v => Config.setValue("calendar", "upcomingDays", Math.round(1 + v * 29))
            }
            Level {
                width: parent.width
                title: "CALENDAR REFRESH"
                zh: "行事曆更新"
                readout: `${Config.calendar.refreshMinutes} M`
                segments: 11
                value: Math.max(0, Math.min(1, (Config.calendar.refreshMinutes - 5) / 55))
                onPicked: v => Config.setValue("calendar", "refreshMinutes", Math.round((5 + v * 55) / 5) * 5)
            }
        }
    }
}
