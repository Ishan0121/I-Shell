pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../../../config"
import "../../../services"
import "../../../ui"

// Dedicated Wallhaven browser & filter page: categories, purity (SFW/Sketchy/NSFW),
// sorting, top-range, resolution, aspect ratios, color swatches, on-demand API key, and pagination.
Item {
    id: root

    property bool showKeyBox: false
    property bool pendingNsfw: false
    property bool revealKey: false
    property string keyPromptMsg: ""
    property bool showFavorites: false
    property bool pendingScrollToResults: false

    function submitApiKey(): void {
        const trimmed = keyInput.text.trim();
        if (trimmed === "") {
            keyPromptMsg = "ENTER A VALID API KEY";
            keyInput.forceActiveFocus();
            return;
        }
        keyPromptMsg = "";
        Wallhaven.setApiKey(trimmed);
        if (pendingNsfw || !Wallhaven.purNsfw)
            Wallhaven.purNsfw = true;
        Wallhaven.search(qInput.text, 1);
    }

    function formatBytes(bytes: int): string {
        if (!bytes || bytes <= 0)
            return "";
        if (bytes >= 1048576)
            return `${(bytes / 1048576).toFixed(1)} MB`;
        return `${Math.round(bytes / 1024)} KB`;
    }

    function scrollToResults(): void {
        let p = root.parent;
        while (p && !("contentY" in p))
            p = p.parent;
        if (!p)
            return;
        const pos = resultsSub.mapToItem(root, 0, 0);
        const maxY = Math.max(0, p.contentHeight - p.height);
        const targetY = Math.max(0, Math.min(maxY, pos.y - 12));
        scrollAnim.stop();
        scrollAnim.target = p;
        scrollAnim.from = p.contentY;
        scrollAnim.to = targetY;
        scrollAnim.start();
    }

    Connections {
        target: Wallhaven

        function onResultsChanged(): void {
            if (root.pendingScrollToResults) {
                root.pendingScrollToResults = false;
                Qt.callLater(root.scrollToResults);
            }
        }
    }

    NumberAnimation {
        id: scrollAnim

        property: "contentY"
        duration: Tokens.ms(220)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.ease
    }

    Component.onCompleted: {
        if (Wallhaven.results.length === 0 && !Wallhaven.loading)
            Wallhaven.search(Wallhaven.query, 1);
    }

    Connections {
        target: Wallhaven

        function onQueryChanged(): void {
            if (qInput.text !== Wallhaven.query)
                qInput.text = Wallhaven.query;
        }

        function onAuthRequired(message: string): void {
            root.pendingNsfw = true;
            root.keyPromptMsg = message;
            root.showKeyBox = true;
            if (keyInput.text !== Wallhaven.apiKey)
                keyInput.text = Wallhaven.apiKey;
            Qt.callLater(() => keyInput.forceActiveFocus());
        }

        function onSearchSucceeded(): void {
            root.showKeyBox = false;
            root.pendingNsfw = false;
            root.keyPromptMsg = "";
        }
    }

    Column {
        width: parent.width
        spacing: 0

        // Search bar
        Sub {
            width: parent.width
            en: "SEARCH & QUERY"
            zh: "搜尋條件"
            extra: Wallhaven.loading ? "FETCHING..." : Wallhaven.error ? Wallhaven.error : `${Wallhaven.total} TOTAL · PAGE ${Wallhaven.page}/${Wallhaven.lastPage}`
        }

        Flow {
            topPadding: 14
            bottomPadding: 14
            width: parent.width
            spacing: 8

            Rectangle {
                width: Math.max(220, Math.min(540, root.width - 220))
                height: 34
                clip: true
                color: Tokens.surface2
                border.width: 1
                border.color: qInput.activeFocus ? Tokens.accent : Tokens.line2

                TextInput {
                    id: qInput

                    anchors.fill: parent
                    anchors.margins: 8
                    verticalAlignment: TextInput.AlignVCenter
                    color: Tokens.fg
                    font.family: Tokens.mono
                    font.pixelSize: 12
                    text: Wallhaven.query
                    onAccepted: Wallhaven.search(text, 1)

                    Lbl {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !qInput.text
                        text: "TAGS, KEYWORDS, +MUST -EXCLUDE, ID:..."
                        color: Tokens.mute
                        size: 9
                    }
                }
            }

            Btn {
                text: "SEARCH"
                icon: "search"
                onClicked: {
                    root.showFavorites = false;
                    Wallhaven.search(qInput.text, 1);
                }
            }
            Btn {
                text: "RESET"
                icon: "restart_alt"
                onClicked: {
                    root.showFavorites = false;
                    qInput.text = "";
                    Wallhaven.resetFilters();
                }
            }
            Btn {
                text: `SAVED (${Wallhaven.favorites.length})`
                icon: "favorite"
                picked: root.showFavorites
                onClicked: root.showFavorites = !root.showFavorites
            }
        }

        // Categories & Purity side by side
        Flow {
            width: parent.width
            spacing: 24

            Column {
                width: Math.max(240, (parent.width - 24) / 2)
                spacing: 10

                Sub {
                    width: parent.width
                    en: "CATEGORIES"
                    zh: "分類"
                    extra: `${Wallhaven.catGeneral ? "G" : "-"}${Wallhaven.catAnime ? "A" : "-"}${Wallhaven.catPeople ? "P" : "-"}`
                }
                Flow {
                    width: parent.width
                    spacing: 8

                    Btn {
                        text: "GENERAL"
                        picked: Wallhaven.catGeneral
                        onClicked: Wallhaven.toggleCategory("general")
                    }
                    Btn {
                        text: "ANIME"
                        picked: Wallhaven.catAnime
                        onClicked: Wallhaven.toggleCategory("anime")
                    }
                    Btn {
                        text: "PEOPLE"
                        picked: Wallhaven.catPeople
                        onClicked: Wallhaven.toggleCategory("people")
                    }
                }
            }

            Column {
                width: Math.max(240, (parent.width - 24) / 2)
                spacing: 10

                Sub {
                    width: parent.width
                    en: "PURITY"
                    zh: "分級"
                    extra: `${Wallhaven.purSfw ? "SFW " : ""}${Wallhaven.purSketchy ? "SKETCHY " : ""}${Wallhaven.purNsfw ? "NSFW" : ""}`.trim() || "SFW"
                }
                Flow {
                    width: parent.width
                    spacing: 8

                    Btn {
                        text: "SFW"
                        picked: Wallhaven.purSfw
                        onClicked: Wallhaven.togglePurity("sfw")
                    }
                    Btn {
                        text: "SKETCHY"
                        picked: Wallhaven.purSketchy
                        onClicked: Wallhaven.togglePurity("sketchy")
                    }
                    Btn {
                        text: "NSFW"
                        picked: Wallhaven.purNsfw
                        onClicked: Wallhaven.togglePurity("nsfw")
                    }
                    Btn {
                        visible: Wallhaven.hasApiKey
                        text: ""
                        icon: "key"
                        picked: root.showKeyBox
                        onClicked: {
                            root.showKeyBox = !root.showKeyBox;
                            root.pendingNsfw = false;
                            root.keyPromptMsg = "";
                            if (root.showKeyBox) {
                                keyInput.text = Wallhaven.apiKey;
                                Qt.callLater(() => keyInput.forceActiveFocus());
                            }
                        }
                    }
                }
            }
        }

        // On-demand API key prompt (only shown when NSFW is clicked without a key, auth fails, or user clicks the key button)
        Rectangle {
            visible: root.showKeyBox
            width: parent.width
            height: keyPromptCol.implicitHeight + 24
            color: Tokens.surface2
            border.width: 1
            border.color: root.keyPromptMsg !== "" ? Tokens.warn : Tokens.accent

            Column {
                id: keyPromptCol

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 10

                Row {
                    width: parent.width
                    spacing: 8

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "key"
                        font.pixelSize: 16
                        color: root.keyPromptMsg !== "" ? Tokens.warn : Tokens.accent
                    }
                    Lbl {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.keyPromptMsg !== "" ? root.keyPromptMsg : "WALLHAVEN API KEY"
                        color: root.keyPromptMsg !== "" ? Tokens.warn : Tokens.fg
                        font.weight: Font.DemiBold
                        size: 10
                    }
                    Lbl {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "· wallhaven.cc/settings/account"
                        color: Tokens.mute
                        size: 9
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 8

                    Rectangle {
                        width: Math.max(200, Math.min(340, keyPromptCol.width - 280))
                        height: 32
                        clip: true
                        color: Tokens.surface
                        border.width: 1
                        border.color: keyInput.activeFocus ? Tokens.accent : Tokens.line2

                        TextInput {
                            id: keyInput

                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 32
                            anchors.topMargin: 4
                            anchors.bottomMargin: 4
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: root.revealKey ? TextInput.Normal : TextInput.Password
                            color: Tokens.fg
                            font.family: Tokens.mono
                            font.pixelSize: 11
                            text: Wallhaven.apiKey
                            onAccepted: root.submitApiKey()

                            Lbl {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: !keyInput.text
                                text: "PASTE WALLHAVEN API KEY..."
                                color: Tokens.mute
                                size: 9
                            }
                        }

                        MouseArea {
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 30
                            onClicked: root.revealKey = !root.revealKey

                            Icon {
                                anchors.centerIn: parent
                                text: root.revealKey ? "visibility_off" : "visibility"
                                font.pixelSize: 15
                                color: Tokens.mute
                            }
                        }
                    }

                    Btn {
                        text: "SAVE & APPLY"
                        icon: "check"
                        primary: true
                        onClicked: root.submitApiKey()
                    }
                    Btn {
                        visible: Wallhaven.hasApiKey
                        text: "CLEAR"
                        icon: "delete"
                        onClicked: {
                            keyInput.text = "";
                            Wallhaven.clearApiKey();
                            root.showKeyBox = false;
                            root.pendingNsfw = false;
                            root.keyPromptMsg = "";
                        }
                    }
                    Btn {
                        text: "CANCEL"
                        icon: "close"
                        onClicked: {
                            root.showKeyBox = false;
                            root.pendingNsfw = false;
                            root.keyPromptMsg = "";
                        }
                    }
                }
            }
        }

        Item { width: 1; height: 18 }

        // Sorting & Order
        Sub {
            width: parent.width
            en: "SORTING & ORDER"
            zh: "排序方式"
            extra: `${Wallhaven.sorting.toUpperCase()} · ${Wallhaven.order.toUpperCase()}`
        }

        Flow {
            topPadding: 12
            bottomPadding: 12
            width: parent.width
            spacing: 8

            Repeater {
                model: [
                    ["toplist", "TOPLIST"],
                    ["hot", "HOT"],
                    ["date_added", "LATEST"],
                    ["relevance", "RELEVANCE"],
                    ["views", "VIEWS"],
                    ["favorites", "FAVORITES"],
                    ["random", "RANDOM"]
                ]

                Btn {
                    required property var modelData
                    text: modelData[1]
                    picked: Wallhaven.sorting === modelData[0]
                    onClicked: {
                        Wallhaven.sorting = modelData[0];
                        Wallhaven.search(qInput.text, 1);
                    }
                }
            }

            Btn {
                text: Wallhaven.order === "desc" ? "DESC ↓" : "ASC ↑"
                onClicked: {
                    Wallhaven.order = Wallhaven.order === "desc" ? "asc" : "desc";
                    Wallhaven.search(qInput.text, 1);
                }
            }
        }

        // Top Range (visible when sorting === "toplist")
        Flow {
            visible: Wallhaven.sorting === "toplist"
            bottomPadding: 12
            width: parent.width
            spacing: 8

            Lbl {
                height: 30
                verticalAlignment: Text.AlignVCenter
                text: "TOP RANGE:"
                color: Tokens.mute
                size: 9
            }

            Repeater {
                model: [
                    ["1d", "1D"],
                    ["3d", "3D"],
                    ["1w", "1W"],
                    ["1M", "1M"],
                    ["3M", "3M"],
                    ["6M", "6M"],
                    ["1y", "1Y"],
                    ["all", "ALL TIME"]
                ]

                Btn {
                    required property var modelData
                    text: modelData[1]
                    picked: Wallhaven.topRange === modelData[0]
                    onClicked: {
                        Wallhaven.topRange = modelData[0];
                        Wallhaven.search(qInput.text, 1);
                    }
                }
            }
        }

        Item { width: 1; height: 8 }

        // Resolution & Aspect Ratio
        Flow {
            width: parent.width
            spacing: 24

            Column {
                width: Math.max(240, (parent.width - 24) / 2)
                spacing: 10

                Sub {
                    width: parent.width
                    en: "MIN RESOLUTION"
                    zh: "最低解析度"
                    extra: Wallhaven.atleast || "ANY"
                }
                Flow {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: [["", "ANY"], ["1920x1080", "1080P"], ["2560x1440", "1440P"], ["3840x2160", "4K"]]

                        Btn {
                            required property var modelData
                            text: modelData[1]
                            picked: Wallhaven.atleast === modelData[0]
                            onClicked: {
                                Wallhaven.atleast = modelData[0];
                                Wallhaven.search(qInput.text, 1);
                            }
                        }
                    }
                }
            }

            Column {
                width: Math.max(240, (parent.width - 24) / 2)
                spacing: 10

                Sub {
                    width: parent.width
                    en: "ASPECT RATIO"
                    zh: "長寬比"
                    extra: Wallhaven.ratios || "ANY"
                }
                Flow {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: [["", "ANY"], ["16x9", "16:9"], ["16x10", "16:10"], ["21x9", "21:9"], ["32x9", "32:9"], ["9x16", "9:16"], ["1x1", "1:1"]]

                        Btn {
                            required property var modelData
                            text: modelData[1]
                            picked: Wallhaven.ratios === modelData[0]
                            onClicked: {
                                Wallhaven.ratios = modelData[0];
                                Wallhaven.search(qInput.text, 1);
                            }
                        }
                    }
                }
            }
        }

        Item { width: 1; height: 18 }

        // Color Palette Filter
        Sub {
            width: parent.width
            en: "COLOR FILTER"
            zh: "色彩篩選"
            extra: Wallhaven.colors ? "#" + Wallhaven.colors.toUpperCase() : "ANY"
        }

        Flow {
            topPadding: 12
            bottomPadding: 16
            width: parent.width
            spacing: 8

            Btn {
                text: "ANY"
                picked: Wallhaven.colors === ""
                onClicked: {
                    Wallhaven.colors = "";
                    Wallhaven.search(qInput.text, 1);
                }
            }

            Repeater {
                model: ["660000", "990000", "cc0000", "ea4c88", "993399", "663399", "333399", "0066cc", "0099cc", "66cccc", "77cc33", "669900", "336600", "ffcc33", "ff9900", "ff6600", "000000", "999999", "ffffff"]

                Rectangle {
                    required property string modelData
                    readonly property bool cur: Wallhaven.colors === modelData

                    width: 28
                    height: 28
                    color: "#" + modelData
                    border.width: cur ? 2 : 1
                    border.color: cur ? Tokens.fg : Tokens.line2

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            Wallhaven.colors = parent.modelData;
                            Wallhaven.search(qInput.text, 1);
                        }
                    }
                }
            }
        }

        Flow {
            visible: Quickshell.screens.length > 1
            width: parent.width
            bottomPadding: 14
            spacing: 8

            Lbl {
                height: 32
                verticalAlignment: Text.AlignVCenter
                text: "TARGET DISPLAY:"
                color: Tokens.mute
                size: 9
            }
            Btn {
                text: "ALL DISPLAYS"
                picked: Wallhaven.targetScreen === ""
                onClicked: Wallhaven.targetScreen = ""
            }
            Repeater {
                model: Quickshell.screens

                Btn {
                    required property var modelData
                    text: modelData.name
                    picked: Wallhaven.targetScreen === modelData.name
                    onClicked: Wallhaven.targetScreen = modelData.name
                }
            }
            Btn {
                visible: Wallhaven.targetScreen !== "" && Boolean(Wallpaper.perMonitor[Wallhaven.targetScreen])
                text: "RESET TO DEFAULT"
                icon: "restart_alt"
                onClicked: Wallpaper.clearFor(Wallhaven.targetScreen)
            }
        }

        // Results Grid
        Sub {
            id: resultsSub

            width: parent.width
            en: root.showFavorites ? "SAVED FAVORITES" : "RESULTS"
            zh: root.showFavorites ? "已收藏桌布" : "搜尋結果"
            extra: root.showFavorites
                ? `${Wallhaven.favorites.length} SAVED · CLICK TO APPLY${Wallhaven.targetScreen ? " (" + Wallhaven.targetScreen + ")" : ""}`
                : (Wallhaven.loading ? "LOADING..." : `${Wallhaven.results.length} SHOWN · PAGE ${Wallhaven.page}/${Wallhaven.lastPage}${Wallhaven.targetScreen ? " (" + Wallhaven.targetScreen + ")" : ""}`)
        }

        Row {
            visible: !root.showFavorites && Wallhaven.results.length > 0 && Wallhaven.lastPage > 1
            topPadding: 10
            spacing: 8

            Btn {
                text: "PREV"
                icon: "chevron_left"
                enabled: !Wallhaven.loading && Wallhaven.page > 1
                onClicked: {
                    root.pendingScrollToResults = true;
                    Wallhaven.prevPage();
                    root.scrollToResults();
                }
            }
            Lbl {
                anchors.verticalCenter: parent.verticalCenter
                text: `PAGE ${Wallhaven.page} / ${Wallhaven.lastPage}`
            }
            Btn {
                text: "NEXT"
                icon: "chevron_right"
                enabled: !Wallhaven.loading && Wallhaven.page < Wallhaven.lastPage
                onClicked: {
                    root.pendingScrollToResults = true;
                    Wallhaven.nextPage();
                    root.scrollToResults();
                }
            }
        }

        // Error state
        Rectangle {
            visible: Wallhaven.error !== ""
            width: parent.width
            height: 44
            color: Tokens.surface2
            border.width: 1
            border.color: Tokens.warn

            Row {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "warning"
                    font.pixelSize: 16
                    color: Tokens.warn
                }
                Lbl {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Wallhaven.error
                    color: Tokens.warn
                    size: 10
                }
                Item { width: 1; height: 1 }
                Btn {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "RETRY"
                    icon: "refresh"
                    onClicked: Wallhaven.search(qInput.text, Wallhaven.page)
                }
            }
        }

        // Loading / Empty state
        Rectangle {
            visible: root.showFavorites ? Wallhaven.favorites.length === 0 : (Wallhaven.error === "" && Wallhaven.results.length === 0)
            width: parent.width
            height: 80
            color: Tokens.surface2
            border.width: 1
            border.color: Tokens.line

            Lbl {
                anchors.centerIn: parent
                text: root.showFavorites
                    ? "NO SAVED WALLHAVEN FAVORITES YET"
                    : (Wallhaven.loading ? "SEARCHING WALLHAVEN..." : "NO WALLPAPERS MATCH CURRENT FILTERS")
                color: Tokens.mute
                size: 10
            }
        }

        Flow {
            visible: root.showFavorites ? Wallhaven.favorites.length > 0 : Wallhaven.results.length > 0
            topPadding: 14
            width: parent.width
            spacing: 10

            Repeater {
                model: root.showFavorites ? Wallhaven.favorites : Wallhaven.results

                Rectangle {
                    id: whCard

                    required property var modelData
                    readonly property bool downloading: Wallhaven.downloadingId === modelData.id
                    readonly property string purityStr: String(modelData.purity || "sfw").toUpperCase()
                    readonly property string sizeStr: root.formatBytes(modelData.fileSize)

                    width: Math.max(150, Math.floor((parent.width - 30) / 4))
                    height: Math.round(width * 0.5625)
                    color: Tokens.surface2
                    border.width: downloading ? 2 : whHov.hovered ? 2 : 1
                    border.color: downloading || whHov.hovered ? Tokens.accent : Tokens.line2
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: whCard.modelData.thumb
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        sourceSize: Qt.size(384, 216)
                    }

                    // Purity badge
                    Rectangle {
                        visible: whCard.purityStr !== "SFW"
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 6
                        width: purLbl.implicitWidth + 10
                        height: 18
                        color: whCard.purityStr === "NSFW" ? "#cc2244" : Tokens.warn

                        Lbl {
                            id: purLbl
                            anchors.centerIn: parent
                            text: whCard.purityStr
                            color: "#ffffff"
                            size: 8
                            font.weight: Font.Bold
                        }
                    }

                    // Favorite & Open in browser buttons on top-left
                    Row {
                        z: 2
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.margins: 6
                        spacing: 4

                        Rectangle {
                            readonly property bool fav: Wallhaven.isFavorite(whCard.modelData.id)
                            visible: fav || whHov.hovered
                            width: 24
                            height: 24
                            color: Tokens.alpha(Tokens.bg, 0.85)
                            border.width: 1
                            border.color: fav ? Tokens.accent : Tokens.line2

                            Icon {
                                anchors.centerIn: parent
                                text: parent.fav ? "favorite" : "favorite_border"
                                font.pixelSize: 13
                                color: parent.fav ? Tokens.accent : Tokens.fg
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: Wallhaven.toggleFavorite(whCard.modelData)
                            }
                        }

                        Rectangle {
                            visible: whHov.hovered
                            width: 24
                            height: 24
                            color: Tokens.alpha(Tokens.bg, 0.85)
                            border.width: 1
                            border.color: Tokens.line2

                            Icon {
                                anchors.centerIn: parent
                                text: "open_in_new"
                                font.pixelSize: 13
                                color: Tokens.fg
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: Wallhaven.openInBrowser(whCard.modelData)
                            }
                        }
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 22
                        color: Tokens.alpha(Tokens.bg, 0.82)

                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 6
                            width: parent.width - 12
                            elide: Text.ElideRight
                            text: whCard.downloading
                                ? "DOWNLOADING..."
                                : `${whCard.modelData.resolution} · ${String(whCard.modelData.category || "").toUpperCase()}${whCard.sizeStr ? " · " + whCard.sizeStr : ""}`
                            color: whCard.downloading ? Tokens.accent : Tokens.fg
                            size: 9
                        }
                    }

                    HoverHandler { id: whHov }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: Wallhaven.downloadAndApply(whCard.modelData, Wallhaven.targetScreen)
                    }
                }
            }
        }

        Row {
            visible: !root.showFavorites && Wallhaven.results.length > 0 && Wallhaven.lastPage > 1
            topPadding: 14
            spacing: 8

            Btn {
                text: "PREV"
                icon: "chevron_left"
                enabled: !Wallhaven.loading && Wallhaven.page > 1
                onClicked: {
                    root.pendingScrollToResults = true;
                    Wallhaven.prevPage();
                    root.scrollToResults();
                }
            }
            Lbl {
                anchors.verticalCenter: parent.verticalCenter
                text: `PAGE ${Wallhaven.page} / ${Wallhaven.lastPage}`
            }
            Btn {
                text: "NEXT"
                icon: "chevron_right"
                enabled: !Wallhaven.loading && Wallhaven.page < Wallhaven.lastPage
                onClicked: {
                    root.pendingScrollToResults = true;
                    Wallhaven.nextPage();
                    root.scrollToResults();
                }
            }
        }
    }
}
