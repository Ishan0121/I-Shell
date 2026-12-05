pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import "../config"

// Synced lyrics for the active player from LRCLIB (lrclib.net), looked up by
// title, artist, album and length and kept per track for the session. The
// lookup sends that track metadata to lrclib.net; `player.lyrics: false`
// turns it off.
Singleton {
    id: root

    readonly property MprisPlayer player: Players.active
    readonly property string key: player ? `${player.trackArtist}\u0001${player.trackTitle}` : ""
    property var cache: ({})
    property var coverCache: ({})
    property bool coverSearching: false
    readonly property string customCover: coverCache[key] ?? ""
    property string state: "idle"   // idle | loading | synced | plain | none | off
    property list<var> lines: []    // [{ t: seconds, text }]
    property string plain: ""
    property string loaded: ""

    readonly property bool playing: player?.isPlaying ?? false
    readonly property bool deskWanted: ShellState.deskLyrics && state === "synced" && loaded === key && lines.length > 0
    readonly property bool desk: deskWanted && (playing || grace.running)
    property real pos: 0
    readonly property int line: indexAt(pos)
    readonly property real fill: {
        const t = lines[line]?.t ?? 0;
        const end = lines[line + 1]?.t ?? (player?.length ?? t);
        return Math.max(0, Math.min(1, (pos - t) / Math.max(1, (end - t) * 0.86)));
    }

    function poll(): void {
        pos = player?.position ?? 0;
    }

    function cleanMeta(s: string): string {
        return String(s ?? "")
            .replace(/\[[^\]]*\]/g, "")
            .replace(/\((?:official|music\s*video|lyric\s*video|audio|hd|4k|hq|visualizer|full\s*song|video\s*song)[^)]*\)/gi, "")
            .replace(/\s+/g, " ")
            .trim();
    }

    function parse(lrc: string): list<var> {
        const out = [];
        for (const raw of lrc.split("\n")) {
            const text = raw.replace(/\[[^\]]*\]/g, "").trim();
            const stamp = /\[(\d+):(\d+(?:\.\d+)?)\]/g;   // a line may carry several
            let m;
            while ((m = stamp.exec(raw)) !== null)
                out.push({ t: parseInt(m[1]) * 60 + parseFloat(m[2]), text });
        }
        return out.sort((a, b) => a.t - b.t);
    }

    function apply(entry): void {
        loaded = key;
        lines = entry.lines;
        plain = entry.plain;
        state = entry.lines.length ? "synced" : entry.plain ? "plain" : "none";
    }

    function fetch(): void {
        if (!Config.player.lyrics) {
            state = "off";
            lines = [];
            return;
        }
        if (!player || !player.trackTitle) {
            state = "idle";
            lines = [];
            return;
        }
        const k = key;
        if (cache[k]) {
            apply(cache[k]);
            return;
        }
        state = "loading";
        lines = [];
        const q = [`track_name=${encodeURIComponent(player.trackTitle)}`, `artist_name=${encodeURIComponent(player.trackArtist)}`];
        if (player.trackAlbum)
            q.push(`album_name=${encodeURIComponent(player.trackAlbum)}`);
        if (player.length > 0)
            q.push(`duration=${Math.round(player.length)}`);
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            let entry = { lines: [], plain: "" };
            if (xhr.status === 200) {
                try {
                    const doc = JSON.parse(xhr.responseText);
                    entry = { lines: doc.syncedLyrics ? root.parse(doc.syncedLyrics) : [], plain: doc.plainLyrics ?? "" };
                } catch (e) {
                    console.warn("Lyrics: bad response:", e);
                }
            }
            const copy = Object.assign({}, root.cache);
            copy[k] = entry;
            root.cache = copy;
            if (root.key === k)
                root.apply(entry);
        };
        xhr.open("GET", "https://lrclib.net/api/get?" + q.join("&"));
        xhr.setRequestHeader("User-Agent", "i-shell (quickshell)");
        xhr.send();
    }

    // Strict manual search: tries cleaned metadata + LRCLIB /api/search,
    // rejecting any candidate whose duration differs by more than 3 seconds
    // or lacks synced timestamps (never loads random/out-of-sync lyrics).
    function findStrict(): void {
        if (!player || !player.trackTitle)
            return;
        const k = key;
        const title = cleanMeta(player.trackTitle);
        const artist = cleanMeta(player.trackArtist).split(/[,&]|feat\.?|ft\.?/i)[0].trim();
        const len = player.length ?? 0;
        state = "loading";
        lines = [];

        const q = [`track_name=${encodeURIComponent(title)}`];
        if (artist)
            q.push(`artist_name=${encodeURIComponent(artist)}`);
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            let best = null;
            if (xhr.status === 200) {
                try {
                    const arr = JSON.parse(xhr.responseText);
                    if (Array.isArray(arr)) {
                        for (const item of arr) {
                            if (!item.syncedLyrics)
                                continue;
                            if (len > 0 && item.duration > 0 && Math.abs(item.duration - len) > 3)
                                continue;
                            const parsed = root.parse(item.syncedLyrics);
                            if (parsed.length > 0) {
                                best = { lines: parsed, plain: item.plainLyrics ?? "" };
                                break;
                            }
                        }
                    }
                } catch (e) {}
            }
            if (best) {
                const copy = Object.assign({}, root.cache);
                copy[k] = best;
                root.cache = copy;
                if (root.key === k)
                    root.apply(best);
                Toast.showNotice("Lyrics", "Synced lyrics matched", "lyrics");
            } else {
                if (root.key === k) {
                    root.lines = [];
                    root.plain = "";
                    root.state = "none";
                }
                Toast.showWarning("Lyrics unavailable", "No exact synced match found");
            }
        };
        xhr.open("GET", "https://lrclib.net/api/search?" + q.join("&"));
        xhr.setRequestHeader("User-Agent", "i-shell (quickshell)");
        xhr.send();
    }

    // Strict cover finder via iTunes Search API: matches title, artist, and
    // duration (±6s) before accepting high-res 600x600 artwork.
    function findCover(): void {
        if (!player || !player.trackTitle || coverSearching)
            return;
        const k = key;
        const title = cleanMeta(player.trackTitle);
        const artist = cleanMeta(player.trackArtist).split(/[,&]|feat\.?|ft\.?/i)[0].trim();
        const len = player.length ?? 0;
        const term = (artist ? artist + " " : "") + title;
        coverSearching = true;

        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            root.coverSearching = false;
            let artUrl = "";
            if (xhr.status === 200) {
                try {
                    const doc = JSON.parse(xhr.responseText);
                    const list = doc?.results ?? [];
                    const tLow = title.toLowerCase();
                    let bestScore = -1;
                    for (const r of list) {
                        if (!r.artworkUrl100)
                            continue;
                        const rTitle = String(r.trackName ?? "").toLowerCase();
                        const rArtist = String(r.artistName ?? "").toLowerCase();
                        if (!rTitle.includes(tLow) && !tLow.includes(rTitle))
                            continue;
                        if (len > 0 && r.trackTimeMillis > 0 && Math.abs(r.trackTimeMillis / 1000 - len) > 6)
                            continue;
                        let s = 1;
                        if (rTitle === tLow) s += 3;
                        if (artist && rArtist.includes(artist.toLowerCase())) s += 2;
                        if (s > bestScore) {
                            bestScore = s;
                            artUrl = String(r.artworkUrl100).replace(/100x100bb\./, "600x600bb.");
                        }
                    }
                } catch (e) {}
            }
            if (artUrl !== "") {
                const copy = Object.assign({}, root.coverCache);
                copy[k] = artUrl;
                root.coverCache = copy;
                Toast.showNotice("Cover Art", "Matched album cover", "image");
            } else {
                Toast.showWarning("Cover unavailable", "No exact cover match found");
            }
        };
        xhr.open("GET", "https://itunes.apple.com/search?entity=song&limit=8&term=" + encodeURIComponent(term));
        xhr.send();
    }

    // the index of the line playing at `pos` seconds, -1 before the first
    function indexAt(pos: real): int {
        let k = -1;
        for (let i = 0; i < lines.length && lines[i].t <= pos; i++)
            k = i;
        return k;
    }

    onKeyChanged: debounce.restart()
    onPlayingChanged: playing ? grace.stop() : grace.restart()

    Timer {
        interval: 33
        running: root.deskWanted && root.playing
        repeat: true
        triggeredOnStart: true
        onTriggered: root.poll()
    }

    Connections {
        target: root.player

        function onPostTrackChanged(): void {
            root.pos = 0;
        }
    }

    Timer {
        id: grace

        interval: 1200
    }

    // metadata arrives field by field; ask once it has settled
    Timer {
        id: debounce

        interval: 400
        onTriggered: root.fetch()
    }
}
