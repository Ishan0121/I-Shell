import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import "../../config"
import "../../services"
import "../../ui"

// The south station: the active MPRIS player large, with upper-half synced lyrics
// and a wide fixed-header local music library below.
// Space plays / pauses, ←→ seek five seconds.
Item {
    id: root

    property real k: 1
    property real liveThumbW: 0
    property real liveThumbH: 0
    signal closeRequested()
    signal focusRestoreRequested()

    readonly property MprisPlayer player: Players.active
    property real pos: 0
    readonly property real len: player?.length ?? 0
    readonly property int line: Lyrics.indexAt(pos)
    readonly property real sideW: Math.max(liveThumbW > 0 ? liveThumbW + 12 : 0, Math.round(Math.min(380, Math.max(280, width * 0.22))))
    readonly property real side: width - 48 - sideW - 48
    readonly property real rightTopY: liveThumbH > 0 ? 48 + liveThumbH + 46 : 48
    readonly property bool compact: height < 820
    readonly property real topY: compact ? 112 : 150
    readonly property int titlePx: compact ? 34 : 48
    readonly property real art: Math.min(600, Math.max(180, height - topY - (compact ? 334 : 420)))

    // Music library UI state
    property bool songSearchOpen: false
    property string songQuery: ""
    property bool inlineAddOpen: false
    property var menuTrack: null
    property real menuX: 0
    property real menuY: 0

    readonly property var filteredTracks: {
        const tracks = MusicLibrary.browseTracks ?? [];
        const q = songQuery.trim().toLowerCase();
        if (!q)
            return tracks;
        return tracks.filter(t => String(t.name ?? "").toLowerCase().includes(q));
    }

    function mmss(s: real): string {
        s = Math.max(0, Math.floor(s));
        return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
    }

    function seek(t: real): void {
        if (!player?.canSeek)
            return;
        player.position = Math.max(0, Math.min(len - 1, t));
        pos = player.position;
    }

    function openInlineAdd(): void {
        inlineAddOpen = true;
        Qt.callLater(() => inlineAddInput.forceActiveFocus());
    }

    function closeInlineAdd(): void {
        inlineAddInput.text = "";
        inlineAddOpen = false;
        inlineAddInput.focus = false;
        focusRestoreRequested();
    }

    function openSearch(): void {
        songSearchOpen = true;
        Qt.callLater(() => songSearchInput.forceActiveFocus());
    }

    function closeSearch(clearText = true): void {
        if (clearText) {
            songSearchInput.text = "";
            songQuery = "";
        }
        songSearchOpen = false;
        songSearchInput.focus = false;
        focusRestoreRequested();
    }

    function openSongMenu(track, anchorItem: Item): void {
        if (!track || !anchorItem)
            return;
        const pt = anchorItem.mapToItem(root, 0, anchorItem.height + 4);
        const menuW = 224;
        const menuH = 154;
        menuX = Math.max(16, Math.min(root.width - menuW - 16, pt.x + anchorItem.width - menuW));
        menuY = Math.max(16, Math.min(root.height - menuH - 16, pt.y));
        menuTrack = track;
    }

    function closeSongMenu(): void {
        menuTrack = null;
    }

    function key(e): bool {
        if (e.key === Qt.Key_Escape) {
            if (menuTrack !== null) {
                closeSongMenu();
                return true;
            }
            if (songSearchOpen || songQuery !== "") {
                closeSearch(true);
                return true;
            }
            if (inlineAddOpen) {
                closeInlineAdd();
                return true;
            }
            return false;
        }
        if (songSearchInput.activeFocus || inlineAddInput.activeFocus)
            return false;
        if (e.key === Qt.Key_Space) {
            player?.togglePlaying();
            return true;
        }
        if (e.key === Qt.Key_Right) {
            seek(pos + 5);
            return true;
        }
        if (e.key === Qt.Key_Left) {
            seek(pos - 5);
            return true;
        }
        return false;
    }

    opacity: k
    visible: k > 0
    onVisibleChanged: {
        if (!visible) {
            menuTrack = null;
            songSearchInput.text = "";
            songQuery = "";
            songSearchOpen = false;
            inlineAddInput.text = "";
            inlineAddOpen = false;
        }
    }

    // MPRIS reports the position only when asked
    Timer {
        interval: 250
        running: root.visible && (root.player?.isPlaying ?? false)
        repeat: true
        triggeredOnStart: true
        onTriggered: root.pos = root.player?.position ?? 0
    }
    Connections {
        target: root.player

        function onPostTrackChanged(): void {
            root.pos = 0;
        }
    }
    Connections {
        target: MusicLibrary

        function onBrowseDirChanged(): void {
            songSearchInput.text = "";
            root.songQuery = "";
            root.menuTrack = null;
        }

        function onPickerUnavailable(): void {
            root.openInlineAdd();
        }
    }

    // ── header ──
    Item {
        x: 48
        y: 48 - 40 * (1 - root.k)
        width: Math.max(200, root.side - 32)
        height: 44

        Row {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, parent.width - closePlayBtn.width - 16)
            spacing: 12

            Tag {
                id: playTag

                anchors.verticalCenter: parent.verticalCenter
                text: "PLAYER"
            }
            Txt {
                id: playZh

                visible: Tokens.zh
                anchors.verticalCenter: parent.verticalCenter
                text: "播放器"
                color: Tokens.mute
                font.family: Tokens.cjk
                font.pixelSize: 11
            }
            Lbl {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, parent.width - playTag.width - (playZh.visible ? playZh.width + 24 : 12))
                elide: Text.ElideRight
                text: root.player ? `${root.player.identity.toUpperCase()} · MPRIS` : "NO PLAYER"
            }
        }
        Btn {
            id: closePlayBtn

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "ESC · CLOSE"
            icon: "close"
            onClicked: root.closeRequested()
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Tokens.line3

            Rectangle {
                y: -1
                width: Math.min(320, parent.width)
                height: 3
                color: Tokens.fg
            }
        }
    }

    // ── the record ──
    Column {
        x: 96
        y: root.topY + 60 * (1 - root.k)
        width: root.art
        spacing: 0

        Item {
            width: root.art
            height: root.art

            Rectangle {
                anchors.fill: parent
                color: Tokens.inv
                clip: true

                // no cover: the title set large and cropped instead
                Txt {
                    visible: cover.status !== Image.Ready
                    x: 24
                    y: -root.art * 0.08
                    text: (root.player?.trackTitle ?? "").toUpperCase().split(/\s+/).join("\n")
                    color: Tokens.invFg
                    font.family: Tokens.display
                    font.weight: Tokens.heavy
                    font.pixelSize: root.art * 0.3
                    lineHeight: 0.82
                    elide: Text.ElideNone
                }
                Rectangle {
                    visible: cover.status !== Image.Ready
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 14
                    color: Tokens.accent
                }
                Image {
                    id: cover

                    anchors.fill: parent
                    source: Lyrics.customCover !== "" ? Lyrics.customCover : (root.player?.trackArtUrl ?? "")
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(root.art * 2, root.art * 2)
                }

                // Cover & Lyrics quick-fetch actions
                Row {
                    visible: root.player !== null
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 8
                    spacing: 6

                    Rectangle {
                        height: 24
                        width: covBtnRow.implicitWidth + 14
                        color: covHov.hovered ? Tokens.inv : Tokens.alpha(Tokens.bg, 0.86)
                        border.width: 1
                        border.color: covHov.hovered ? Tokens.accent : Tokens.line3

                        Row {
                            id: covBtnRow

                            anchors.centerIn: parent
                            spacing: 5

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Lyrics.coverSearching ? "sync" : "image_search"
                                font.pixelSize: 13
                                color: covHov.hovered ? Tokens.invFg : Tokens.fg
                            }
                            Lbl {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Lyrics.coverSearching ? "…" : "COVER"
                                color: covHov.hovered ? Tokens.invFg : Tokens.fg
                                size: 9
                            }
                        }

                        HoverHandler { id: covHov }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Lyrics.findCover()
                        }
                    }

                    Rectangle {
                        height: 24
                        width: lyrBtnRow.implicitWidth + 14
                        color: lyrHov.hovered ? Tokens.inv : Tokens.alpha(Tokens.bg, 0.86)
                        border.width: 1
                        border.color: lyrHov.hovered ? Tokens.accent : Tokens.line3

                        Row {
                            id: lyrBtnRow

                            anchors.centerIn: parent
                            spacing: 5

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "lyrics"
                                font.pixelSize: 13
                                color: lyrHov.hovered ? Tokens.invFg : Tokens.fg
                            }
                            Lbl {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Lyrics.state === "loading" ? "…" : "LYRICS"
                                color: lyrHov.hovered ? Tokens.invFg : Tokens.fg
                                size: 9
                            }
                        }

                        HoverHandler { id: lyrHov }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Lyrics.findStrict()
                        }
                    }
                }
            }
            Corners {
                inset: -10
                len: 20
            }
            Lbl {
                y: -28
                text: Tokens.bi("COVER", "封面")
            }
        }

        Lbl {
            topPadding: root.compact ? 16 : 26
            text: `${(root.player?.trackAlbum ?? "").toUpperCase()}`
            width: parent.width
            elide: Text.ElideRight
        }
        Item {
            id: titleMarquee

            readonly property real gap: Math.max(80, Math.round(width * 0.5))
            readonly property bool overflows: titleText.implicitWidth > width + 2
            readonly property real span: titleText.implicitWidth + gap

            width: parent.width
            height: titleText.implicitHeight + (root.compact ? 6 : 10)
            clip: true

            Item {
                id: marqueeBox

                property real offset: 0

                y: root.compact ? 6 : 10
                width: parent.width
                height: titleText.implicitHeight

                Txt {
                    id: titleText

                    x: titleMarquee.overflows ? -marqueeBox.offset : 0
                    text: root.player?.trackTitle ?? "Nothing playing"
                    font.family: Tokens.display
                    font.weight: Tokens.heavy
                    font.pixelSize: root.titlePx
                    onTextChanged: marqueeBox.offset = 0
                }

                Txt {
                    visible: titleMarquee.overflows
                    x: titleText.x + titleMarquee.span
                    text: titleText.text
                    font: titleText.font
                    color: titleText.color
                }

                SequentialAnimation on offset {
                    running: titleMarquee.overflows && root.visible
                    loops: Animation.Infinite

                    PauseAnimation { duration: 1200 }
                    NumberAnimation {
                        from: 0
                        to: titleMarquee.span
                        duration: Math.max(2200, Math.round(titleMarquee.span * 18))
                        easing.type: Easing.Linear
                    }
                    PropertyAction {
                        target: marqueeBox
                        property: "offset"
                        value: 0
                    }
                }
            }
        }
        Txt {
            topPadding: root.compact ? 4 : 8
            width: parent.width
            elide: Text.ElideRight
            text: root.player?.trackArtist ?? ""
            color: Tokens.fg2
            font.pixelSize: root.compact ? 18 : 22
        }

        // a ruler, then the position
        Item {
            width: parent.width
            height: root.compact ? 54 : 70

            Repeater {
                model: root.len > 0 ? Math.floor(root.len / 10) + 1 : 0

                Rectangle {
                    required property int index
                    readonly property bool major: index % 6 === 0

                    x: index * 10 / root.len * parent.width
                    y: 30 + (major ? 0 : 6)
                    width: 1
                    height: major ? 12 : 6
                    color: Tokens.line3

                    Lbl {
                        visible: parent.major
                        x: 4
                        y: -14
                        text: root.mmss(parent.index * 10)
                        size: 9
                    }
                }
            }
            Rectangle {
                id: bar

                y: 46
                width: parent.width
                height: 6
                color: Tokens.line2

                Rectangle {
                    width: parent.width * (root.len > 0 ? root.pos / root.len : 0)
                    height: parent.height
                    color: Tokens.fg
                }
                Rectangle {
                    x: parent.width * (root.len > 0 ? root.pos / root.len : 0) - 2
                    y: -7
                    width: 4
                    height: 20
                    color: Tokens.accent
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -10
                    onPressed: m => root.seek(Math.max(0, Math.min(1, (m.x + anchors.margins) / bar.width)) * root.len)
                    onPositionChanged: m => {
                        if (pressed)
                            root.seek(Math.max(0, Math.min(1, (m.x + anchors.margins) / bar.width)) * root.len);
                    }
                }
            }
        }
        Item {
            width: parent.width
            height: 30

            Roll {
                value: root.mmss(root.pos).padStart(5, "0")
                family: Tokens.mono
                weight: Font.DemiBold
                pixelSize: 16
            }
            Lbl {
                anchors.centerIn: parent
                text: `${(root.player?.identity ?? "").toUpperCase()} · ${(Audio.sink?.description ?? "").toUpperCase()}`
                width: Math.min(implicitWidth, parent.width - 200)
                elide: Text.ElideRight
            }
            Roll {
                anchors.right: parent.right
                value: "-" + root.mmss(root.len - root.pos).padStart(5, "0")
                family: Tokens.mono
                weight: Font.DemiBold
                pixelSize: 16
            }
        }

        Row {
            topPadding: root.compact ? 12 : 20
            spacing: 10

            Ctl {
                icon: "shuffle"
                on: root.player?.shuffle ?? false
                enabled: root.player?.shuffleSupported ?? false
                onClicked: root.player.shuffle = !root.player.shuffle
            }
            Ctl {
                icon: "skip_previous"
                enabled: root.player?.canGoPrevious ?? false
                onClicked: root.player.previous()
            }
            Ctl {
                icon: root.player?.isPlaying ? "pause" : "play_arrow"
                big: true
                enabled: root.player?.canTogglePlaying ?? false
                onClicked: root.player.togglePlaying()
            }
            Ctl {
                icon: "skip_next"
                enabled: root.player?.canGoNext ?? false
                onClicked: root.player.next()
            }
            Ctl {
                icon: root.player?.loopState === MprisLoopState.Track ? "repeat_one" : "repeat"
                on: (root.player?.loopState ?? MprisLoopState.None) !== MprisLoopState.None
                enabled: root.player?.loopSupported ?? false
                onClicked: root.player.loopState = root.player.loopState === MprisLoopState.None ? MprisLoopState.Playlist : root.player.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
            }
        }
    }

    // ── center column: upper-half lyrics + wide fixed-header music library ──
    Item {
        id: centerCol

        readonly property bool hasLyricsBody: Lyrics.state === "synced" || Lyrics.state === "plain" || Lyrics.state === "loading"
        readonly property real lyricsH: hasLyricsBody ? Math.round(height * 0.38) : 76

        x: 96 + root.art + 72
        y: root.topY
        width: Math.max(260, root.side + 24 - x)
        height: Math.max(240, root.height - y - 48)
        opacity: root.k

        // ── upper lyrics ──
        Item {
            id: lyr

            width: parent.width
            height: centerCol.lyricsH

            Item {
                width: parent.width
                height: 36

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Lbl {
                        strong: true
                        text: "LYRICS"
                    }
                    Txt {
                        visible: Tokens.zh
                        y: -1
                        text: "歌詞"
                        color: Tokens.mute
                        font.family: Tokens.cjk
                        font.pixelSize: 11
                    }
                    Lbl {
                        text: ({ loading: "LRCLIB · SEARCHING", synced: `LRCLIB · SYNCED · ${Lyrics.lines.length} LINES`, plain: "LRCLIB · UNSYNCED", none: "LRCLIB · NOT FOUND", off: "LYRICS OFF · PLAYER.LYRICS", idle: "" })[Lyrics.state] ?? ""
                    }
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tokens.line2
                }
            }

            // Compact status strip when no lyrics are available
            Rectangle {
                visible: !centerCol.hasLyricsBody
                y: 42
                width: parent.width
                height: 34
                color: "transparent"
                border.width: 1
                border.color: Tokens.line2

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 12
                    width: parent.width - 24
                    spacing: 10

                    Lbl {
                        anchors.verticalCenter: parent.verticalCenter
                        strong: true
                        text: !root.player ? "NO PLAYER" : Lyrics.state === "off" ? "LYRICS ARE OFF" : "NO SYNCED LYRICS"
                    }
                    Txt {
                        readonly property bool off: Lyrics.state === "off"

                        visible: off || Tokens.zh
                        anchors.verticalCenter: parent.verticalCenter
                        text: off ? "config.json · player.lyrics" : "LRCLIB 查無此曲的同步歌詞"
                        color: Tokens.mute
                        font.family: off ? Tokens.mono : Tokens.cjk
                        font.pixelSize: 11
                    }
                }
            }

            // Active / loading lyrics viewport
            Item {
                id: view

                visible: centerCol.hasLyricsBody
                y: 44
                width: parent.width
                height: Math.max(0, parent.height - y)
                clip: true

                Column {
                    id: lines

                    visible: Lyrics.state === "synced"
                    x: 24
                    width: Math.max(0, view.width - 48)
                    // count is read so the rows built after the lyrics arrive re-run this
                    y: {
                        repeater.count;
                        const it = repeater.itemAt(Math.max(0, root.line));
                        return it ? view.height * 0.42 - it.y - it.height / 2 : 0;
                    }

                    Behavior on y {
                        NumberAnimation {
                            duration: Tokens.ms(460)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.ease
                        }
                    }

                    Repeater {
                        id: repeater

                        model: Lyrics.state === "synced" ? Lyrics.lines : []

                        Item {
                            id: row

                            required property var modelData
                            required property int index
                            readonly property bool cur: index === root.line
                            readonly property real end: Lyrics.lines[index + 1]?.t ?? root.len
                            readonly property real fill: cur ? Math.max(0, Math.min(1, (root.pos - modelData.t) / Math.max(1, (end - modelData.t) * 0.86))) : (index < root.line ? 1 : 0)

                            width: lines.width
                            height: base.implicitHeight + 18
                            opacity: cur ? 1 : Math.max(0.16, 1 - Math.abs(index - root.line) * 0.18)
                            transformOrigin: Item.Left
                            scale: cur ? 1.18 : 1

                            Behavior on scale {
                                NumberAnimation {
                                    duration: Tokens.ms(260)
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Tokens.ease
                                }
                            }

                            Rectangle {
                                visible: row.cur
                                x: -16
                                y: 11
                                width: 5
                                height: 20
                                color: Tokens.accent
                            }
                            // distance-field text: the current line is scaled up and
                            // must stay sharp, which native (bitmap) glyphs do not
                            Txt {
                                id: base

                                property var pending: []
                                property var spans: []   // the laid-out lines: { y, w, h }

                                y: 9
                                width: row.width / 1.18
                                text: row.modelData.text || "♪"
                                color: Tokens.mute
                                renderType: Text.QtRendering
                                font.family: Tokens.display
                                font.weight: Tokens.bold
                                font.pixelSize: root.compact ? 16 : 20
                                wrapMode: Text.Wrap
                                onLineLaidOut: line => {
                                    if (line.number === 0)
                                        pending = [];
                                    pending.push({ y: line.y, w: line.implicitWidth, h: line.height });
                                    if (line.isLast)
                                        spans = pending;
                                }
                            }
                            // the sung part, one wrapped line after the other: each
                            // line's strip fills only once the line above is done
                            Repeater {
                                model: row.cur ? base.spans : []

                                Item {
                                    id: strip

                                    required property var modelData
                                    required property int index
                                    readonly property real before: base.spans.slice(0, index).reduce((a, s) => a + s.w, 0)
                                    readonly property real total: base.spans.reduce((a, s) => a + s.w, 0)

                                    x: base.x
                                    y: base.y + modelData.y
                                    width: Math.max(0, Math.min(modelData.w, row.fill * total - before))
                                    height: modelData.h
                                    clip: true

                                    Txt {
                                        y: -strip.modelData.y
                                        width: base.width
                                        text: base.text
                                        color: Tokens.fg
                                        renderType: Text.QtRendering
                                        font: base.font
                                        wrapMode: Text.Wrap
                                    }
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.seek(row.modelData.t + 0.01)
                            }
                        }
                    }
                }

                Flickable {
                    visible: Lyrics.state === "plain"
                    anchors.fill: parent
                    contentWidth: width
                    contentHeight: plainLyricsTxt.implicitHeight + 24
                    clip: true
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds

                    Txt {
                        id: plainLyricsTxt

                        x: 24
                        width: Math.max(0, parent.width - 48)
                        text: Lyrics.plain
                        color: Tokens.fg2
                        font.pixelSize: 15
                        wrapMode: Text.Wrap
                        lineHeight: 1.35
                    }
                }

                Lbl {
                    visible: Lyrics.state === "loading"
                    anchors.centerIn: parent
                    text: "SEARCHING LRCLIB..."
                    color: Tokens.mute
                }
            }
        }

        // ── lower music library (fixed header/controls + scrolling song list) ──
        Item {
            id: lib

            y: centerCol.lyricsH + 16
            width: parent.width
            height: Math.max(120, centerCol.height - y)

            ColumnLayout {
                anchors.fill: parent
                spacing: 8

                // Fixed library section header
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            strong: true
                            text: Tokens.bi("MUSIC LIBRARY", "音樂資料夾")
                        }
                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            text: `${MusicLibrary.dirs.length} ${MusicLibrary.dirs.length === 1 ? "FOLDER" : "FOLDERS"}`
                            color: Tokens.mute
                            size: 9
                        }
                    }

                    Lbl {
                        visible: MusicLibrary.upNextQueue.length > 0
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: `UP NEXT · ${MusicLibrary.upNextQueue.length}`
                        color: Tokens.accent
                        size: 9
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Tokens.line2
                    }
                }

                // On-demand inline path fallback (hidden by default; shown on pickerUnavailable or Shift+Click)
                RowLayout {
                    visible: root.inlineAddOpen
                    Layout.fillWidth: true
                    Layout.minimumHeight: 34
                    Layout.preferredHeight: 34
                    Layout.maximumHeight: 34
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: Tokens.surface2
                        border.width: 1
                        border.color: inlineAddInput.activeFocus ? Tokens.accent : Tokens.line2

                        TextInput {
                            id: inlineAddInput

                            anchors.fill: parent
                            anchors.margins: 7
                            verticalAlignment: TextInput.AlignVCenter
                            color: Tokens.fg
                            font.family: Tokens.mono
                            font.pixelSize: 11
                            onAccepted: {
                                if (text.trim() !== "") {
                                    MusicLibrary.addDir(text);
                                    root.closeInlineAdd();
                                }
                            }
                            Keys.onEscapePressed: e => {
                                root.closeInlineAdd();
                                e.accepted = true;
                            }

                            Lbl {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: !inlineAddInput.text
                                text: "FOLDER PATH (E.G. ~/Music) + ENTER"
                                color: Tokens.mute
                                size: 9
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 54
                        Layout.fillHeight: true
                        color: inlineAddHov.hovered ? Tokens.inv : Tokens.surface2
                        border.width: 1
                        border.color: Tokens.line2

                        Lbl {
                            anchors.centerIn: parent
                            text: "ADD"
                            color: inlineAddHov.hovered ? Tokens.invFg : Tokens.fg
                            size: 9
                        }
                        HoverHandler { id: inlineAddHov }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (inlineAddInput.text.trim() !== "") {
                                    MusicLibrary.addDir(inlineAddInput.text);
                                    root.closeInlineAdd();
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 68
                        Layout.fillHeight: true
                        color: inlineCancelHov.hovered ? Tokens.inv : "transparent"
                        border.width: 1
                        border.color: Tokens.line2

                        Lbl {
                            anchors.centerIn: parent
                            text: "CANCEL"
                            color: inlineCancelHov.hovered ? Tokens.invFg : Tokens.mute
                            size: 9
                        }
                        HoverHandler { id: inlineCancelHov }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.closeInlineAdd()
                        }
                    }
                }

                // Empty folder state when no music folders exist
                Rectangle {
                    visible: MusicLibrary.dirs.length === 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 66
                    color: Tokens.surface2
                    border.width: 1
                    border.color: Tokens.line2

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 12

                        Icon {
                            text: "library_music"
                            font.pixelSize: 22
                            color: Tokens.mute
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 2

                            Lbl {
                                width: parent.width
                                strong: true
                                text: "NO MUSIC FOLDERS ADDED YET"
                                size: 10
                            }
                            Lbl {
                                width: parent.width
                                text: "ADD A LOCAL FOLDER TO BROWSE AND PLAY TRACKS"
                                color: Tokens.mute
                                size: 9
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: emptyAddRow.implicitWidth + 20
                            Layout.preferredHeight: 30
                            color: emptyAddHov.hovered ? Tokens.accent : Tokens.inv

                            Row {
                                id: emptyAddRow

                                anchors.centerIn: parent
                                spacing: 6

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "create_new_folder"
                                    font.pixelSize: 15
                                    color: emptyAddHov.hovered ? Tokens.accentFg : Tokens.invFg
                                }
                                Lbl {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "+ ADD FOLDER"
                                    color: emptyAddHov.hovered ? Tokens.accentFg : Tokens.invFg
                                    font.weight: Font.DemiBold
                                    size: 9
                                }
                            }

                            HoverHandler { id: emptyAddHov }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: m => {
                                    if (m.modifiers & Qt.ShiftModifier)
                                        root.openInlineAdd();
                                    else
                                        MusicLibrary.pickDir();
                                }
                            }
                        }
                    }
                }

                // Single-row fixed-height horizontal Folder Strip
                ListView {
                    id: folderStrip

                    visible: MusicLibrary.dirs.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 66
                    orientation: ListView.Horizontal
                    spacing: 8
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: MusicLibrary.dirs

                    delegate: Rectangle {
                        id: albumCard

                        required property string modelData
                        readonly property string folderName: modelData.split("/").filter(Boolean).pop() || modelData
                        readonly property int tracks: MusicLibrary.trackCounts[modelData] ?? 0
                        readonly property bool isCur: MusicLibrary.activeDir === modelData
                        readonly property bool isBrowsing: MusicLibrary.browseRoot === modelData

                        width: Math.min(280, Math.max(228, Math.floor((folderStrip.width - 8) / 2)))
                        height: 66
                        color: Tokens.surface2
                        border.width: 1
                        border.color: isCur ? Tokens.accent : isBrowsing ? Tokens.fg : Tokens.line2

                        Column {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 6

                            // Top row: album icon + folder name/count + show-folder + add-folder + remove
                            Item {
                                width: parent.width
                                height: 24

                                Rectangle {
                                    id: albThumb

                                    width: 24
                                    height: 24
                                    color: albumCard.isCur ? Tokens.accent : Tokens.surface
                                    border.width: 1
                                    border.color: Tokens.line2

                                    Icon {
                                        anchors.centerIn: parent
                                        text: "album"
                                        font.pixelSize: 15
                                        color: albumCard.isCur ? Tokens.accentFg : Tokens.fg
                                    }
                                }

                                Column {
                                    x: 32
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(0, parent.width - 32 - cardActions.width - 6)
                                    spacing: 0

                                    Txt {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: albumCard.folderName.toUpperCase()
                                        color: Tokens.fg
                                        font.family: Tokens.display
                                        font.weight: Tokens.bold
                                        font.pixelSize: 12
                                    }
                                    Lbl {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: `${albumCard.tracks} TRACKS`
                                        color: Tokens.mute
                                        size: 8
                                    }
                                }

                                Row {
                                    id: cardActions

                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2

                                    // Show Folder button
                                    Rectangle {
                                        width: 22
                                        height: 22
                                        color: albumCard.isBrowsing ? Tokens.inv : brHov.hovered ? Tokens.surface : "transparent"

                                        Icon {
                                            anchors.centerIn: parent
                                            text: albumCard.isBrowsing ? "expand_less" : "folder_open"
                                            font.pixelSize: 14
                                            color: albumCard.isBrowsing ? Tokens.invFg : brHov.hovered ? Tokens.fg : Tokens.fg2
                                        }
                                        HoverHandler { id: brHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: MusicLibrary.openFolder(albumCard.modelData)
                                        }
                                    }

                                    // Add Folder button right beside Show Folder button
                                    Rectangle {
                                        width: 22
                                        height: 22
                                        color: addFolderHov.hovered ? Tokens.inv : "transparent"

                                        Icon {
                                            anchors.centerIn: parent
                                            text: "create_new_folder"
                                            font.pixelSize: 14
                                            color: addFolderHov.hovered ? Tokens.invFg : Tokens.fg2
                                        }
                                        HoverHandler { id: addFolderHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: m => {
                                                if (m.modifiers & Qt.ShiftModifier)
                                                    root.openInlineAdd();
                                                else
                                                    MusicLibrary.pickDir();
                                            }
                                        }
                                    }

                                    // Remove Folder button
                                    Rectangle {
                                        width: 22
                                        height: 22
                                        color: rmHov.hovered ? Tokens.warn : "transparent"

                                        Icon {
                                            anchors.centerIn: parent
                                            text: "close"
                                            font.pixelSize: 13
                                            color: rmHov.hovered ? Tokens.warnFg : Tokens.mute
                                        }
                                        HoverHandler { id: rmHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: MusicLibrary.removeDir(albumCard.modelData)
                                        }
                                    }
                                }
                            }

                            // Bottom row: PLAY / SHUFFLE / LOOP
                            Row {
                                width: parent.width
                                spacing: 4

                                Repeater {
                                    model: [
                                        { icon: "play_arrow", label: "PLAY", shuf: false, loop: false },
                                        { icon: "shuffle", label: "SHUFFLE", shuf: true, loop: false },
                                        { icon: "repeat", label: "LOOP", shuf: false, loop: true }
                                    ]

                                    Rectangle {
                                        id: albBtn

                                        required property var modelData
                                        width: Math.floor((parent.width - 8) / 3)
                                        height: 20
                                        color: abHov.hovered ? Tokens.inv : Tokens.surface
                                        border.width: 1
                                        border.color: abHov.hovered ? Tokens.accent : Tokens.line2

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 3

                                            Icon {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: albBtn.modelData.icon
                                                font.pixelSize: 12
                                                color: abHov.hovered ? Tokens.invFg : Tokens.fg
                                            }
                                            Lbl {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: albBtn.modelData.label
                                                color: abHov.hovered ? Tokens.invFg : Tokens.fg
                                                size: 8
                                            }
                                        }

                                        HoverHandler { id: abHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: MusicLibrary.playDir(albumCard.modelData, albBtn.modelData.shuf, albBtn.modelData.loop)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Prompt when folders exist but none is currently expanded
                Rectangle {
                    visible: MusicLibrary.dirs.length > 0 && MusicLibrary.browseDir === ""
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: Tokens.surface
                    border.width: 1
                    border.color: Tokens.line2

                    Row {
                        anchors.centerIn: parent
                        spacing: 8

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "folder_open"
                            font.pixelSize: 16
                            color: Tokens.mute
                        }
                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "SELECT A FOLDER'S OPEN ICON ABOVE TO BROWSE & SEARCH TRACKS"
                            color: Tokens.mute
                            size: 9
                        }
                    }
                }

                // Folder browser: fixed header + search + bounded subfolders + scrolling song ListView
                Rectangle {
                    visible: MusicLibrary.browseDir !== ""
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: Tokens.surface
                    border.width: 1
                    border.color: Tokens.line2

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        // Fixed Header: Back / Folder name / Search toggle / Play current folder
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26

                            Row {
                                anchors.left: parent.left
                                anchors.right: hdrBtns.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Rectangle {
                                    id: upBtn

                                    visible: MusicLibrary.browseDir !== MusicLibrary.browseRoot
                                    width: 24
                                    height: 22
                                    color: upHov.hovered ? Tokens.inv : Tokens.surface2
                                    border.width: 1
                                    border.color: Tokens.line2

                                    Icon {
                                        anchors.centerIn: parent
                                        text: "arrow_upward"
                                        font.pixelSize: 13
                                        color: upHov.hovered ? Tokens.invFg : Tokens.fg
                                    }
                                    HoverHandler { id: upHov }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: MusicLibrary.goUp()
                                    }
                                }

                                Lbl {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(0, parent.width - (upBtn.visible ? 30 : 0))
                                    elide: Text.ElideMiddle
                                    text: {
                                        const cur = MusicLibrary.browseDir;
                                        const rt = MusicLibrary.browseRoot;
                                        if (!cur)
                                            return "";
                                        const rName = rt.split("/").filter(Boolean).pop() || rt;
                                        if (cur === rt)
                                            return rName.toUpperCase();
                                        const rel = cur.startsWith(rt) ? cur.slice(rt.length).replace(/^\/+/, "") : (cur.split("/").filter(Boolean).pop() || cur);
                                        return `${rName} / ${rel}`.toUpperCase();
                                    }
                                    color: Tokens.accent
                                    size: 10
                                }
                            }

                            Row {
                                id: hdrBtns

                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                // Search toggle button
                                Rectangle {
                                    readonly property bool active: root.songSearchOpen || root.songQuery !== ""

                                    width: 26
                                    height: 22
                                    color: active ? Tokens.inv : srchBtnHov.hovered ? Tokens.surface2 : "transparent"
                                    border.width: 1
                                    border.color: active ? Tokens.accent : Tokens.line2

                                    Icon {
                                        anchors.centerIn: parent
                                        text: "search"
                                        font.pixelSize: 14
                                        color: parent.active ? Tokens.invFg : Tokens.fg
                                    }
                                    HoverHandler { id: srchBtnHov }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            if (root.songSearchOpen || root.songQuery !== "")
                                                root.closeSearch(true);
                                            else
                                                root.openSearch();
                                        }
                                    }
                                }

                                // Play current folder button
                                Rectangle {
                                    width: 56
                                    height: 22
                                    color: pCurHov.hovered ? Tokens.inv : Tokens.surface2
                                    border.width: 1
                                    border.color: Tokens.line2

                                    Lbl {
                                        anchors.centerIn: parent
                                        text: "PLAY"
                                        color: pCurHov.hovered ? Tokens.invFg : Tokens.fg
                                        size: 9
                                    }
                                    HoverHandler { id: pCurHov }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: MusicLibrary.playDir(MusicLibrary.browseDir, false, false)
                                    }
                                }
                            }
                        }

                        // Fixed Expandable Compact Search Bar
                        RowLayout {
                            visible: root.songSearchOpen || root.songQuery !== ""
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                color: Tokens.surface2
                                border.width: 1
                                border.color: songSearchInput.activeFocus ? Tokens.accent : Tokens.line2

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 6
                                    spacing: 6

                                    Icon {
                                        text: "search"
                                        font.pixelSize: 14
                                        color: songSearchInput.activeFocus ? Tokens.accent : Tokens.mute
                                    }

                                    TextInput {
                                        id: songSearchInput

                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: Tokens.fg
                                        font.family: Tokens.mono
                                        font.pixelSize: 11
                                        onTextChanged: root.songQuery = text
                                        Keys.onEscapePressed: e => {
                                            root.closeSearch(true);
                                            e.accepted = true;
                                        }

                                        Lbl {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            visible: !songSearchInput.text
                                            text: "SEARCH SONGS..."
                                            color: Tokens.mute
                                            size: 9
                                        }
                                    }

                                    Lbl {
                                        text: `${root.filteredTracks.length} / ${MusicLibrary.browseTracks.length}`
                                        color: Tokens.mute
                                        size: 9
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 18
                                        Layout.preferredHeight: 18
                                        color: clrSrchHov.hovered ? Tokens.inv : "transparent"

                                        Icon {
                                            anchors.centerIn: parent
                                            text: "close"
                                            font.pixelSize: 12
                                            color: clrSrchHov.hovered ? Tokens.invFg : Tokens.mute
                                        }
                                        HoverHandler { id: clrSrchHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: {
                                                if (songSearchInput.text !== "") {
                                                    songSearchInput.text = "";
                                                    songSearchInput.forceActiveFocus();
                                                } else {
                                                    root.closeSearch(true);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Tokens.line
                        }

                        // Fixed height-bounded Subfolder Strip (0px when empty, <= 68px when present)
                        Flickable {
                            visible: MusicLibrary.browseSubfolders.length > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(68, Math.max(26, subFlow.implicitHeight))
                            clip: true
                            contentWidth: width
                            contentHeight: subFlow.implicitHeight
                            boundsBehavior: Flickable.StopAtBounds

                            Flow {
                                id: subFlow

                                width: parent.width
                                spacing: 6

                                Repeater {
                                    model: MusicLibrary.browseSubfolders

                                    Rectangle {
                                        id: subChip

                                        required property var modelData
                                        width: Math.min(parent.width, subChipRow.implicitWidth + 16)
                                        height: 26
                                        color: subHov.hovered ? Tokens.inv : Tokens.surface2
                                        border.width: 1
                                        border.color: Tokens.line2

                                        Row {
                                            id: subChipRow

                                            anchors.centerIn: parent
                                            spacing: 5

                                            Icon {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "folder"
                                                font.pixelSize: 13
                                                color: subHov.hovered ? Tokens.invFg : Tokens.accent
                                            }
                                            Txt {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: Math.min(180, implicitWidth)
                                                elide: Text.ElideRight
                                                text: subChip.modelData.name
                                                color: subHov.hovered ? Tokens.invFg : Tokens.fg
                                                font.family: Tokens.body
                                                font.pixelSize: 11
                                            }
                                        }

                                        HoverHandler { id: subHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: MusicLibrary.openFolder(subChip.modelData.path, MusicLibrary.browseRoot)
                                        }
                                    }
                                }
                            }
                        }

                        // Scrolling Song List (only this area scrolls)
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            ListView {
                                id: songListView

                                anchors.fill: parent
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                model: root.filteredTracks
                                onContentYChanged: {
                                    if (root.menuTrack !== null)
                                        root.closeSongMenu();
                                }

                                delegate: Rectangle {
                                    id: trkRow

                                    required property var modelData
                                    readonly property bool playing: MusicLibrary.activeTrack === modelData.path
                                    readonly property bool excluded: MusicLibrary.isExcluded(modelData.path)
                                    readonly property bool menuOpen: root.menuTrack?.path === modelData.path
                                    readonly property bool hasScroll: songListView.contentHeight > songListView.height

                                    width: Math.max(0, songListView.width - (hasScroll ? 8 : 0))
                                    height: 34
                                    color: playing ? Tokens.inv : (trkHov.hovered || menuOpen) ? Tokens.surface2 : "transparent"

                                    Row {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 8
                                        anchors.right: rightTrackMeta.left
                                        anchors.rightMargin: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 8
                                        opacity: trkRow.excluded && !trkRow.playing ? 0.48 : 1.0

                                        Icon {
                                            id: trkIcon

                                            anchors.verticalCenter: parent.verticalCenter
                                            text: trkRow.playing ? "graphic_eq" : "music_note"
                                            font.pixelSize: 15
                                            color: trkRow.playing ? Tokens.accent : Tokens.mute
                                        }

                                        Txt {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: Math.max(0, parent.width - trkIcon.width - 8)
                                            elide: Text.ElideRight
                                            text: trkRow.modelData.name
                                            color: trkRow.playing ? Tokens.invFg : Tokens.fg
                                            font.family: Tokens.body
                                            font.pixelSize: 12
                                        }
                                    }

                                    Row {
                                        id: rightTrackMeta

                                        anchors.right: parent.right
                                        anchors.rightMargin: 4
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6
                                        z: 2

                                        Rectangle {
                                            visible: trkRow.excluded
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: exclBadgeLbl.implicitWidth + 10
                                            height: 18
                                            color: "transparent"
                                            border.width: 1
                                            border.color: trkRow.playing ? Tokens.invMute : Tokens.line2

                                            Lbl {
                                                id: exclBadgeLbl

                                                anchors.centerIn: parent
                                                text: "EXCLUDED"
                                                color: trkRow.playing ? Tokens.invMute : Tokens.mute
                                                size: 8
                                            }
                                        }

                                        Rectangle {
                                            id: moreBtn

                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 28
                                            height: 26
                                            color: trkRow.menuOpen ? Tokens.accent : moreHov.hovered ? (trkRow.playing ? Tokens.accent : Tokens.inv) : "transparent"

                                            Icon {
                                                anchors.centerIn: parent
                                                text: "more_vert"
                                                font.pixelSize: 16
                                                color: trkRow.menuOpen ? Tokens.accentFg : moreHov.hovered ? (trkRow.playing ? Tokens.accentFg : Tokens.invFg) : trkRow.playing ? Tokens.invFg : Tokens.fg2
                                            }
                                            HoverHandler { id: moreHov }
                                            MouseArea {
                                                anchors.fill: parent
                                                onClicked: {
                                                    if (root.menuTrack?.path === trkRow.modelData.path)
                                                        root.closeSongMenu();
                                                    else
                                                        root.openSongMenu(trkRow.modelData, moreBtn);
                                                }
                                            }
                                        }
                                    }

                                    HoverHandler { id: trkHov }
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.rightMargin: 36
                                        onClicked: MusicLibrary.playTrack(trkRow.modelData.path)
                                    }
                                }
                            }

                            // Slim vertical scrollbar indicator
                            Rectangle {
                                visible: songListView.contentHeight > songListView.height && songListView.height > 0
                                anchors.right: parent.right
                                y: songListView.contentHeight > 0 ? Math.max(0, Math.min(parent.height - height, (songListView.contentY / songListView.contentHeight) * parent.height)) : 0
                                width: 3
                                height: songListView.contentHeight > 0 ? Math.max(24, (songListView.height / songListView.contentHeight) * parent.height) : 0
                                color: Tokens.line3
                            }

                            Lbl {
                                visible: songListView.count === 0
                                anchors.centerIn: parent
                                text: root.songQuery.trim() !== "" && MusicLibrary.browseTracks.length > 0 ? "NO TRACKS MATCH FILTER" : MusicLibrary.browseSubfolders.length === 0 ? "EMPTY FOLDER" : "NO TRACKS IN THIS FOLDER"
                                color: Tokens.mute
                                size: 9
                            }
                        }
                    }
                }
            }
        }
    }

    // ── players & signal path (starts below Deck LIVE card) ──
    Flickable {
        id: sideScroll

        x: root.width - 48 - root.sideW + 60 * (1 - root.k)
        y: root.rightTopY
        width: root.sideW
        height: Math.max(160, root.height - root.rightTopY - 48)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: sideCol.implicitHeight + 16

        Column {
            id: sideCol

            width: sideScroll.width
            spacing: 0

            Item {
                width: parent.width
                height: 36

                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    strong: true
                    text: Tokens.bi("PLAYERS", "播放來源")
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tokens.line2
                }
            }
            Repeater {
                model: Players.players

                Rectangle {
                    required property MprisPlayer modelData
                    readonly property bool cur: modelData === root.player

                    width: root.sideW
                    height: 50
                    color: cur ? Tokens.inv : pRowHov.hovered ? Tokens.surface2 : "transparent"

                    Column {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, parent.width - pStateLbl.width - 32)

                        Txt {
                            width: parent.width
                            elide: Text.ElideRight
                            text: parent.parent.modelData.identity
                            color: parent.parent.cur ? Tokens.invFg : Tokens.fg
                            font.family: Tokens.display
                            font.weight: Tokens.bold
                        }
                        Lbl {
                            width: parent.width
                            elide: Text.ElideRight
                            text: parent.parent.modelData.trackTitle || "—"
                            color: parent.parent.cur ? Tokens.invMute : Tokens.mute
                        }
                    }
                    Lbl {
                        id: pStateLbl

                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData.isPlaying ? "PLAYING" : "PAUSED"
                        color: parent.cur ? Tokens.invFg : Tokens.mute
                    }
                    HoverHandler {
                        id: pRowHov
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: Players.select(parent.modelData)
                    }
                }
            }
            Item {
                width: parent.width
                height: 56

                Lbl {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 10
                    strong: true
                    text: Tokens.bi("SIGNAL PATH", "訊號路徑")
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tokens.line2
                }
            }
            Repeater {
                model: [[root.player?.identity ?? "—", "MPRIS"], ["PIPEWIRE", `${Audio.streams.length} STREAMS`], ["VOLUME", Audio.muted ? "MUTED" : `${Math.round(Audio.volume * 100)} %`], [Audio.sink?.description ?? "—", "OUTPUT"]]

                Item {
                    required property var modelData
                    required property int index

                    width: root.sideW
                    height: 56

                    Rectangle {
                        x: 12
                        y: 18
                        width: 14
                        height: 14
                        color: parent.index === 0 ? Tokens.accent : Tokens.inv
                    }
                    Rectangle {
                        visible: parent.index < 3
                        x: 18
                        y: 34
                        width: 2
                        height: 40
                        color: Tokens.line3
                    }
                    Column {
                        x: 42
                        y: 14
                        width: parent.width - 54

                        Txt {
                            width: parent.width
                            text: parent.parent.modelData[0]
                            font.family: Tokens.display
                            font.weight: Tokens.bold
                            font.pixelSize: 15
                        }
                        Lbl {
                            text: parent.parent.modelData[1]
                        }
                    }
                }
            }
        }
    }

    // ── non-clipped three-dot song menu overlay ──
    Item {
        id: songMenuLayer

        anchors.fill: parent
        visible: root.menuTrack !== null
        z: 100

        MouseArea {
            anchors.fill: parent
            onClicked: root.closeSongMenu()
        }

        Rectangle {
            id: songMenuCard

            readonly property bool isExcluded: root.menuTrack ? MusicLibrary.isExcluded(root.menuTrack.path) : false

            x: root.menuX
            y: root.menuY
            width: 224
            height: menuCol.implicitHeight + 8
            color: Tokens.surface
            border.width: 1
            border.color: Tokens.fg

            MouseArea {
                anchors.fill: parent
            }

            Column {
                id: menuCol

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 4
                spacing: 2

                MenuRow {
                    icon: "play_arrow"
                    label: "Play Now"
                    onClicked: {
                        if (root.menuTrack)
                            MusicLibrary.playTrack(root.menuTrack.path);
                        root.closeSongMenu();
                    }
                }
                MenuRow {
                    icon: "playlist_play"
                    label: "Play Next"
                    onClicked: {
                        if (root.menuTrack)
                            MusicLibrary.playNext(root.menuTrack.path);
                        root.closeSongMenu();
                    }
                }
                MenuRow {
                    icon: songMenuCard.isExcluded ? "playlist_add_check" : "visibility_off"
                    label: songMenuCard.isExcluded ? "Include in Playlist" : "Exclude from Playlist"
                    onClicked: {
                        if (root.menuTrack)
                            MusicLibrary.toggleExclude(root.menuTrack.path);
                        root.closeSongMenu();
                    }
                }
                MenuRow {
                    icon: "content_copy"
                    label: "Copy Path"
                    onClicked: {
                        if (root.menuTrack) {
                            Quickshell.execDetached(["wl-copy", "--", root.menuTrack.path]);
                            Toast.showNotice("Music Library", "Copied path: " + root.menuTrack.name, "content_copy");
                        }
                        root.closeSongMenu();
                    }
                }
            }
        }
    }

    component MenuRow: Rectangle {
        id: mRow

        property string icon
        property string label
        signal clicked

        width: parent ? parent.width : 216
        height: 34
        color: mHov.hovered ? Tokens.inv : "transparent"

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                text: mRow.icon
                font.pixelSize: 16
                color: mHov.hovered ? Tokens.invFg : Tokens.fg2
            }
            Txt {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, parent.width - 26)
                elide: Text.ElideRight
                text: mRow.label
                color: mHov.hovered ? Tokens.invFg : Tokens.fg
                font.family: Tokens.body
                font.pixelSize: 12
            }
        }
        HoverHandler { id: mHov }
        MouseArea {
            anchors.fill: parent
            onClicked: mRow.clicked()
        }
    }

    component Ctl: Rectangle {
        id: ctl

        property string icon
        property bool on: false
        property bool big: false
        signal clicked

        width: big ? (root.compact ? 72 : 88) : (root.compact ? 48 : 56)
        height: width
        opacity: enabled ? 1 : 0.35
        color: big ? (ctlHov.hovered ? Tokens.accent : Tokens.inv) : ctlHov.hovered ? Tokens.inv : "transparent"
        border.width: big ? 0 : 1
        border.color: on ? Tokens.fg : Tokens.line2

        Icon {
            anchors.centerIn: parent
            text: ctl.icon
            color: ctl.big ? (ctlHov.hovered ? Tokens.accentFg : Tokens.invFg) : ctlHov.hovered ? Tokens.invFg : Tokens.fg
            font.pixelSize: ctl.big ? 40 : 26
        }
        Rectangle {
            visible: ctl.on
            anchors.right: parent.right
            anchors.rightMargin: 6
            y: 6
            width: 6
            height: 6
            color: Tokens.accent
        }
        HoverHandler {
            id: ctlHov
        }
        MouseArea {
            anchors.fill: parent
            enabled: ctl.enabled
            onClicked: ctl.clicked()
        }
    }
}
