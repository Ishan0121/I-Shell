import QtQuick
import "../config"

// a segmented level: ink segments up to the value, the last one in accent;
// press or drag to pick
Item {
    id: level

    property string title
    property string zh
    property real value: 0
    property int segments: 40
    property bool muted: false
    property string readout: ""   // replaces the percentage
    property real wheelStep: 0.05
    property real defaultValue: -1
    readonly property bool canReset: defaultValue >= 0 && Math.abs(value - defaultValue) > 0.005
    signal picked(real v)

    implicitHeight: 64

    Row {
        x: 16
        y: 12
        width: Math.max(0, level.width - 32 - rightRow.width - 12)
        spacing: 10

        Lbl {
            anchors.verticalCenter: parent.verticalCenter
            strong: true
            text: level.title
        }
        Lbl {
            visible: Tokens.zh && level.zh !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: level.zh
        }
    }
    Row {
        id: rightRow

        anchors.right: parent.right
        anchors.rightMargin: 16
        y: 6
        spacing: 8

        Rectangle {
            visible: level.canReset
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 20
            color: rstHov.hovered ? Tokens.alpha(Tokens.accent, 0.16) : "transparent"
            border.width: 1
            border.color: rstHov.hovered ? Tokens.accent : Tokens.line2

            Icon {
                anchors.centerIn: parent
                text: "restart_alt"
                font.pixelSize: 13
                color: rstHov.hovered ? Tokens.accent : Tokens.mute
            }
            HoverHandler { id: rstHov }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: level.picked(level.defaultValue)
            }
        }

        Roll {
            id: valRoll

            anchors.verticalCenter: parent.verticalCenter
            value: level.muted ? "MUTE" : level.readout || String(Math.round(level.value * 100)).padStart(3, "0")
            family: Tokens.display
            weight: Tokens.heavy
            pixelSize: 22
            color: level.muted ? Tokens.mute : Tokens.fg
        }
    }
    Row {
        id: segs

        x: 16
        y: 36
        spacing: 2

        Repeater {
            model: level.segments

            Rectangle {
                required property int index
                readonly property int k: Math.round(level.value * level.segments)

                width: Math.max(1, (level.width - 32 - (level.segments - 1) * 2) / level.segments)
                height: 20
                color: index < k ? (level.muted ? Tokens.line3 : index === k - 1 ? Tokens.accent : Tokens.fg) : Tokens.line2
            }
        }
    }
    MouseArea {
        anchors.fill: segs
        anchors.margins: -4
        onPressed: m => level.picked(Math.max(0, Math.min(1, (m.x - 4) / segs.width)))
        onPositionChanged: m => level.picked(Math.max(0, Math.min(1, (m.x - 4) / segs.width)))
        onWheel: w => {
            const delta = w.angleDelta.y !== 0 ? w.angleDelta.y : w.angleDelta.x;
            if (delta === 0)
                return;
            w.accepted = true;
            level.picked(Math.max(0, Math.min(1, level.value + (delta > 0 ? level.wheelStep : -level.wheelStep))));
        }
    }
}
