import QtQuick
import "../../config"
import "../../services"
import "../../ui"

// The synced line on the wallpaper, in the band under the rule from the rail
// to the clock; while it is up the rule above is the track's timeline. It is
// up while a track with synced lyrics plays (Lyrics.desk) and nothing tiled
// covers this screen's workspace (`bare`). The wallpaper changes on its own
// every few seconds here, so a line is swapped the way the wallpaper swaps
// its activity letter: out with a short rise, in from just below. The fill
// follows the position 30 times a second.
//
//   ─■━━━━━━━━━━━━━━┃─────────────────────────────╷   ← rule = timeline
//         LYRICS 歌詞 ■ TITLE · ARTIST        LRCLIB · SYNCED  07 / 25
//         The line being sung, filled as it is sung
//         the next line, quiet
Item {
    id: root

    required property real railX
    required property real ruleY
    required property real end     // the band's right edge
    property bool on: true         // off where another surface draws the band
    property bool bare: true
    readonly property bool want: on && Lyrics.desk && bare
    property bool up: false
    property real reach: 0         // how far the timeline is drawn along the rule

    function p2(n: int): string {
        return String(n).padStart(2, "0");
    }

    // a line's words; "" for a gap, and for the intro before the first line
    function words(k: int): string {
        const t = Lyrics.lines[k]?.text ?? "";
        return t === "♪" ? "" : t;
    }

    function sync(instant: bool): void {
        now.put(words(Lyrics.line), instant);
        next.put(words(Lyrics.line + 1), instant);
    }

    function show(): void {
        Lyrics.poll();
        up = true;
        sync(true);
        const p = Lyrics.player;
        track.play(`${p?.trackTitle ?? ""} · ${p?.trackArtist ?? ""}`.toUpperCase());
        body.show(360);
        draw.stop();
        draw.to = 1;
        draw.duration = Tokens.ms(420);
        draw.easing.bezierCurve = Tokens.ease;
        draw.start();
    }

    function hide(): void {
        up = false;
        body.hide(220);
        draw.stop();
        draw.to = 0;
        draw.duration = Tokens.ms(220);
        draw.easing.bezierCurve = Tokens.easeIn;
        draw.start();
    }

    x: railX + 56
    y: ruleY + 22
    width: end - x
    height: 130
    visible: body.shown || reach > 0

    onWantChanged: want ? show() : hide()
    Component.onCompleted: if (want) show()

    Connections {
        target: Lyrics
        enabled: root.up

        function onLineChanged(): void {
            root.sync(false);
        }
    }

    NumberAnimation {
        id: draw

        target: root
        property: "reach"
        easing.type: Easing.BezierSpline
    }

    // the rule above, from the accent node: elapsed in ink, the playhead, a tick at the end
    Item {
        readonly property real len: Lyrics.player?.length ?? 0
        readonly property real q: len > 0 ? Math.min(1, Lyrics.pos / len) : 0

        x: root.railX + 5 - root.x
        y: -22
        width: root.end - root.railX - 5
        height: 1
        transform: Scale {
            xScale: root.reach
        }

        Rectangle {
            width: parent.width * parent.q
            height: 1
            color: Tokens.fg
        }
        Rectangle {
            x: parent.width * parent.q - 1
            y: -5
            width: 3
            height: 11
            color: Tokens.fg
        }
        Rectangle {
            x: parent.width - 1
            y: -4
            width: 1
            height: 9
            color: Tokens.line3
        }
    }

    Wipe {
        id: body

        width: root.width
        height: root.height
        progress: 0
        bar: false

        Item {
            width: body.width
            height: 12

            Row {
                id: headL

                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Lbl {
                    strong: true
                    text: "LYRICS"
                }
                Txt {
                    visible: Tokens.zh
                    text: "歌詞"
                    color: Tokens.mute
                    font.family: Tokens.cjk
                    font.pixelSize: 11
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    color: Tokens.accent
                }
            }
            Decode {
                id: track

                anchors.left: headL.right
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, Math.min(implicitWidth, headR.x - x - 32))
                color: Tokens.fg2
                font.family: Tokens.mono
                font.pixelSize: 10
                font.letterSpacing: 10 * Tokens.track
            }
            Row {
                id: headR

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Lbl {
                    text: "LRCLIB · SYNCED"
                }
                Row {
                    spacing: 5

                    Roll {
                        value: root.p2(Lyrics.line + 1)
                        family: Tokens.mono
                        pixelSize: 10
                    }
                    Lbl {
                        strong: true
                        text: `/ ${root.p2(Lyrics.lines.length)}`
                    }
                }
            }
        }

        Slot {
            id: now

            y: 30
            width: body.width
            height: 66
            size: 56
            least: 34
            square: 18
            live: true
        }
        Slot {
            id: next

            y: 98
            width: body.width
            height: 32
            size: 24
            least: 16
            square: 10
            delay: 60
        }
    }

    // one line in two copies: on a change the current one leaves with a short
    // rise and the other enters with the new words from just below, the way
    // the activity letter is swapped
    component Slot: Item {
        id: slot

        property real size: 56
        property real least: 34
        property real square: 18
        property bool live: false     // fills as it is sung
        property int delay: 0
        property list<string> texts: ["", ""]
        property bool flip: false      // which copy is current

        function put(text: string, instant: bool): void {
            const t = texts.slice();
            t[flip ? 0 : 1] = text;
            texts = t;
            flip = !flip;
            const inn = flip ? c1 : c0, out = flip ? c0 : c1;
            if (instant) {
                inn.settle(true);
                out.settle(false);
                return;
            }
            out.leave(delay);
            inn.enter(delay + 160);
        }

        Copy {
            id: c0

            slot: slot
            which: 0
        }
        Copy {
            id: c1

            slot: slot
            which: 1
            opacity: 0
        }
    }

    component Copy: Item {
        id: copy

        required property Item slot
        required property int which
        readonly property bool current: slot.flip === (which === 1)
        readonly property string text: slot.texts[which]
        readonly property bool gap: text === ""
        // the old line was sung to the end
        readonly property real fill: !slot.live ? 0 : current ? Lyrics.fill : 1
        property real dy: 0

        function settle(shown: bool): void {
            leaving.stop();
            entering.stop();
            opacity = shown ? 1 : 0;
            dy = 0;
        }
        function leave(wait: int): void {
            entering.stop();
            leaving.wait = wait;
            leaving.restart();
        }
        function enter(wait: int): void {
            leaving.stop();
            opacity = 0;
            dy = 8;
            entering.wait = wait;
            entering.restart();
        }

        y: dy
        width: slot.width
        height: slot.height
        visible: opacity > 0

        SequentialAnimation {
            id: leaving

            property int wait: 0

            PauseAnimation {
                duration: Tokens.ms(leaving.wait)
            }
            ParallelAnimation {
                NumberAnimation {
                    target: copy
                    property: "opacity"
                    to: 0
                    duration: Tokens.ms(160)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.easeIn
                }
                NumberAnimation {
                    target: copy
                    property: "dy"
                    to: -8
                    duration: Tokens.ms(160)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.easeIn
                }
            }
        }
        SequentialAnimation {
            id: entering

            property int wait: 0

            PauseAnimation {
                duration: Tokens.ms(entering.wait)
            }
            ParallelAnimation {
                NumberAnimation {
                    target: copy
                    property: "opacity"
                    to: 1
                    duration: Tokens.ms(320)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.ease
                }
                NumberAnimation {
                    target: copy
                    property: "dy"
                    to: 0
                    duration: Tokens.ms(320)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.ease
                }
            }
        }

        Txt {
            id: base

            visible: !copy.gap
            width: parent.width
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            text: copy.text
            color: Tokens.mute
            font.family: Tokens.display
            font.weight: Tokens.bold
            font.pixelSize: copy.slot.size
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: copy.slot.least
        }
        // the sung part in ink, as in the player station
        Item {
            visible: !copy.gap && copy.fill > 0
            width: base.contentWidth * copy.fill
            height: parent.height
            clip: true

            Txt {
                width: base.width
                height: base.height
                verticalAlignment: Text.AlignVCenter
                text: base.text
                color: Tokens.fg
                font: base.font
                fontSizeMode: base.fontSizeMode
                minimumPixelSize: base.minimumPixelSize
            }
        }
        // a gap counts down like a segmented meter: filled squares, the lead in accent
        Row {
            id: squares

            readonly property int n: copy.slot.live ? Math.min(3, Math.floor(copy.fill * 3) + 1) : 0

            visible: copy.gap
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(copy.slot.square * 2 / 3)

            Repeater {
                model: 3

                Rectangle {
                    required property int index
                    readonly property bool on: index < squares.n

                    width: copy.slot.square
                    height: copy.slot.square
                    color: !on ? "transparent" : index === squares.n - 1 ? Tokens.accent : Tokens.fg
                    border.width: on ? 0 : 1
                    border.color: Tokens.line3
                }
            }
        }
    }
}
