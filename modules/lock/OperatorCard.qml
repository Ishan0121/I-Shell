import QtQuick
import "../../config"
import "../../services"
import "../../ui"

// who is locked out, and the key cells
Rectangle {
    id: root

    required property var lock
    readonly property int cells: 24

    function p2(n: int): string {
        return String(n).padStart(2, "0");
    }

    // a 5x5 mirrored mark from the user name; the centre is always the accent
    readonly property list<bool> mark: {
        let h = 2166136261;
        for (const c of Sys.user)
            h = Math.imul(h ^ c.charCodeAt(0), 16777619) >>> 0;
        const out = [];
        for (let y = 0; y < 5; y++)
            for (let x = 0; x < 5; x++)
                out.push(((h >>> (y * 3 + (x < 3 ? x : 4 - x))) & 1) === 1);
        return out;
    }

    readonly property string status: {
        switch (lock.phase) {
        case "verifying":
            return "VERIFYING · PAM";
        case "denied":
            return lock.message;
        case "opening":
            return Tokens.bi("ACCESS GRANTED", "存取允許");
        case "ready":
            if (lock.message !== "")
                return lock.message;
            return lock.buffer.length ? `INPUT · ${p2(lock.buffer.length)} CHAR` : lock.attempts ? `RETRY · ATTEMPT ${p2(lock.attempts + 1)}` : "AWAITING CREDENTIAL";
        }
        return "";
    }

    width: 660
    height: column.height
    color: Tokens.surface
    border.width: 1
    border.color: Tokens.line2

    Corners {}

    Flash {
        id: flash
    }

    Connections {
        target: root.lock

        function onPhaseChanged(): void {
            if (root.lock.phase === "opening")
                flash.cut(2);
        }
    }

    Column {
        id: column

        width: parent.width

        Item {
            width: parent.width
            height: 44

            Row {
                x: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Tag {
                    text: "OPERATOR"
                }
                Txt {
                    visible: Tokens.zh
                    y: 2
                    text: "操作者"
                    color: Tokens.mute
                    font.family: Tokens.cjk
                    font.pixelSize: 11
                }
            }
            Lbl {
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                text: `AUTH · PAM_${Config.lock.pam.toUpperCase()}`
            }
            Rectangle {
                x: 16
                anchors.bottom: parent.bottom
                width: parent.width - 32
                height: 1
                color: Tokens.line2

                Rectangle {
                    width: 28
                    height: 1
                    color: Tokens.accent
                }
            }
        }

        Row {
            leftPadding: 20
            topPadding: 22
            bottomPadding: 20
            spacing: 24

            Rectangle {
                width: grid.width + 20
                height: grid.height + 20
                color: "transparent"
                border.width: 1
                border.color: Tokens.line3

                Grid {
                    id: grid

                    anchors.centerIn: parent
                    columns: 5
                    spacing: 3

                    Repeater {
                        model: 25

                        Rectangle {
                            required property int index

                            width: 18
                            height: 18
                            color: index === 12 ? Tokens.accent : root.mark[index] ? Tokens.fg : Tokens.line
                        }
                    }
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Txt {
                    text: Sys.user.toUpperCase()
                    font.family: Tokens.display
                    font.weight: Tokens.heavy
                    font.pixelSize: 52
                }
                Lbl {
                    text: `${Sys.user} · ${Sys.host.toUpperCase()}`
                }
            }
        }

        Grid {
            x: 20
            columns: 2
            columnSpacing: 28

            Repeater {
                model: [["SESSION", `${Compositor.compositor.toUpperCase()} / WAYLAND`], ["KERNEL", Sys.kernel], ["UPTIME", Sys.uptime], ["ATTEMPTS", root.p2(root.lock.attempts)]]

                Item {
                    required property var modelData

                    width: (root.width - 40 - 28) / 2
                    height: 40

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Tokens.line
                    }
                    Lbl {
                        y: 15
                        text: parent.modelData[0]
                    }
                    Txt {
                        anchors.right: parent.right
                        y: 12
                        text: parent.modelData[1]
                        font.family: Tokens.mono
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

        Item {
            width: parent.width
            height: 118

            Row {
                x: 20
                y: 24
                spacing: 10

                Lbl {
                    strong: true
                    text: "AUTHORIZATION KEY"
                }
                Txt {
                    visible: Tokens.zh
                    y: -1
                    text: "授權金鑰"
                    color: Tokens.mute
                    font.family: Tokens.cjk
                    font.pixelSize: 11
                }
            }
            Lbl {
                anchors.right: parent.right
                anchors.rightMargin: 20
                y: 24
                text: `${root.p2(root.lock.buffer.length)} CHAR`
            }
            Row {
                x: 20
                y: 46
                spacing: 4

                Repeater {
                    model: root.cells

                    Rectangle {
                        required property int index
                        readonly property int n: root.lock.buffer.length
                        readonly property bool filled: index < Math.min(n, root.cells)
                        readonly property bool caret: index === n && root.lock.phase === "ready"

                        width: (root.width - 40 - (root.cells - 1) * 4) / root.cells
                        height: 36
                        color: filled ? (n > root.cells && index === root.cells - 1 ? Tokens.accent : Tokens.fg) : caret ? Tokens.accent : "transparent"
                        border.width: filled || caret ? 0 : 1
                        border.color: Tokens.line2
                    }
                }
            }
            Row {
                x: 20
                y: 96
                spacing: 10

                Rectangle {
                    y: 3
                    width: 6
                    height: 6
                    color: root.lock.phase === "opening" ? Tokens.accent : root.lock.phase === "denied" ? Tokens.warn : Tokens.fg
                }
                Decode {
                    target: root.status
                    onTargetChanged: play()
                    duration: 220
                    font.family: Tokens.mono
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.9
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Tokens.line2
        }

        Row {
            leftPadding: 20
            topPadding: 14
            bottomPadding: 18
            spacing: 8

            Repeater {
                model: [["SUSPEND", false, () => Session.suspend()], ["REBOOT", true, () => Session.reboot()], ["SHUTDOWN", true, () => Session.shutdown()]]

                Rectangle {
                    id: btn

                    required property var modelData
                    property bool armed: false

                    width: label.implicitWidth + 24
                    height: 28
                    color: armed ? Tokens.warn : hov.hovered ? Tokens.inv : "transparent"
                    border.width: armed || hov.hovered ? 0 : 1
                    border.color: Tokens.line3

                    Lbl {
                        id: label

                        anchors.centerIn: parent
                        text: btn.armed ? `${btn.modelData[0]} · AGAIN` : btn.modelData[0]
                        color: btn.armed ? "#111214" : hov.hovered ? Tokens.invFg : Tokens.fg
                        font.weight: Font.DemiBold
                    }
                    HoverHandler {
                        id: hov
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (btn.modelData[1] && !btn.armed) {
                                btn.armed = true;
                                disarm.restart();
                                return;
                            }
                            btn.armed = false;
                            btn.modelData[2]();
                        }
                    }
                    Timer {
                        id: disarm

                        interval: 2400
                        onTriggered: btn.armed = false
                    }
                }
            }
        }
    }
}
