import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../ui"

// One output of the lock. The output the lock started on carries the
// operator card and the key; the others show a seal and a clock.
WlSessionLockSurface {
    id: surface

    required property var lock
    readonly property bool primary: screen?.name === lock.primary || lock.primary === ""
    readonly property string lockStyle: Config.lock.style || "lab"
    readonly property bool isCenter: lockStyle === "center"
    readonly property bool isMinimal: lockStyle === "minimal"
    readonly property int clockPx: isMinimal
        ? Math.round(Math.min(128, width * 0.09, height * 0.16))
        : isCenter
            ? Math.round(Math.min(200, width * 0.13, height * 0.21))
            : Math.round(Math.min(320, width * 0.165, height * 0.29))
    readonly property int deniedPx: Math.round(Math.min(236, width * 0.12, height * 0.20))

    color: Tokens.bg

    function p2(n: int): string {
        return String(n).padStart(2, "0");
    }

    Item {
        id: root

        anchors.fill: parent
        focus: true

        Keys.onPressed: e => {
            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)
                surface.lock.submit();
            else if (e.key === Qt.Key_Backspace)
                surface.lock.erase((e.modifiers & Qt.ControlModifier) !== 0);
            else if (e.key === Qt.Key_Escape)
                surface.lock.erase(true);
            else if (e.text.length > 0 && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
                surface.lock.type(e.text);
            e.accepted = true;
        }

        // the desktop as it was, under the doors
        Image {
            anchors.fill: parent
            visible: surface.lock.doors < 1
            source: surface.screen ? "file://" + surface.lock.shot(surface.screen.name) + "?" + surface.lock.lockedAt.getTime() : ""
            cache: false
            fillMode: Image.Stretch
            sourceSize: Qt.size(surface.width * (surface.screen?.devicePixelRatio ?? 1), surface.height * (surface.screen?.devicePixelRatio ?? 1))
        }

        Door {
            west: true
            x: -width * (1 - surface.lock.doors)
            label: "SEALED"
            note: `DOOR A · ${Sys.host.toUpperCase()}`
        }
        Door {
            west: false
            x: parent.width / 2 + width * (1 - surface.lock.doors)
            label: "SESSION"
            note: "DOOR B · EXT-SESSION-LOCK-V1"
        }

        Rectangle {
            anchors.centerIn: parent
            width: 2
            height: parent.height * surface.lock.seam
            color: Tokens.accent
        }

        Item {
            id: ui

            anchors.fill: parent
            opacity: surface.lock.ui
            visible: opacity > 0

            Column {
                visible: !surface.isCenter && !surface.isMinimal
                x: 56
                y: 52

                Txt {
                    text: Sys.host.toUpperCase()
                    font.family: Tokens.display
                    font.weight: Tokens.bold
                    font.pixelSize: 40
                    font.letterSpacing: 2
                }
                Lbl {
                    topPadding: 10
                    text: surface.primary ? `${Compositor.compositor.toUpperCase()} · WAYLAND SESSION` : "SECONDARY · SEALED"
                    color: Tokens.fg2
                    size: 11
                }
                Row {
                    visible: surface.primary
                    topPadding: 6
                    spacing: 10

                    Txt {
                        text: "SESSION"
                        font.family: Tokens.display
                        font.weight: Tokens.thin
                        font.pixelSize: 34
                    }
                    Txt {
                        text: "SEALED"
                        font.family: Tokens.display
                        font.weight: Tokens.heavy
                        font.pixelSize: 34
                    }
                }
            }

            Column {
                visible: surface.primary && !surface.isMinimal
                anchors.right: parent.right
                anchors.rightMargin: 56
                y: 56
                spacing: 6

                Lbl {
                    anchors.right: parent.right
                    text: `LOCKED AT ${Config.formatTimeSeconds(surface.lock.lockedAt)}`
                }
                Lbl {
                    anchors.right: parent.right
                    text: `SEAT0 · ${surface.screen?.name ?? ""} · PAM ${Config.lock.pam.toUpperCase()}`
                }
                Rectangle {
                    anchors.right: parent.right
                    width: 48
                    height: 3
                    color: Tokens.fg
                }
            }

            SystemClock {
                id: clock

                precision: surface.primary ? SystemClock.Seconds : SystemClock.Minutes
            }

            // ── primary: clock, operator card, media ──
            Column {
                id: primaryClock

                visible: surface.primary
                x: surface.isCenter ? Math.round((parent.width - width) / 2) : (surface.isMinimal ? 56 : Math.round(parent.width * 0.058))
                y: surface.isCenter ? Math.round(parent.height * 0.07) : (surface.isMinimal ? 48 : Math.round(parent.height * (parent.height < 820 ? 0.22 : 0.28)))
                spacing: 0

                Row {
                    anchors.horizontalCenter: surface.isCenter ? parent.horizontalCenter : undefined

                    Item {
                        visible: surface.isCenter && Config.lock.showSeconds
                        width: secGap.width + secBox.width
                        height: 1
                    }
                    Roll {
                        value: surface.p2(Config.formatHour(clock.hours))
                        family: Tokens.display
                        weight: Tokens.thin
                        pixelSize: surface.clockPx
                    }
                    Txt {
                        text: ":"
                        color: Tokens.mute
                        font.family: Tokens.display
                        font.weight: Tokens.thin
                        font.pixelSize: surface.clockPx
                    }
                    Roll {
                        value: surface.p2(clock.minutes)
                        family: Tokens.display
                        weight: Tokens.thin
                        pixelSize: surface.clockPx
                    }
                    Item {
                        id: secGap

                        width: Math.max(12, Math.round(surface.clockPx * 0.075))
                        height: 1
                    }
                    Rectangle {
                        id: secBox

                        visible: Config.lock.showSeconds
                        y: Math.round(surface.clockPx * 0.125)
                        width: secs.width + 20
                        height: secs.height + 12
                        color: Tokens.inv

                        Roll {
                            id: secs

                            anchors.centerIn: parent
                            value: surface.p2(clock.seconds)
                            family: Tokens.display
                            weight: Tokens.bold
                            pixelSize: Math.max(24, Math.round(surface.clockPx * 0.125))
                            color: Tokens.invFg
                        }
                    }
                }
                Row {
                    anchors.horizontalCenter: surface.isCenter ? parent.horizontalCenter : undefined
                    leftPadding: surface.isCenter ? 0 : 14
                    topPadding: surface.isCenter ? 16 : 26
                    spacing: 14

                    Rectangle {
                        y: 5
                        width: 6
                        height: 6
                        color: Tokens.accent
                    }
                    Lbl {
                        strong: true
                        size: 16
                        text: {
                            const d = clock.date;
                            return `${["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"][d.getDay()]} · ${d.getFullYear()}.${surface.p2(d.getMonth() + 1)}.${surface.p2(d.getDate())}`;
                        }
                    }
                }
                Row {
                    anchors.horizontalCenter: surface.isCenter ? parent.horizontalCenter : undefined
                    leftPadding: surface.isCenter ? 0 : 14
                    topPadding: surface.isCenter ? 18 : 30
                    spacing: 16

                    Tag {
                        text: "SESSION SEALED"
                    }
                    Txt {
                        visible: Tokens.zh
                        y: 2
                        text: "工作階段已封存"
                        color: Tokens.mute
                        font.family: Tokens.cjk
                        font.pixelSize: 11
                    }
                    Lbl {
                        y: 4
                        text: {
                            const s = Math.max(0, Math.floor((clock.date - surface.lock.lockedAt) / 1000));
                            return `ELAPSED ${surface.p2(Math.floor(s / 3600))}:${surface.p2(Math.floor(s / 60) % 60)}:${surface.p2(s % 60)}`;
                        }
                    }
                }
            }

            OperatorCard {
                visible: surface.primary
                lock: surface.lock
                x: surface.isCenter || surface.isMinimal
                    ? Math.round((parent.width - width) / 2)
                    : Math.round(parent.width * 0.555)
                y: surface.isCenter
                    ? Math.round(primaryClock.y + primaryClock.height + 24)
                    : surface.isMinimal
                        ? Math.round((parent.height - height) / 2)
                        : Math.round(parent.height * 0.2)
            }

            MediaCard {
                visible: surface.primary && Players.active !== null
                compact: surface.isCenter || surface.isMinimal
                x: surface.isCenter || surface.isMinimal ? 56 : Math.round(parent.width * 0.064)
                anchors.bottom: parent.bottom
                anchors.bottomMargin: surface.isCenter || surface.isMinimal ? 48 : 112
            }

            Lbl {
                visible: surface.primary
                anchors.right: parent.right
                anchors.rightMargin: 56
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 52
                text: "⏎ SUBMIT · ESC CLEAR · CTRL+⌫ ERASE"
            }

            // ── secondary: a clock across the seam ──
            Item {
                visible: !surface.primary
                anchors.fill: parent

                Row {
                    anchors.right: parent.horizontalCenter
                    anchors.rightMargin: 90
                    anchors.verticalCenter: parent.verticalCenter

                    Roll {
                        value: surface.p2(Config.formatHour(clock.hours))
                        family: Tokens.display
                        weight: Tokens.thin
                        pixelSize: 220
                    }
                    Txt {
                        text: ":"
                        color: Tokens.mute
                        font.family: Tokens.display
                        font.weight: Tokens.thin
                        font.pixelSize: 220
                    }
                    Roll {
                        value: surface.p2(clock.minutes)
                        family: Tokens.display
                        weight: Tokens.thin
                        pixelSize: 220
                    }
                }
                Column {
                    anchors.left: parent.horizontalCenter
                    anchors.leftMargin: 90
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    Tag {
                        text: "SEALED"
                    }
                    Lbl {
                        text: `INPUT ON ${surface.lock.primary}`
                    }
                }
            }

            Item {
                anchors.fill: parent
                anchors.margins: 16

                Corners {
                    len: 28
                    inset: 0
                    color: Tokens.line3
                }
            }
        }

        WarningAct {
            shown: surface.lock.phase === "denied"
            code: "SECURITY EXCEPTION · PAM_AUTH_ERR"

            Item {
                visible: surface.primary
                anchors.fill: parent

                Column {
                    x: Math.round(Math.min(160, parent.width * 0.08))
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    Row {
                        spacing: 14
                        bottomPadding: 26

                        Tag {
                            text: "SECURITY EXCEPTION"
                            accent: true
                            color: Tokens.warn
                        }
                        Txt {
                            visible: Tokens.zh
                            y: 2
                            text: "安全例外"
                            color: Tokens.alpha(Tokens.warnFg, 0.62)
                            font.family: Tokens.cjk
                            font.pixelSize: 11
                        }
                    }
                    Txt {
                        text: "ACCESS"
                        color: Tokens.warnFg
                        font.family: Tokens.display
                        font.weight: Tokens.heavy
                        font.pixelSize: surface.deniedPx
                        lineHeight: 0.9
                    }
                    Txt {
                        text: "DENIED"
                        color: Tokens.warn
                        font.family: Tokens.display
                        font.weight: Tokens.heavy
                        font.pixelSize: surface.deniedPx
                        lineHeight: 0.9
                    }
                    Txt {
                        visible: Tokens.zh
                        topPadding: 30
                        text: "拒絕存取 · 授權金鑰不符"
                        color: Tokens.warnFg
                        font.family: Tokens.cjk
                        font.pixelSize: 26
                        font.letterSpacing: 7.8
                    }
                }

                Column {
                    anchors.right: parent.right
                    anchors.rightMargin: Math.round(Math.min(160, parent.width * 0.08))
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(540, Math.max(260, parent.width * 0.34))
                    spacing: 0

                    Repeater {
                        model: [["ATTEMPT", surface.p2(surface.lock.attempts)], ["REASON", surface.lock.message], ["SERVICE", "PAM · " + Config.lock.pam.toUpperCase()]]

                        Item {
                            required property var modelData

                            width: parent.width
                            height: 56

                            Lbl {
                                y: 22
                                text: parent.modelData[0]
                                color: Tokens.alpha(Tokens.warnFg, 0.55)
                            }
                            Txt {
                                anchors.right: parent.right
                                y: 18
                                width: Math.min(implicitWidth, 400)
                                horizontalAlignment: Text.AlignRight
                                text: parent.modelData[1]
                                color: Tokens.warnFg
                                font.family: Tokens.mono
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                            }
                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: 1
                                color: Tokens.alpha(Tokens.warnFg, 0.14)
                            }
                        }
                    }
                    Item {
                        width: 540
                        height: 30
                    }
                    Rectangle {
                        width: 540
                        height: 4
                        color: Tokens.alpha(Tokens.warnFg, 0.14)

                        Rectangle {
                            height: parent.height
                            color: Tokens.warn
                            width: parent.width

                            NumberAnimation on width {
                                running: surface.lock.phase === "denied"
                                from: 540
                                to: 0
                                duration: 2400
                            }
                        }
                    }
                }
            }

            Column {
                visible: !surface.primary
                anchors.centerIn: parent
                spacing: 20

                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "ACCESS DENIED"
                    color: Tokens.warn
                    font.family: Tokens.display
                    font.weight: Tokens.heavy
                    font.pixelSize: 128
                }
                Lbl {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: `REPORTED BY ${surface.lock.primary} · ATTEMPT ${surface.p2(surface.lock.attempts)}`
                    color: Tokens.alpha(Tokens.warnFg, 0.55)
                }
            }
        }
    }

    component Door: Item {
        id: door

        property bool west: true
        property string label
        property string note

        width: parent ? parent.width / 2 : 0
        height: parent ? parent.height : 0
        clip: true

        // flat: a gradient this shallow bands into steps on an 8-bit surface
        Rectangle {
            anchors.fill: parent
            color: door.west ? Tokens.bg : Tokens.surface
        }

        Repeater {
            model: Math.max(0, Math.ceil(door.width / 160)) * Math.max(0, Math.ceil(door.height / 160))

            Item {
                required property int index
                readonly property int cols: Math.ceil(door.width / 160)

                x: (index % cols) * 160 + (door.west ? 80 : 0) - 7
                y: Math.floor(index / cols) * 160 + 80 - 7
                width: 15
                height: 15
                opacity: 0.3

                Rectangle { x: 7; width: 1; height: 15; color: Tokens.line3 }
                Rectangle { y: 7; width: 15; height: 1; color: Tokens.line3 }
            }
        }

        // the word as large as the door allows, cropped only top or bottom
        TextMetrics {
            id: labelSize

            font.family: Tokens.display
            font.weight: Tokens.heavy
            font.pixelSize: 340
            text: door.label
        }

        Text {
            x: door.west ? door.width - width - 70 : 70
            y: door.west ? door.height - height + 70 : -60
            text: door.label
            color: "transparent"
            style: Text.Outline
            styleColor: Tokens.line
            font.family: Tokens.display
            font.weight: Tokens.heavy
            font.pixelSize: Math.floor(Math.min(340, 340 * (door.width - 140) / Math.max(1, labelSize.advanceWidth)))
            renderType: Text.QtRendering
        }

        Lbl {
            x: door.west ? door.width - implicitWidth - 44 : 44
            y: door.west ? 56 : door.height - 56 - height
            text: door.note
        }

        // the leading edge: ink with notches; shut, the two meet as a stripe
        Rectangle {
            x: door.west ? door.width - 12 : 0
            width: 12
            height: door.height
            color: Tokens.inv

            Repeater {
                model: Math.max(0, Math.ceil(door.height / 40))

                Rectangle {
                    required property int index

                    y: index * 40 + 39
                    width: 12
                    height: 1
                    color: Tokens.alpha(Tokens.invFg, 0.4)
                }
            }
        }
    }
}
