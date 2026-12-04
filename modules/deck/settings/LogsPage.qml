pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../../config"
import "../../../services"
import "../../../ui"

// Live Quickshell log viewer: reads warnings, info, errors, and debug output
// from the running Quickshell instance (`qs log --pid ...`).
Item {
    id: root

    property var entries: []
    property string levelFilter: "ALL"    // ALL | WARN | INFO | DEBUG
    property string searchQuery: ""
    property int verbosity: 1             // 0 = normal, 1 = -v (INFO+), 2 = -vv (DEBUG+)
    property int tailLines: 400
    property bool live: true
    property bool newestFirst: true
    property bool loading: false
    property string errorMsg: ""

    property int warnCount: 0
    property int errCount: 0
    property int infoCount: 0

    readonly property var filteredEntries: {
        const q = searchQuery.trim().toLowerCase();
        const lv = levelFilter;
        const list = entries.filter(e => {
            if (lv === "WARN" && e.level !== "WARN" && e.level !== "ERR")
                return false;
            if (lv === "INFO" && e.level !== "INFO")
                return false;
            if (lv === "DEBUG" && e.level !== "DEBUG")
                return false;
            if (q !== "" && !e.raw.toLowerCase().includes(q))
                return false;
            return true;
        });
        return newestFirst ? list.slice().reverse() : list;
    }

    function parseLine(line: string): var {
        const m = line.match(/^(\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}:\d{2}(?:\.\d+)?)\s+(.*)$/);
        const time = m ? m[1].split(/\s+/)[1].slice(0, 8) : "";
        const rest = m ? m[2] : line;

        let level = "OTHER";
        if (/^(CRIT|CRITICAL|FATAL|ERR|ERROR)\b/i.test(rest))
            level = "ERR";
        else if (/^WARN\b/i.test(rest))
            level = "WARN";
        else if (/^INFO\b/i.test(rest))
            level = "INFO";
        else if (/^DEBUG\b/i.test(rest))
            level = "DEBUG";

        const msg = rest.replace(/^(CRIT|CRITICAL|FATAL|ERR|ERROR|WARN|INFO|DEBUG)\s*:?\s*/i, "");
        return { time, level, msg: msg || rest, raw: line };
    }

    function refresh(): void {
        if (logProc.running)
            return;
        loading = true;
        errorMsg = "";
        const args = ["log", "--pid", String(Quickshell.processId), "--no-color", "--log-times", "-t", String(tailLines)];
        if (verbosity === 1)
            args.push("-v");
        else if (verbosity >= 2)
            args.push("-vv");
        logProc.command = ["qs", ...args];
        logProc.running = true;
    }

    function copyFiltered(): void {
        const text = filteredEntries.map(e => e.raw).join("\n");
        if (!text)
            return;
        Quickshell.execDetached(["wl-copy", "--", text]);
        Toast.showNotice("Logs Copied", `${filteredEntries.length} lines copied to clipboard`, "content_copy");
    }

    Component.onCompleted: refresh()

    Timer {
        interval: 2000
        running: root.live && root.visible
        repeat: true
        onTriggered: root.refresh()
    }

    Process {
        id: logProc

        property string errOut: ""

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split(/\r?\n/).filter(l => l.trim() !== "");
                let w = 0, er = 0, inf = 0;
                const parsed = lines.map(l => {
                    const item = root.parseLine(l);
                    if (item.level === "WARN")
                        w++;
                    else if (item.level === "ERR")
                        er++;
                    else if (item.level === "INFO")
                        inf++;
                    return item;
                });
                root.warnCount = w;
                root.errCount = er;
                root.infoCount = inf;
                root.entries = parsed;
            }
        }
        stderr: StdioCollector {
            onStreamFinished: logProc.errOut = text.trim()
        }
        onExited: code => {
            root.loading = false;
            if (code !== 0 && logProc.errOut !== "")
                root.errorMsg = logProc.errOut;
            logProc.errOut = "";
        }
    }

    Column {
        anchors.fill: parent
        anchors.bottomMargin: 16
        spacing: 10

        Sub {
            width: parent.width
            en: "QUICKSHELL LOGS"
            zh: "執行日誌"
            extra: `PID ${Quickshell.processId} · ${root.errCount} ERR · ${root.warnCount} WARN · ${root.infoCount} INFO`
        }

        // Controls row: level filters, search, verbosity, live toggle, actions
        Flow {
            width: parent.width
            spacing: 8

            Repeater {
                model: [
                    ["ALL", "ALL"],
                    ["WARN", `WARN + ERR (${root.warnCount + root.errCount})`],
                    ["INFO", `INFO (${root.infoCount})`],
                    ["DEBUG", "DEBUG"]
                ]

                Btn {
                    required property var modelData
                    text: modelData[1]
                    picked: root.levelFilter === modelData[0]
                    onClicked: root.levelFilter = modelData[0]
                }
            }

            Rectangle {
                width: Math.max(160, Math.min(260, root.width * 0.25))
                height: 32
                color: Tokens.surface2
                border.width: 1
                border.color: filterInput.activeFocus ? Tokens.accent : Tokens.line2

                TextInput {
                    id: filterInput

                    anchors.fill: parent
                    anchors.margins: 8
                    verticalAlignment: TextInput.AlignVCenter
                    color: Tokens.fg
                    font.family: Tokens.mono
                    font.pixelSize: 11
                    onTextChanged: root.searchQuery = text

                    Lbl {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !filterInput.text
                        text: "FILTER LOGS..."
                        color: Tokens.mute
                        size: 9
                    }
                }
            }

            Btn {
                text: root.verbosity === 0 ? "STD" : root.verbosity === 1 ? "-V" : "-VV"
                icon: "tune"
                onClicked: {
                    root.verbosity = (root.verbosity + 1) % 3;
                    root.refresh();
                }
            }
            Btn {
                text: root.newestFirst ? "NEWEST" : "OLDEST"
                icon: "swap_vert"
                onClicked: root.newestFirst = !root.newestFirst
            }
            Btn {
                text: "LIVE"
                icon: root.live ? "sensors" : "pause"
                picked: root.live
                onClicked: root.live = !root.live
            }
            Btn {
                text: "REFRESH"
                icon: "refresh"
                onClicked: root.refresh()
            }
            Btn {
                text: "COPY"
                icon: "content_copy"
                onClicked: root.copyFiltered()
            }
        }

        // Error banner if qs log fails
        Rectangle {
            visible: root.errorMsg !== ""
            width: parent.width
            height: 38
            color: Tokens.surface2
            border.width: 1
            border.color: Tokens.warn

            Lbl {
                anchors.verticalCenter: parent.verticalCenter
                x: 12
                width: parent.width - 24
                elide: Text.ElideRight
                text: root.errorMsg
                color: Tokens.warn
                size: 10
            }
        }

        // Log stream container
        Rectangle {
            width: parent.width
            height: Math.max(160, parent.height - y)
            color: Tokens.sunk
            border.width: 1
            border.color: Tokens.line2
            clip: true

            Lbl {
                anchors.centerIn: parent
                visible: root.filteredEntries.length === 0
                text: root.loading ? "LOADING LOGS..." : "NO MATCHING LOG ENTRIES"
                color: Tokens.mute
                size: 10
            }

            ListView {
                id: logList

                anchors.fill: parent
                anchors.margins: 6
                spacing: 2
                clip: true
                model: root.filteredEntries

                delegate: Rectangle {
                    id: rowItem

                    required property var modelData
                    required property int index

                    readonly property color lvlColor: modelData.level === "ERR"
                        ? "#e03c50"
                        : modelData.level === "WARN"
                        ? Tokens.warn
                        : modelData.level === "INFO"
                        ? Tokens.accent
                        : Tokens.mute

                    width: logList.width - 10
                    height: Math.max(24, msgTxt.implicitHeight + 8)
                    color: rowHov.hovered ? Tokens.surface2 : (index % 2 === 0 ? "transparent" : Tokens.alpha(Tokens.fg, 0.02))

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 8

                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 60
                            text: rowItem.modelData.time || "--:--:--"
                            color: Tokens.mute
                            font.family: Tokens.mono
                            font.pixelSize: 10
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 44
                            height: 16
                            color: Tokens.alpha(rowItem.lvlColor, 0.16)
                            border.width: 1
                            border.color: Tokens.alpha(rowItem.lvlColor, 0.5)

                            Lbl {
                                anchors.centerIn: parent
                                text: rowItem.modelData.level
                                color: rowItem.lvlColor
                                size: 8
                                font.weight: Font.Bold
                            }
                        }

                        Txt {
                            id: msgTxt

                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(100, parent.width - 120)
                            text: rowItem.modelData.msg
                            color: rowItem.modelData.level === "ERR" || rowItem.modelData.level === "WARN" ? Tokens.fg : Tokens.fg2
                            font.family: Tokens.mono
                            font.pixelSize: 11
                            wrapMode: Text.WrapAnywhere
                        }
                    }

                    HoverHandler { id: rowHov }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            Quickshell.execDetached(["wl-copy", "--", rowItem.modelData.raw]);
                            Toast.showNotice("Log Line Copied", rowItem.modelData.level, "content_copy");
                        }
                    }
                }
            }

            // Scrollbar indicator
            Rectangle {
                visible: logList.contentHeight > logList.height + 4
                anchors.right: parent.right
                anchors.rightMargin: 2
                y: logList.visibleArea.yPosition * parent.height
                width: 3
                height: Math.max(24, logList.visibleArea.heightRatio * parent.height)
                color: Tokens.line3
            }
        }
    }
}
