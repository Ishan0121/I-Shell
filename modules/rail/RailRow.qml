import QtQuick
import "../../config"
import "../../services"
import "../../ui"

// One rail entry. `popout` names the popout it reveals on hover (empty =
// none); selection is an ink fill that slides in from the left, as in a
// game menu. Hover comes from a HoverHandler: a hover-enabled MouseArea
// would lose it to the surface's tracker.
Item {
    id: root

    property string popout: ""
    property bool shown: true
    property bool pinOnClick: true
    property string icon: ""
    property string key: ""
    property string zh: ""
    property string value: ""
    property real indent: 0   // room for content placed before the key
    readonly property alias hovered: hover.hovered
    readonly property Item rail: {
        let p = parent;
        while (p && p.activePopout === undefined)
            p = p.parent;
        return p;
    }
    readonly property bool active: popout !== "" && rail !== null && rail.activePopout === popout
    readonly property bool lit: active || hovered
    readonly property color fg: lit ? Tokens.invFg : Tokens.fg
    readonly property color fgDim: lit ? Tokens.invMute : Tokens.mute
    default property alias content: extra.data

    signal clicked(var mouse)

    function pin(): void {
        if (popout === "" || !rail)
            return;
        ShellState.activeEntry = root;
        rail.itemClicked(popout, mapToItem(rail, 0, height / 2).y);
    }

    visible: shown
    width: parent?.width ?? 0
    height: 46

    Rectangle {
        anchors.fill: parent
        anchors.rightMargin: 1
        color: Tokens.inv
        transform: Scale {
            xScale: root.lit ? 1 : 0
            Behavior on xScale {
                NumberAnimation {
                    duration: Tokens.ms(140)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.ease
                }
            }
        }
    }

    Rectangle {
        visible: root.active
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: 16
        color: Tokens.accent
    }

    Row {
        id: keyRow

        readonly property real leftX: 22 + root.indent
        readonly property real rightLimit: root.width - 22 - (valLbl.visible ? valLbl.width + 12 : 0)

        visible: root.key !== ""
        x: leftX
        width: Math.max(0, rightLimit - leftX)
        anchors.verticalCenter: parent.verticalCenter
        spacing: 12

        Icon {
            id: keyIcon

            anchors.verticalCenter: parent.verticalCenter
            visible: root.icon !== ""
            text: root.icon
            color: root.fg
            font.pixelSize: 18
        }
        Txt {
            readonly property real usedW: (keyIcon.visible ? keyIcon.width + keyRow.spacing : 0) + (zhTxt.visible ? zhTxt.width + keyRow.spacing : 0)

            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, Math.min(implicitWidth, keyRow.width - usedW))
            text: root.key
            color: root.fg
            font.family: Tokens.display
            font.weight: Tokens.bold
            font.pixelSize: 13
            font.letterSpacing: 1.3
            elide: Text.ElideRight
        }
        Txt {
            id: zhTxt

            visible: Tokens.zh && root.zh !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.zh
            color: root.fgDim
            font.family: Tokens.cjk
            font.pixelSize: 10
        }
    }

    Lbl {
        id: valLbl

        visible: root.value !== ""
        anchors.right: parent.right
        anchors.rightMargin: 22
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, Math.max(60, Math.round(root.width * 0.42)))
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignRight
        text: root.value
        color: root.fg
        size: 11
    }

    Item {
        id: extra

        anchors.fill: parent
    }

    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: m => {
            root.clicked(m);
            if (m.button === Qt.LeftButton && root.pinOnClick)
                root.pin();
        }
    }
}
