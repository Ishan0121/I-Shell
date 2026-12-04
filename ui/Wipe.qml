import QtQuick
import "../config"

// WIPE: an ink bar travels in `dir`; the content is revealed behind it on
// show() and erased behind it on hide(). The clip is a scissor rect, so this
// costs nothing once settled.
Item {
    id: root

    default property alias content: inner.data
    property string dir: "right"   // right | left | down | up
    property real progress: 1
    property bool bar: true
    property color barColor: Tokens.inv
    property bool hiding: false
    readonly property bool shown: progress > 0
    readonly property bool horizontal: dir === "right" || dir === "left"
    // the visible part grows from the start edge when revealing right/down
    // and when erasing left/up
    readonly property bool fromStart: hiding ? (dir === "left" || dir === "up") : (dir === "right" || dir === "down")
    readonly property real span: horizontal ? width : height
    readonly property real barSize: Math.max(6, Math.min(28, span * 0.06))

    signal finished

    function show(ms: int): void {
        hiding = false;
        anim.stop();
        anim.from = progress >= 1 ? 0 : progress;
        anim.to = 1;
        anim.duration = Tokens.ms(ms || 260);
        anim.easing.bezierCurve = Tokens.ease;
        anim.start();
    }

    function hide(ms: int): void {
        hiding = true;
        anim.stop();
        anim.from = progress;
        anim.to = 0;
        anim.duration = Tokens.ms(ms || 180);
        anim.easing.bezierCurve = Tokens.easeIn;
        anim.start();
    }

    visible: shown

    Item {
        id: clipper

        readonly property real edge: root.span * root.progress
        x: root.horizontal && !root.fromStart ? root.width - edge : 0
        y: !root.horizontal && !root.fromStart ? root.height - edge : 0
        width: root.horizontal ? edge : root.width
        height: root.horizontal ? root.height : edge
        clip: root.progress < 1

        Item {
            id: inner

            x: -clipper.x
            y: -clipper.y
            width: root.width
            height: root.height
        }
    }

    Rectangle {
        visible: root.bar && anim.running
        color: root.barColor
        opacity: root.progress > 0.9 ? (1 - root.progress) * 10 : 1
        readonly property real at: root.fromStart ? clipper.edge - root.barSize : root.span - clipper.edge
        x: root.horizontal ? Math.max(0, at) : 0
        y: root.horizontal ? 0 : Math.max(0, at)
        width: root.horizontal ? root.barSize : root.width
        height: root.horizontal ? root.height : root.barSize
    }

    NumberAnimation {
        id: anim

        target: root
        property: "progress"
        easing.type: Easing.BezierSpline
        onFinished: root.finished()
    }
}
