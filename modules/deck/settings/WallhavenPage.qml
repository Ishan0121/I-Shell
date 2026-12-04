import QtQuick
import "../../../config"
import "../../../services"
import "../../../ui"

// Dedicated Wallhaven browser & filter page: categories, purity (SFW/Sketchy/NSFW),
// sorting, top-range, resolution, aspect ratios, color swatches, API key, and pagination.
Item {
    id: root

    Component.onCompleted: {
        if (Wallhaven.results.length === 0 && !Wallhaven.loading)
            Wallhaven.search(Wallhaven.query, 1);
    }

    Column {
        width: parent.width
        spacing: 0

        // Search & API Key bar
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
                width: Math.max(220, Math.min(460, root.width - 260))
                height: 34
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
                onClicked: Wallhaven.search(qInput.text, 1)
            }
            Btn {
                text: "RESET"
                icon: "restart_alt"
                onClicked: {
                    qInput.text = "";
                    Wallhaven.resetFilters();
                }
            }

            Rectangle {
                width: 210
                height: 34
                color: Tokens.surface2
                border.width: 1
                border.color: keyInput.activeFocus ? Tokens.accent : Tokens.line2

                TextInput {
                    id: keyInput

                    anchors.fill: parent
                    anchors.margins: 8
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    color: Tokens.fg
                    font.family: Tokens.mono
                    font.pixelSize: 11
                    text: Wallhaven.apiKey
                    onTextChanged: Wallhaven.apiKey = text
                    onAccepted: Wallhaven.search(qInput.text, 1)

                    Lbl {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !keyInput.text
                        text: "API KEY (FOR NSFW)"
                        color: Tokens.mute
                        size: 9
                    }
                }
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
                        onClicked: {
                            Wallhaven.catGeneral = !Wallhaven.catGeneral;
                            Wallhaven.search(qInput.text, 1);
                        }
                    }
                    Btn {
                        text: "ANIME"
                        picked: Wallhaven.catAnime
                        onClicked: {
                            Wallhaven.catAnime = !Wallhaven.catAnime;
                            Wallhaven.search(qInput.text, 1);
                        }
                    }
                    Btn {
                        text: "PEOPLE"
                        picked: Wallhaven.catPeople
                        onClicked: {
                            Wallhaven.catPeople = !Wallhaven.catPeople;
                            Wallhaven.search(qInput.text, 1);
                        }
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
                        onClicked: {
                            Wallhaven.purSfw = !Wallhaven.purSfw;
                            Wallhaven.search(qInput.text, 1);
                        }
                    }
                    Btn {
                        text: "SKETCHY"
                        picked: Wallhaven.purSketchy
                        onClicked: {
                            Wallhaven.purSketchy = !Wallhaven.purSketchy;
                            Wallhaven.search(qInput.text, 1);
                        }
                    }
                    Btn {
                        text: "NSFW"
                        picked: Wallhaven.purNsfw
                        onClicked: {
                            Wallhaven.purNsfw = !Wallhaven.purNsfw;
                            Wallhaven.search(qInput.text, 1);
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
                model: ["1d", "3d", "1w", "1M", "3M", "6M", "1y"]

                Btn {
                    required property string modelData
                    text: modelData.toUpperCase()
                    picked: Wallhaven.topRange === modelData
                    onClicked: {
                        Wallhaven.topRange = modelData;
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

        // Results Grid
        Sub {
            width: parent.width
            en: "RESULTS"
            zh: "搜尋結果"
            extra: Wallhaven.loading ? "LOADING..." : `${Wallhaven.results.length} SHOWN · CLICK TO APPLY`
        }

        Flow {
            visible: Wallhaven.results.length > 0
            topPadding: 14
            width: parent.width
            spacing: 10

            Repeater {
                model: Wallhaven.results

                Rectangle {
                    id: whCard

                    required property var modelData
                    readonly property bool downloading: Wallhaven.downloadingId === modelData.id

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
                            text: whCard.downloading ? "DOWNLOADING..." : `${whCard.modelData.resolution} · ${String(whCard.modelData.category || "").toUpperCase()}`
                            color: whCard.downloading ? Tokens.accent : Tokens.fg
                            size: 9
                        }
                    }

                    HoverHandler { id: whHov }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: Wallhaven.downloadAndApply(whCard.modelData)
                    }
                }
            }
        }

        Row {
            visible: Wallhaven.results.length > 0 && Wallhaven.lastPage > 1
            topPadding: 14
            spacing: 8

            Btn {
                text: "PREV"
                icon: "chevron_left"
                enabled: !Wallhaven.loading && Wallhaven.page > 1
                opacity: enabled ? 1 : 0.4
                onClicked: Wallhaven.prevPage()
            }
            Lbl {
                anchors.verticalCenter: parent.verticalCenter
                text: `PAGE ${Wallhaven.page} / ${Wallhaven.lastPage}`
            }
            Btn {
                text: "NEXT"
                icon: "chevron_right"
                enabled: !Wallhaven.loading && Wallhaven.page < Wallhaven.lastPage
                opacity: enabled ? 1 : 0.4
                onClicked: Wallhaven.nextPage()
            }
        }
    }
}
