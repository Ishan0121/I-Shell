import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import "../../config"
import "../../services"
import "../../components"
import "../../ui"

// One notification in I-Shell's lab design language.
// `compact` is the history rendering (no reply field, smaller image).
Item {
    id: root

    required property var entry
    property bool compact: false
    readonly property bool live: entry.notif !== null && entry.notif !== undefined
    readonly property bool critical: entry.urgency === NotificationUrgency.Critical
    readonly property bool replying: replyField.activeFocus
    readonly property bool warning: critical && Theme.lab
    readonly property real progress: compact ? 0 : Notifs.popupProgress(entry.key)
    readonly property int duration: compact ? 0 : Notifs.popupDuration(entry.key)
    readonly property color ink: warning ? Tokens.warnFg : Tokens.fg
    readonly property color inkDim: warning ? Tokens.alpha(Tokens.warnFg, 0.65) : Tokens.mute
    readonly property string iconSrc: Notifs.iconSource(entry)
    readonly property string imgRaw: entry.image ?? ""
    readonly property string imgSrc: imgRaw.startsWith("image://icon/") ? (Quickshell.iconPath(imgRaw.slice(13), true) || "") : imgRaw

    signal dismissed()
    signal swiped()

    implicitHeight: column.implicitHeight + 24

    Component.onDestruction: {
        if (!compact && entry?.key)
            Notifs.setHovered(entry.key, false);
    }

    function timeLabel(t: real, _tick: int): string {
        const d = new Date(t);
        const diff = (Date.now() - t) / 60000;
        if (diff < 1)
            return "now";
        if (diff < 60)
            return Math.floor(diff) + "m";
        if (new Date().toDateString() === d.toDateString())
            return Qt.formatTime(d, "HH:mm");
        return Qt.formatDate(d, "d MMM");
    }

    onReplyingChanged: {
        if (!compact && entry?.key)
            Notifs.setHovered(entry.key, cardHover.hovered || replying);
    }

    HoverHandler {
        id: cardHover

        enabled: !root.compact
        onHoveredChanged: Notifs.setHovered(root.entry.key, hovered || root.replying)
    }

    Rectangle {
        id: bg

        anchors.fill: parent
        color: root.warning ? Tokens.warnBg : root.critical ? Colours.mix(Tokens.surface, Tokens.warn, 0.14) : (root.compact ? Tokens.surface2 : Tokens.surface)
        border.width: 1
        border.color: root.critical ? Tokens.warn : cardHover.hovered ? Tokens.line3 : Tokens.line2

        // Unread marker in compact history list
        Rectangle {
            visible: root.compact && !(root.entry.read ?? true)
            width: 3
            height: parent.height
            color: Tokens.accent
        }

        // Countdown progress bar along top edge for active popups
        Rectangle {
            visible: !root.compact && Config.notifications.showProgress && root.duration > 0
            x: 1
            y: 1
            width: Math.max(0, (parent.width - 2) * root.progress)
            height: 2
            color: root.critical ? Tokens.warn : Tokens.accent
        }

        // Hazard stripes on critical notifications
        Item {
            visible: root.warning
            width: parent.width
            height: 6
            clip: true

            Repeater {
                model: Math.max(0, Math.ceil(root.width / 16) + 2)

                Rectangle {
                    required property int index

                    x: index * 16 - 16
                    y: -6
                    width: 8
                    height: 18
                    color: Tokens.warn
                    rotation: 45
                }
            }
        }

        Corners {
            visible: root.critical || (!root.compact && cardHover.hovered)
            inset: -4
            len: 10
            color: root.critical ? Tokens.warn : Tokens.accent
        }
    }

    MouseArea {
        property real pressX: -1

        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onPressed: m => {
            if (m.button === Qt.LeftButton)
                pressX = m.x;
        }
        onPositionChanged: m => {
            if (pressX >= 0 && !root.compact) {
                const dx = m.x - pressX;
                root.x = Config.notifications.position.endsWith("left") ? Math.min(0, dx) : Math.max(0, dx);
            }
        }
        onReleased: m => {
            if (m.button === Qt.MiddleButton || m.button === Qt.RightButton) {
                root.dismissed();
                pressX = -1;
                return;
            }
            if (!root.compact && Math.abs(root.x) > 80) {
                root.swiped();
                pressX = -1;
                return;
            }
            root.x = 0;
            pressX = -1;
            if (m.button === Qt.LeftButton) {
                Notifs.markRead(root.entry.key);
                if (root.live && root.entry.actions?.some(a => a.id === "default")) {
                    Notifs.invoke(root.entry.key, "default");
                } else {
                    Notifs.focusSenderWindow(root.entry.appName ?? "", root.entry.desktopEntry ?? "");
                    if (!root.compact)
                        root.swiped();
                }
            }
        }
        onCanceled: {
            root.x = 0;
            pressX = -1;
        }
    }

    Behavior on x {
        enabled: !root.compact
        NumberAnimation {
            duration: Tokens.ms(160)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.ease
        }
    }

    ColumnLayout {
        id: column

        x: 12
        y: 12
        width: parent.width - 24
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                visible: root.iconSrc !== ""
                implicitWidth: 22
                implicitHeight: 22
                color: root.warning ? Tokens.warn : Tokens.inv

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 15
                    source: root.iconSrc
                    asynchronous: true
                }
            }

            Lbl {
                Layout.fillWidth: true
                text: (root.entry.appName || "NOTIFICATION").toUpperCase()
                color: root.ink
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Tag {
                visible: root.warning
                text: "CRITICAL"
                accent: true
                color: Tokens.warn
            }

            Lbl {
                text: root.timeLabel(root.entry.time, Notifs.minuteTick)
                color: root.inkDim
                size: 10
            }

            ActionIcon {
                visible: !root.compact && (root.entry.appName ?? "") !== ""
                icon: "notifications_off"
                fg: root.inkDim
                onClicked: {
                    Notifs.addRule(root.entry.appName, "mute", "app");
                    Notifs.hidePopup(root.entry.key);
                }
            }

            ActionIcon {
                icon: "content_copy"
                fg: root.inkDim
                onClicked: Notifs.copy(root.entry)
            }

            ActionIcon {
                icon: "close"
                fg: root.inkDim
                onClicked: root.dismissed()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                id: imageBox

                visible: root.imgSrc !== "" && img.status !== Image.Error
                Layout.alignment: Qt.AlignTop
                implicitWidth: root.compact ? 40 : 54
                implicitHeight: implicitWidth
                color: Tokens.sunk
                border.width: 1
                border.color: Tokens.line2
                clip: true

                Image {
                    id: img

                    anchors.fill: parent
                    source: root.imgSrc.startsWith("/") ? "file://" + root.imgSrc : root.imgSrc
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(112, 112)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                Txt {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: root.entry.summary ?? ""
                    color: root.ink
                    font.family: Tokens.display
                    font.weight: Tokens.bold
                    font.pixelSize: root.compact ? 14 : 16
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }

                Txt {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: root.entry.bodyRich ?? Notifs.sanitizeBody(root.entry.body ?? "")
                    textFormat: Text.StyledText
                    color: root.inkDim
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                    maximumLineCount: root.compact ? 3 : 6
                    linkColor: Tokens.accentText
                    onLinkActivated: link => Launcher.run(["xdg-open", link])
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            visible: root.live && (root.entry.actions ?? []).filter(a => a.id !== "default").length > 0
            spacing: 6

            Repeater {
                model: (root.entry.actions ?? []).filter(a => a.id !== "default")

                Btn {
                    required property var modelData

                    text: modelData.text
                    fg: root.ink
                    line: root.warning ? Tokens.alpha(Tokens.warnFg, 0.5) : Tokens.line3
                    fill: root.warning ? Tokens.warn : Tokens.inv
                    fillFg: root.warning ? Tokens.accentFg : Tokens.invFg
                    onClicked: Notifs.invoke(root.entry.key, modelData.id)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.live && root.entry.hasInlineReply && !root.compact
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                height: 32
                color: Tokens.surface2
                border.width: 1
                border.color: replyField.activeFocus ? Tokens.accent : Tokens.line3

                TextInput {
                    id: replyField

                    renderType: Text.NativeRendering
                    anchors.fill: parent
                    anchors.margins: 8
                    verticalAlignment: TextInput.AlignVCenter
                    color: Tokens.fg
                    font.family: Tokens.mono
                    font.pixelSize: 12
                    onAccepted: {
                        if (text) {
                            Notifs.reply(root.entry.key, text);
                            text = "";
                        }
                    }

                    Lbl {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !replyField.text
                        text: (root.entry.replyPlaceholder || "REPLY...").toUpperCase()
                        color: Tokens.mute
                    }
                }
            }

            Btn {
                icon: "send"
                text: "SEND"
                primary: replyField.text !== ""
                enabled: replyField.text !== ""
                onClicked: {
                    if (replyField.text) {
                        Notifs.reply(root.entry.key, replyField.text);
                        replyField.text = "";
                    }
                }
            }
        }
    }

    component ActionIcon: Rectangle {
        id: ai

        property string icon: ""
        property color fg: Tokens.mute
        signal clicked()

        implicitWidth: 22
        implicitHeight: 22
        color: aiHov.hovered ? Tokens.inv : "transparent"

        Icon {
            anchors.centerIn: parent
            text: ai.icon
            color: aiHov.hovered ? Tokens.invFg : ai.fg
            font.pixelSize: 14
        }

        HoverHandler {
            id: aiHov
        }

        MouseArea {
            anchors.fill: parent
            onClicked: ai.clicked()
        }
    }
}
