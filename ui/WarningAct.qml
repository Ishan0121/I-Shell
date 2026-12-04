import QtQuick
import "../config"

// The WARNING act: black, orange, hazard bands, a crawling outlined word.
// Content goes in the middle; set `shown` to bring it in and out.
Item {
    id: root

    default property alias content: middle.data
    property bool shown: false
    property string code: ""
    property string word: "WARNING"

    anchors.fill: parent
    visible: shown || fade.running

    onShownChanged: {
        fade.to = shown ? 1 : 0;
        fade.duration = Tokens.ms(shown ? 140 : 260);
        fade.restart();
        if (shown) {
            top.show(280);
            bottom.show(280);
            flash.cut(2);
        } else {
            top.hide(220);
            bottom.hide(220);
        }
    }

    Rectangle {
        id: bg

        anchors.fill: parent
        color: Tokens.alpha(Tokens.warnBg, 0.95)
        opacity: 0

        NumberAnimation on opacity {
            id: fade

            running: false
        }
    }

    // the word crawls behind everything, outlined
    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 320
        clip: true
        opacity: bg.opacity

        Row {
            id: crawl

            spacing: 90

            Repeater {
                model: 8

                Text {
                    text: root.word
                    color: "transparent"
                    style: Text.Outline
                    styleColor: Tokens.alpha(Tokens.warn, 0.13)
                    font.family: Tokens.display
                    font.weight: Tokens.heavy
                    font.pixelSize: 320
                    renderType: Text.QtRendering
                }
            }

            NumberAnimation on x {
                running: root.visible
                loops: Animation.Infinite
                from: 0
                to: -crawl.width / 2
                duration: 40000
            }
        }
    }

    Wipe {
        id: top

        dir: "right"
        progress: 0
        barColor: Tokens.warnFg
        y: 72
        width: parent.width
        height: 56

        Hazard {
            anchors.fill: parent
            text: root.code
            running: root.visible
        }
    }
    Wipe {
        id: bottom

        dir: "left"
        progress: 0
        barColor: Tokens.warnFg
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 72
        width: parent.width
        height: 56

        Hazard {
            anchors.fill: parent
            text: root.code
            reverse: true
            running: root.visible
        }
    }

    Item {
        id: middle

        anchors.fill: parent
        opacity: bg.opacity
    }

    Item {
        anchors.fill: parent
        anchors.margins: 16
        opacity: bg.opacity

        Corners {
            len: 40
            weight: 2
            inset: 0
            color: Tokens.warn
        }
    }

    Flash {
        id: flash

        color: Tokens.warnFg
    }
}
