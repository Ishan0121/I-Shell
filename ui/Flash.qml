import QtQuick
import "../config"

// CUT: two frames of inversion over the parent, for confirm and refuse
Rectangle {
    id: root

    function cut(frames: int): void {
        visible = true;
        timer.interval = Math.round((frames || 2) * 1000 / 30);
        timer.restart();
    }

    anchors.fill: parent
    color: Tokens.fg
    opacity: 0.88
    visible: false
    z: 1000

    Timer {
        id: timer

        onTriggered: root.visible = false
    }
}
