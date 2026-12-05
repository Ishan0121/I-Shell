pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// Online wallpaper search & download via Wallhaven public API v1.
Singleton {
    id: root

    readonly property string stateDir: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/i-shell`
    readonly property string keyPath: `${stateDir}/wallhaven.key`
    readonly property string favPath: `${stateDir}/wallhaven-favs.json`

    property var results: []
    property list<var> favorites: []
    property bool loading: false
    property string downloadingId: ""
    property string targetScreen: ""
    property string query: ""
    property int page: 1
    property int lastPage: 1
    property int total: 0
    property string error: ""
    property string seed: ""

    // Full Wallhaven API v1 filter state
    property bool catGeneral: true
    property bool catAnime: true
    property bool catPeople: true
    property bool purSfw: true
    property bool purSketchy: false
    property bool purNsfw: false
    property string sorting: "toplist"     // date_added | relevance | random | views | favorites | toplist | hot
    property string order: "desc"          // desc | asc
    property string topRange: "1M"         // 1d | 3d | 1w | 1M | 3M | 6M | 1y
    property string atleast: "1920x1080"   // "" | 1920x1080 | 2560x1440 | 3840x2160
    property string ratios: ""             // "" | 16x9 | 16x10 | 21x9 | 32x9 | 9x16 | 1x1
    property string colors: ""             // "" or 6-char hex without #
    property string apiKey: ""             // persisted Wallhaven API key (needed for NSFW)
    readonly property bool hasApiKey: apiKey.trim() !== ""

    property int _reqSeq: 0
    property var _activeXhr: null

    signal searchSucceeded()
    signal authRequired(string message)

    function isFavorite(id: string): bool {
        return favorites.some(f => f && f.id === id);
    }

    function toggleFavorite(item): void {
        if (!item || !item.id)
            return;
        const cur = Array.from(favorites);
        const idx = cur.findIndex(f => f && f.id === item.id);
        if (idx >= 0) {
            cur.splice(idx, 1);
        } else {
            cur.unshift({
                id: item.id,
                thumb: item.thumb ?? "",
                url: item.url ?? "",
                shortUrl: item.shortUrl ?? `https://wallhaven.cc/w/${item.id}`,
                resolution: item.resolution ?? "",
                category: item.category ?? "",
                purity: item.purity ?? "sfw",
                fileSize: item.fileSize ?? 0
            });
        }
        favorites = cur;
        Quickshell.execDetached([
            "sh", "-c",
            'mkdir -p "$1" && printf "%s" "$2" > "$3"',
            "_", stateDir, JSON.stringify(cur), favPath
        ]);
    }

    function setApiKey(key: string): void {
        const trimmed = String(key ?? "").trim();
        apiKey = trimmed;
        Quickshell.execDetached([
            "sh", "-c",
            'mkdir -p "$1" && umask 077 && printf "%s" "$2" > "$3"',
            "_", stateDir, trimmed, keyPath
        ]);
    }

    function clearApiKey(): void {
        setApiKey("");
        if (purNsfw)
            purNsfw = false;
    }

    function toggleCategory(which: string): void {
        if (which === "general") {
            if (catGeneral && !catAnime && !catPeople)
                return;
            catGeneral = !catGeneral;
        } else if (which === "anime") {
            if (catAnime && !catGeneral && !catPeople)
                return;
            catAnime = !catAnime;
        } else if (which === "people") {
            if (catPeople && !catGeneral && !catAnime)
                return;
            catPeople = !catPeople;
        }
        search(query, 1);
    }

    function togglePurity(which: string): void {
        if (which === "sfw") {
            if (purSfw && !purSketchy && !purNsfw)
                return;
            purSfw = !purSfw;
        } else if (which === "sketchy") {
            if (purSketchy && !purSfw && !purNsfw)
                return;
            purSketchy = !purSketchy;
        } else if (which === "nsfw") {
            if (purNsfw) {
                if (!purSfw && !purSketchy)
                    purSfw = true;
                purNsfw = false;
            } else {
                if (!hasApiKey) {
                    authRequired("API KEY REQUIRED FOR NSFW");
                    return;
                }
                purNsfw = true;
            }
        }
        search(query, 1);
    }

    function resetFilters(): void {
        query = "";
        seed = "";
        catGeneral = true;
        catAnime = true;
        catPeople = true;
        purSfw = true;
        purSketchy = false;
        purNsfw = false;
        sorting = "toplist";
        order = "desc";
        topRange = "1M";
        atleast = "1920x1080";
        ratios = "";
        colors = "";
        search("", 1);
    }

    function search(q = query, p = 1): void {
        query = String(q ?? "").trim();
        page = Math.max(1, p);
        if (page === 1 || sorting !== "random")
            seed = "";

        if (!catGeneral && !catAnime && !catPeople)
            catGeneral = true;
        if (!purSfw && !purSketchy && !purNsfw)
            purSfw = true;

        if (purNsfw && !hasApiKey) {
            purNsfw = false;
            loading = false;
            error = "API KEY REQUIRED FOR NSFW";
            authRequired(error);
            return;
        }

        if (_activeXhr) {
            try {
                _activeXhr.abort();
            } catch (e) {}
            _activeXhr = null;
        }

        const seq = ++_reqSeq;
        loading = true;
        error = "";

        const cats = `${catGeneral ? 1 : 0}${catAnime ? 1 : 0}${catPeople ? 1 : 0}`;
        const pur = `${purSfw ? 1 : 0}${purSketchy ? 1 : 0}${purNsfw ? 1 : 0}`;
        const apiSorting = (sorting === "toplist" && topRange === "all") ? "favorites" : sorting;
        const params = [
            `q=${encodeURIComponent(query)}`,
            `categories=${cats}`,
            `purity=${pur}`,
            `sorting=${apiSorting}`,
            `order=${order}`,
            `page=${page}`
        ];
        if (sorting === "toplist" && topRange !== "all")
            params.push(`topRange=${topRange}`);
        if (sorting === "random" && seed !== "" && page > 1)
            params.push(`seed=${encodeURIComponent(seed)}`);
        if (atleast !== "")
            params.push(`atleast=${atleast}`);
        if (ratios !== "")
            params.push(`ratios=${ratios}`);
        if (colors !== "")
            params.push(`colors=${colors}`);
        if (hasApiKey)
            params.push(`apikey=${encodeURIComponent(apiKey.trim())}`);

        const xhr = new XMLHttpRequest();
        _activeXhr = xhr;
        reqTimer.restart();
        const url = `https://wallhaven.cc/api/v1/search?${params.join("&")}`;
        xhr.open("GET", url);
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE || seq !== _reqSeq)
                return;
            reqTimer.stop();
            _activeXhr = null;
            loading = false;
            if (xhr.status >= 200 && xhr.status < 300) {
                try {
                    const data = JSON.parse(xhr.responseText);
                    lastPage = Math.max(1, data.meta?.last_page ?? 1);
                    total = data.meta?.total ?? (data.data ?? []).length;
                    if (sorting === "random" && data.meta?.seed)
                        seed = String(data.meta.seed);
                    results = (data.data ?? []).map(w => ({
                        id: w.id,
                        thumb: w.thumbs?.large ?? w.thumbs?.small ?? "",
                        url: w.path,
                        shortUrl: w.short_url ?? `https://wallhaven.cc/w/${w.id}`,
                        resolution: w.resolution ?? "",
                        category: w.category ?? "",
                        purity: w.purity ?? "sfw",
                        fileSize: w.file_size ?? 0
                    }));
                    searchSucceeded();
                } catch (e) {
                    error = "FAILED TO PARSE RESPONSE";
                }
            } else if (xhr.status === 401) {
                const msg = hasApiKey ? "INVALID API KEY (401)" : "API KEY REQUIRED FOR NSFW";
                error = msg;
                if (purNsfw)
                    purNsfw = false;
                authRequired(msg);
            } else if (xhr.status === 429) {
                error = "RATE LIMITED (429) · WAIT A MOMENT";
            } else {
                error = xhr.status > 0 ? `HTTP ${xhr.status}` : "NETWORK ERROR";
            }
        };
        xhr.send();
    }

    Timer {
        id: reqTimer

        interval: 15000
        onTriggered: {
            if (root._activeXhr) {
                try {
                    root._activeXhr.abort();
                } catch (e) {}
                root._activeXhr = null;
            }
            if (root.loading) {
                root._reqSeq++;
                root.loading = false;
                root.error = "REQUEST TIMED OUT";
            }
        }
    }

    function nextPage(): void {
        if (!loading && page < lastPage)
            search(query, page + 1);
    }

    function prevPage(): void {
        if (!loading && page > 1)
            search(query, page - 1);
    }

    function openInBrowser(item): void {
        if (item && item.shortUrl)
            Qt.openUrlExternally(item.shortUrl);
    }

    function _resolveDir(): string {
        const home = Quickshell.env("HOME") || "";
        let raw = (Config.appearance.wallpaperDir || "").trim();
        let base = "";
        if (!raw) {
            base = `${home}/Pictures/Wallpapers`;
        } else {
            if (raw === "~")
                raw = home;
            else if (raw.startsWith("~/"))
                raw = home + raw.slice(1);
            base = raw.replace(/\/+$/, "") || `${home}/Pictures/Wallpapers`;
        }
        return /\/WallHaven$/i.test(base) ? base : `${base}/WallHaven`;
    }

    function downloadAndApply(item, screenName = undefined): void {
        if (!item || !item.url || downloadingId !== "")
            return;
        downloadingId = item.id;
        const cleanUrl = item.url.split("?")[0];
        const rawExt = cleanUrl.includes(".") ? cleanUrl.split(".").pop() : "jpg";
        const ext = rawExt.replace(/[^a-zA-Z0-9]/g, "") || "jpg";
        const safeId = String(item.id || "wall").replace(/[^a-zA-Z0-9_-]/g, "") || "wall";
        const dir = _resolveDir();
        const dest = `${dir}/wallhaven-${safeId}.${ext}`;
        dlProc.dest = dest;
        dlProc.screenName = screenName !== undefined ? String(screenName) : root.targetScreen;
        dlProc.command = [
            "sh", "-c",
            'mkdir -p "$1" && ([ -s "$3" ] || curl -fsSL "$2" -o "$3")',
            "_", dir, item.url, dest
        ];
        dlProc.running = true;
    }

    Process {
        id: dirProc

        command: ["mkdir", "-p", root.stateDir]
        running: true
        onExited: {
            keyFile.path = root.keyPath;
            favFile.path = root.favPath;
        }
    }

    FileView {
        id: favFile

        watchChanges: false
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (Array.isArray(parsed))
                    root.favorites = parsed;
            } catch (e) {}
        }
    }

    FileView {
        id: keyFile

        watchChanges: false
        printErrors: false
        onLoaded: {
            const k = text().trim();
            if (k !== "" && root.apiKey === "")
                root.apiKey = k;
        }
    }

    Process {
        id: dlProc

        property string dest: ""
        property string screenName: ""

        onExited: (code, status) => {
            root.downloadingId = "";
            if (code === 0 && dest !== "") {
                Wallpaper.refreshList();
                Wallpaper.applyFor(dest, screenName);
                const label = dest.split("/").pop();
                Toast.showNotice("Wallpaper Applied", screenName ? `${screenName} · ${label}` : label, "wallpaper");
            } else {
                Toast.showWarning("Wallhaven", "Download failed");
            }
        }
    }
}
