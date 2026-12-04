import QtQuick
import "../config"

// orange / black stripes with a label plate at each end; they crawl while
// `running`, which callers tie to the act being on screen
Rectangle {
    id: root

    property string text: ""
    property bool running: false
    property bool reverse: false

    height: 56
    color: Tokens.warn
    clip: true

    Item {
        id: stripes

        width: parent.width + 64
        height: parent.height

        Repeater {
            model: Math.max(0, Math.ceil(stripes.width / 32) + 2)

            Rectangle {
                required property int index

                x: index * 32 - 32
                y: -20
                width: 16
                height: root.height + 40
                color: "#111214"
                rotation: 45
            }
        }

        NumberAnimation on x {
            running: root.running
            loops: Animation.Infinite
            from: root.reverse ? -45.25 : 0
            to: root.reverse ? 0 : -45.25
            duration: 1600
        }
    }

    Repeater {
        model: 2

        Rectangle {
            required property int index

            x: index === 0 ? 160 : root.width - 160 - width
            anchors.verticalCenter: parent.verticalCenter
            width: plate.implicitWidth + 32
            height: 30
            color: Tokens.warn

            Txt {
                id: plate

                anchors.centerIn: parent
                text: root.text
                color: "#111214"
                font.family: Tokens.mono
                font.pixelSize: 13
                font.weight: Font.Bold
                font.letterSpacing: 3.9
            }
        }
    }
}
