pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// Online wallpaper search & download via Wallhaven public API v1.
Singleton {
    id: root

    property var results: []
    property bool loading: false
    property string downloadingId: ""
    property string query: ""
    property int page: 1
    property int lastPage: 1
    property int total: 0
    property string error: ""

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
    property string apiKey: ""             // optional Wallhaven API key (needed for NSFW)

    function resetFilters(): void {
        query = "";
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
        query = q.trim();
        page = Math.max(1, p);
        loading = true;
        error = "";

        const cats = `${catGeneral ? 1 : 0}${catAnime ? 1 : 0}${catPeople ? 1 : 0}`;
        const pur = `${purSfw ? 1 : 0}${purSketchy ? 1 : 0}${purNsfw ? 1 : 0}`;
        const params = [
            `q=${encodeURIComponent(query)}`,
            `categories=${cats === "000" ? "111" : cats}`,
            `purity=${pur === "000" ? "100" : pur}`,
            `sorting=${sorting}`,
            `order=${order}`,
            `page=${page}`
        ];
        if (sorting === "toplist")
            params.push(`topRange=${topRange}`);
        if (atleast !== "")
            params.push(`atleast=${atleast}`);
        if (ratios !== "")
            params.push(`ratios=${ratios}`);
        if (colors !== "")
            params.push(`colors=${colors}`);
        if (apiKey.trim() !== "")
            params.push(`apikey=${encodeURIComponent(apiKey.trim())}`);

        const xhr = new XMLHttpRequest();
        const url = `https://wallhaven.cc/api/v1/search?${params.join("&")}`;
        xhr.open("GET", url);
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            loading = false;
            if (xhr.status >= 200 && xhr.status < 300) {
                try {
                    const data = JSON.parse(xhr.responseText);
                    lastPage = Math.max(1, data.meta?.last_page ?? 1);
                    total = data.meta?.total ?? (data.data ?? []).length;
                    results = (data.data ?? []).map(w => ({
                        id: w.id,
                        thumb: w.thumbs?.large ?? w.thumbs?.small ?? "",
                        url: w.path,
                        resolution: w.resolution ?? "",
                        category: w.category ?? "",
                        purity: w.purity ?? "sfw",
                        fileSize: w.file_size ?? 0
                    }));
                } catch (e) {
                    error = "Failed to parse Wallhaven response";
                }
            } else {
                error = xhr.status === 401 ? "API KEY REQUIRED FOR NSFW" : `HTTP ${xhr.status || "offline"}`;
            }
        };
        xhr.send();
    }

    function nextPage(): void {
        if (!loading && page < lastPage)
            search(query, page + 1);
    }

    function prevPage(): void {
        if (!loading && page > 1)
            search(query, page - 1);
    }

    function _resolveDir(): string {
        const home = Quickshell.env("HOME") || "";
        let raw = (Config.appearance.wallpaperDir || "").trim();
        if (!raw)
            return `${home}/Pictures/Wallpapers`;
        if (raw === "~")
            raw = home;
        else if (raw.startsWith("~/"))
            raw = home + raw.slice(1);
        return raw.replace(/\/+$/, "") || `${home}/Pictures/Wallpapers`;
    }

    function downloadAndApply(item): void {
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
        dlProc.command = ["sh", "-c", 'mkdir -p "$1" && curl -fsSL "$2" -o "$3"', "_", dir, item.url, dest];
        dlProc.running = true;
    }

    Process {
        id: dlProc

        property string dest: ""

        onExited: (code, status) => {
            root.downloadingId = "";
            if (code === 0 && dest !== "") {
                Wallpaper.refreshList();
                Wallpaper.apply(dest);
                Toast.showNotice("Wallpaper Applied", dest.split("/").pop(), "wallpaper");
            } else {
                Toast.showWarning("Wallhaven", "Download failed");
            }
        }
    }
}
