pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// Local music directory manager, subfolder/track browser, exclusion persistence,
// and cold-start player (mpv + mpv-mpris + IPC) so added folders & tracks can be
// played, queued next, and controlled via MPRIS.
Singleton {
    id: root

    readonly property string stateDir: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/i-shell`
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    readonly property string pidPath: `${runtimeDir}/i-shell-mpv.pid`
    readonly property string sockPath: `${runtimeDir}/i-shell-mpv.sock`
    readonly property string playlistPath: `${runtimeDir}/i-shell-playlist.m3u`
    readonly property string excludedFilePath: `${runtimeDir}/i-shell-excluded.txt`

    readonly property var dirs: Config.player.musicDirs ?? []
    property var trackCounts: ({})   // dir -> int
    property string activeDir: ""
    property string _manualActiveTrack: ""
    property int _mprisTrackTick: 0
    readonly property string activeTrack: {
        void(_mprisTrackTick);
        const url = String(Players.active?.metadata?.["xesam:url"] ?? "");
        if (url.startsWith("file://")) {
            try {
                let decoded = decodeURIComponent(url.slice(7));
                if (decoded.startsWith("localhost/"))
                    decoded = decoded.slice(9);
                return _norm(decoded);
            } catch (e) {
                return _norm(url.slice(7));
            }
        }
        return _manualActiveTrack;
    }

    // Browser state for the currently opened folder
    property string browseRoot: ""
    property string browseDir: ""
    property var browseSubfolders: []   // [{ name, path }]
    property var browseTracks: []       // [{ name, path }]
    property int _browseSeq: 0

    // Persistent exclusion state & play-next queue
    property bool ready: false
    property var _queuedOps: []
    readonly property var excludedTracks: stateAdapter.excludedTracks ?? []
    readonly property var _excludedSet: {
        const s = ({});
        const list = excludedTracks;
        if (Array.isArray(list)) {
            for (let i = 0; i < list.length; ++i) {
                const n = _norm(list[i]);
                if (n)
                    s[n] = true;
            }
        }
        return s;
    }
    property var upNextQueue: []
    property var _playNextQueue: []
    property var _pendingPlay: null

    signal pickerUnavailable()

    function expand(p: string): string {
        const s = (p || "").trim();
        if (s === "~")
            return Quickshell.env("HOME") || s;
        if (s.startsWith("~/"))
            return (Quickshell.env("HOME") || "") + s.slice(1);
        return s;
    }

    function _norm(p: string): string {
        let s = expand(p);
        if (!s)
            return "";
        s = s.replace(/\/+/g, "/");
        if (s.length > 1 && s.endsWith("/"))
            s = s.slice(0, -1);
        return s;
    }

    function _flushQueued(): void {
        ready = true;
        const raw = Array.isArray(stateAdapter.excludedTracks) ? stateAdapter.excludedTracks : [];
        const map = ({});
        const normalized = [];
        for (let i = 0; i < raw.length; ++i) {
            const n = _norm(raw[i]);
            if (n && map[n] !== true) {
                map[n] = true;
                normalized.push(n);
            }
        }
        const ops = _queuedOps;
        _queuedOps = [];
        for (let i = 0; i < ops.length; ++i) {
            const op = ops[i];
            const n = _norm(op.path);
            if (!n)
                continue;
            if (op.excluded) {
                if (map[n] !== true) {
                    map[n] = true;
                    normalized.push(n);
                }
            } else if (map[n] === true) {
                delete map[n];
                const idx = normalized.indexOf(n);
                if (idx >= 0)
                    normalized.splice(idx, 1);
            }
        }
        stateAdapter.excludedTracks = normalized;
        if (ops.length > 0)
            stateFile.writeAdapter();
    }

    function isExcluded(trackPath: string): bool {
        const n = _norm(trackPath);
        return n ? _excludedSet[n] === true : false;
    }

    function setExcluded(trackPath: string, excluded: bool): void {
        const p = _norm(trackPath);
        if (!p)
            return;
        const wasExcluded = isExcluded(p);
        if (wasExcluded === excluded)
            return;

        const cur = Array.isArray(stateAdapter.excludedTracks) ? stateAdapter.excludedTracks : [];
        const next = [];
        for (let i = 0; i < cur.length; ++i) {
            const n = _norm(cur[i]);
            if (n && n !== p && next.indexOf(n) < 0)
                next.push(n);
        }
        if (excluded)
            next.push(p);

        stateAdapter.excludedTracks = next;
        if (ready) {
            stateFile.writeAdapter();
        } else {
            const q = _queuedOps.slice();
            q.push({ path: p, excluded: excluded });
            _queuedOps = q;
        }

        const name = p.split("/").pop() || p;
        Toast.showNotice(
            "Music Library",
            excluded ? `Excluded: ${name}` : `Included: ${name}`,
            excluded ? "visibility_off" : "playlist_add_check"
        );
    }

    function toggleExclude(trackPath: string): void {
        setExcluded(trackPath, !isExcluded(trackPath));
    }

    function addDir(path: string): void {
        const clean = (path || "").trim();
        if (!clean)
            return;
        const cur = (Config.player.musicDirs ?? []).slice();
        if (!cur.includes(clean)) {
            cur.push(clean);
            Config.setValue("player", "musicDirs", cur);
            refreshCounts();
        }
    }

    function removeDir(path: string): void {
        const cur = (Config.player.musicDirs ?? []).filter(d => d !== path);
        Config.setValue("player", "musicDirs", cur);
        if (browseRoot === path) {
            browseProc.running = false;
            _browseSeq += 1;
            browseRoot = "";
            browseDir = "";
            browseSubfolders = [];
            browseTracks = [];
        }
        refreshCounts();
    }

    function pickDir(): void {
        if (!pickProc.running)
            pickProc.running = true;
    }

    function openFolder(dir: string, rootDir = ""): void {
        const r = rootDir || dir;
        if (browseDir === dir && browseRoot === r && rootDir === "") {
            browseProc.running = false;
            _browseSeq += 1;
            browseRoot = "";
            browseDir = "";
            browseSubfolders = [];
            browseTracks = [];
            return;
        }
        browseProc.running = false;
        _browseSeq += 1;
        const seq = _browseSeq;
        browseRoot = r;
        browseDir = dir;
        browseSubfolders = [];
        browseTracks = [];

        const ex = _norm(dir);
        if (!ex)
            return;
        browseProc.command = [
            "sh", "-c",
            "printf 'SEQ\\t%s\\n' \"$2\"; " +
            "find \"$1\" -mindepth 1 -maxdepth 1 -type d ! -name '.*' 2>/dev/null | sort | sed 's/^/D\\t/'; " +
            "find \"$1\" -mindepth 1 -maxdepth 1 -type f \\( -iname '*.mp3' -o -iname '*.flac' -o -iname '*.ogg' -o -iname '*.opus' -o -iname '*.wav' -o -iname '*.m4a' -o -iname '*.aac' -o -iname '*.wma' \\) 2>/dev/null | sort | sed 's/^/F\\t/'",
            "sh", ex, String(seq)
        ];
        browseProc.running = true;
    }

    function goUp(): void {
        if (!browseDir || _norm(browseDir) === _norm(browseRoot))
            return;
        const parts = browseDir.replace(/\/+$/, "").split("/");
        parts.pop();
        const parent = parts.join("/") || "/";
        if (_norm(parent) === _norm(browseRoot))
            openFolder(browseRoot, browseRoot);
        else
            openFolder(parent, browseRoot);
    }

    function refreshCounts(): void {
        const list = dirs;
        if (!list || list.length === 0) {
            trackCounts = ({});
            return;
        }
        const py = [
            "import os, sys",
            "EXTS = ('.mp3', '.flac', '.ogg', '.opus', '.wav', '.m4a', '.aac', '.wma')",
            "args = sys.argv[1:]",
            "for i in range(0, len(args), 2):",
            "    raw, ex = args[i], args[i + 1]",
            "    cnt = 0",
            "    if os.path.isdir(ex):",
            "        base = 0 if ex == os.sep else ex.rstrip(os.sep).count(os.sep)",
            "        for rd, ds, fs in os.walk(ex):",
            "            if rd.rstrip(os.sep).count(os.sep) - base >= 4:",
            "                ds[:] = []",
            "            for fn in fs:",
            "                if fn.lower().endswith(EXTS):",
            "                    cnt += 1",
            "    print(f'{raw}\\t{cnt}')"
        ].join("\n");
        const cmd = ["python3", "-c", py];
        for (let i = 0; i < list.length; ++i) {
            cmd.push(String(list[i]));
            cmd.push(_norm(String(list[i])));
        }
        countProc.running = false;
        countProc.command = cmd;
        countProc.running = true;
    }

    readonly property string _launchScript: [
        "import os, signal, subprocess, sys, time",
        "EXTS = ('.mp3', '.flac', '.ogg', '.opus', '.wav', '.m4a', '.aac', '.wma')",
        "def norm(p):",
        "    return os.path.normpath(p)",
        "mode, playlist_path, pid_path, sock_path, shuf, loop, target = sys.argv[1:8]",
        "rest = sys.argv[8:]",
        "up_next, excluded, explicit_tracks = [], set(), []",
        "sec = None",
        "for a in rest:",
        "    if a == '--next': sec = 'next'",
        "    elif a == '--excl': sec = 'excl'",
        "    elif a == '--tracks': sec = 'tracks'",
        "    elif sec == 'next': up_next.append(norm(a))",
        "    elif sec == 'excl': excluded.add(norm(a))",
        "    elif sec == 'tracks': explicit_tracks.append(norm(a))",
        "if mode == 'dir':",
        "    found = []",
        "    t_norm = norm(target)",
        "    if os.path.isdir(t_norm):",
        "        base = 0 if t_norm == os.sep else t_norm.rstrip(os.sep).count(os.sep)",
        "        for rd, ds, fs in os.walk(t_norm):",
        "            if rd.rstrip(os.sep).count(os.sep) - base >= 4:",
        "                ds[:] = []",
        "            for fn in fs:",
        "                if fn.lower().endswith(EXTS):",
        "                    found.append(norm(os.path.join(rd, fn)))",
        "    found.sort()",
        "    if not found:",
        "        sys.exit(1)",
        "    filtered = [p for p in found if p not in excluded]",
        "    if not filtered:",
        "        sys.exit(3)",
        "    playlist, seen = [], set()",
        "    for p in up_next:",
        "        if p and p not in seen:",
        "            playlist.append(p)",
        "            seen.add(p)",
        "    for p in filtered:",
        "        if p not in seen:",
        "            playlist.append(p)",
        "            seen.add(p)",
        "else:",
        "    playlist = [p for p in explicit_tracks if p]",
        "    if not playlist:",
        "        sys.exit(1)",
        "def kill_pid(pfile):",
        "    try:",
        "        with open(pfile, 'r', encoding='utf-8') as f:",
        "            pid = int(f.read().strip())",
        "        os.kill(pid, signal.SIGTERM)",
        "        return pid",
        "    except Exception:",
        "        return None",
        "pids = [kill_pid(pid_path), kill_pid('/tmp/i-shell-mpv.pid')]",
        "for pid in pids:",
        "    if pid:",
        "        for _ in range(10):",
        "            try:",
        "                os.kill(pid, 0)",
        "                time.sleep(0.03)",
        "            except OSError:",
        "                break",
        "for stale in (sock_path, '/tmp/i-shell-mpv.pid'):",
        "    try:",
        "        if os.path.exists(stale):",
        "            os.unlink(stale)",
        "    except OSError:",
        "        pass",
        "tmp_pl = playlist_path + '.tmp'",
        "with open(tmp_pl, 'w', encoding='utf-8') as f:",
        "    for p in playlist:",
        "        f.write(p + '\\n')",
        "os.replace(tmp_pl, playlist_path)",
        "cmd = ['mpv', '--no-video', '--no-terminal', '--force-window=no', f'--input-ipc-server={sock_path}']",
        "if os.path.exists('/usr/lib/mpv-mpris/mpris.so') and not os.path.exists('/etc/mpv/scripts/mpris.so') and not os.path.exists(os.path.expanduser('~/.config/mpv/scripts/mpris.so')):",
        "    cmd.append('--script=/usr/lib/mpv-mpris/mpris.so')",
        "if shuf == '1': cmd.append('--shuffle')",
        "if loop == '1': cmd.append('--loop-playlist=inf')",
        "cmd.append(f'--playlist={playlist_path}')",
        "proc = subprocess.Popen(cmd, start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)",
        "with open(pid_path, 'w', encoding='utf-8') as f:",
        "    f.write(str(proc.pid) + '\\n')"
    ].join("\n")

    function _launchMpv(mode: string, target: string, extraArgs: var, shuffle: bool, loop: bool, title: string, icon: string, targetDir: string, targetTrack: string, nextItems: var): void {
        const cmd = [
            "python3", "-c", _launchScript,
            mode,
            playlistPath,
            pidPath,
            sockPath,
            shuffle ? "1" : "0",
            loop ? "1" : "0",
            target
        ].concat(extraArgs);

        const job = {
            cmd: cmd,
            title: title,
            icon: icon,
            targetDir: targetDir,
            targetTrack: targetTrack,
            nextItems: nextItems
        };

        if (playProc.running) {
            _pendingPlay = job;
            return;
        }
        _startPlayJob(job);
    }

    function _startPlayJob(job: var): void {
        playProc.toastTitle = job.title;
        playProc.toastIcon = job.icon;
        playProc.pendingDir = job.targetDir;
        playProc.pendingTrack = job.targetTrack;
        playProc.consumedNext = job.nextItems;
        playProc.command = job.cmd;
        playProc.running = true;
    }

    function playDir(dir: string, shuffle = false, loop = false): void {
        const ex = _norm(dir);
        if (!ex)
            return;
        const nextItems = upNextQueue.slice();
        upNextQueue = [];
        const extra = [];
        if (nextItems.length > 0) {
            extra.push("--next");
            for (let i = 0; i < nextItems.length; ++i)
                extra.push(_norm(nextItems[i]));
        }
        const excl = excludedTracks;
        if (excl.length > 0) {
            extra.push("--excl");
            for (let i = 0; i < excl.length; ++i) {
                const n = _norm(excl[i]);
                if (n)
                    extra.push(n);
            }
        }
        const name = dir.split("/").filter(Boolean).pop() || dir;
        const mode = shuffle ? "Shuffling" : loop ? "Looping" : "Playing";
        _launchMpv("dir", ex, extra, shuffle, loop, `${mode}: ${name}`, shuffle ? "shuffle" : loop ? "repeat" : "music_note", dir, "", nextItems);
    }

    function playTrack(trackPath: string): void {
        const p = _norm(trackPath);
        if (!p)
            return;
        const nextItems = upNextQueue.slice();
        upNextQueue = [];
        const ordered = [p];
        const seen = ({});
        seen[p] = true;
        for (let i = 0; i < nextItems.length; ++i) {
            const q = _norm(nextItems[i]);
            if (q && !seen[q]) {
                ordered.push(q);
                seen[q] = true;
            }
        }
        const idx = browseTracks.findIndex(t => _norm(t.path) === p);
        if (idx >= 0) {
            const wrapped = [...browseTracks.slice(idx + 1), ...browseTracks.slice(0, idx)];
            for (let i = 0; i < wrapped.length; ++i) {
                const wp = _norm(wrapped[i].path);
                if (wp && !seen[wp] && !isExcluded(wp)) {
                    ordered.push(wp);
                    seen[wp] = true;
                }
            }
        }
        const extra = ["--tracks"].concat(ordered);
        const name = p.split("/").pop() || p;
        _launchMpv("track", p, extra, false, false, `Playing: ${name}`, "music_note", activeDir, p, nextItems);
    }

    readonly property string _playNextScript: [
        "import json, socket, sys",
        "sock_path, track_path = sys.argv[1], sys.argv[2]",
        "def send_cmd(sock, buf, cmd, req_id):",
        "    sock.sendall((json.dumps({'command': cmd, 'request_id': req_id}) + '\\n').encode('utf-8'))",
        "    while True:",
        "        while b'\\n' not in buf[0]:",
        "            chunk = sock.recv(4096)",
        "            if not chunk:",
        "                raise EOFError('closed')",
        "            buf[0] += chunk",
        "        line, buf[0] = buf[0].split(b'\\n', 1)",
        "        if not line.strip():",
        "            continue",
        "        msg = json.loads(line.decode('utf-8', 'replace'))",
        "        if msg.get('request_id') == req_id:",
        "            return msg",
        "try:",
        "    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)",
        "    s.settimeout(1.5)",
        "    s.connect(sock_path)",
        "    buf = [b'']",
        "    r_cnt = send_cmd(s, buf, ['get_property', 'playlist-count'], 1)",
        "    r_pos = send_cmd(s, buf, ['get_property', 'playlist-pos'], 2)",
        "    cnt = r_cnt.get('data') if r_cnt.get('error') == 'success' else 0",
        "    pos = r_pos.get('data') if r_pos.get('error') == 'success' else -1",
        "    if isinstance(cnt, int) and cnt > 0 and isinstance(pos, int) and pos >= 0:",
        "        r_load = send_cmd(s, buf, ['loadfile', track_path, 'insert-next'], 3)",
        "        if r_load.get('error') == 'success':",
        "            sys.exit(0)",
        "    sys.exit(2)",
        "except Exception:",
        "    sys.exit(2)"
    ].join("\n")

    function _drainPlayNext(): void {
        if (playNextProc.running || _playNextQueue.length === 0)
            return;
        const nextTrack = _playNextQueue[0];
        _playNextQueue = _playNextQueue.slice(1);
        playNextProc.currentTrack = nextTrack;
        playNextProc.command = ["python3", "-c", _playNextScript, sockPath, nextTrack];
        playNextProc.running = true;
    }

    function playNext(trackPath: string): void {
        const p = _norm(trackPath);
        if (!p)
            return;
        const q = _playNextQueue.slice();
        q.push(p);
        _playNextQueue = q;
        _drainPlayNext();
    }

    Component.onCompleted: {
        Quickshell.execDetached(["mkdir", "-p", stateDir]);
        refreshCounts();
    }

    FileView {
        id: stateFile

        path: root.stateDir + "/music-library.json"
        atomicWrites: true
        printErrors: false
        onLoaded: root._flushQueued()
        onLoadFailed: root._flushQueued()

        adapter: JsonAdapter {
            id: stateAdapter

            property var excludedTracks: []
        }
    }

    Connections {
        target: Config.player

        function onMusicDirsChanged(): void {
            root.refreshCounts();
        }
    }

    Connections {
        target: Players

        function onActiveChanged(): void {
            root._mprisTrackTick += 1;
            if (Players.active === null && !playProc.running)
                root._manualActiveTrack = "";
        }
    }

    Connections {
        target: Players.active

        function onPostTrackChanged(): void {
            root._mprisTrackTick += 1;
        }
    }

    Process {
        id: playProc

        property string toastTitle: ""
        property string toastIcon: "music_note"
        property string pendingDir: ""
        property string pendingTrack: ""
        property var consumedNext: []

        onExited: (code, status) => {
            if (root._pendingPlay !== null) {
                const nextJob = root._pendingPlay;
                root._pendingPlay = null;
                if (consumedNext && consumedNext.length > 0)
                    root.upNextQueue = consumedNext.concat(root.upNextQueue);
                root._startPlayJob(nextJob);
                return;
            }
            if (code === 0) {
                root.activeDir = pendingDir;
                root._manualActiveTrack = pendingTrack;
                Toast.showNotice("Music Library", toastTitle, toastIcon);
            } else {
                if (consumedNext && consumedNext.length > 0)
                    root.upNextQueue = consumedNext.concat(root.upNextQueue);
                if (code === 3)
                    Toast.showWarning("Music Library", "All tracks in folder are excluded");
                else
                    Toast.showWarning("Music Library", "No playable audio files found");
            }
        }
    }

    Process {
        id: playNextProc

        property string currentTrack: ""

        onExited: (code, status) => {
            const p = currentTrack;
            const name = p.split("/").pop() || p;
            if (code === 0) {
                Toast.showNotice("Music Library", `Playing next: ${name}`, "playlist_play");
            } else if (!(Players.active?.isPlaying ?? false) && !playProc.running && root._pendingPlay === null) {
                root.playTrack(p);
            } else {
                const q = root.upNextQueue.slice();
                q.push(p);
                root.upNextQueue = q;
                Toast.showNotice("Music Library", `Queued next: ${name}`, "playlist_play");
            }
            root._drainPlayNext();
        }
    }

    Process {
        id: browseProc

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                let seq = -1;
                const subs = [];
                const trks = [];
                for (let i = 0; i < lines.length; ++i) {
                    const line = lines[i];
                    if (!line)
                        continue;
                    if (line.startsWith("SEQ\t")) {
                        seq = parseInt(line.slice(4));
                        continue;
                    }
                    const kind = line.slice(0, 2);
                    const p = root._norm(line.slice(2));
                    const name = p.split("/").filter(Boolean).pop() || p;
                    if (kind === "D\t")
                        subs.push({ name, path: p });
                    else if (kind === "F\t")
                        trks.push({ name, path: p });
                }
                if (seq !== root._browseSeq)
                    return;
                root.browseSubfolders = subs;
                root.browseTracks = trks;
            }
        }
    }

    Process {
        id: countProc

        stdout: StdioCollector {
            onStreamFinished: {
                const map = {};
                for (const line of text.split("\n")) {
                    const tab = line.indexOf("\t");
                    if (tab > 0)
                        map[line.slice(0, tab)] = parseInt(line.slice(tab + 1)) || 0;
                }
                root.trackCounts = map;
            }
        }
    }

    Process {
        id: pickProc

        command: [
            "sh", "-c",
            "if command -v zenity >/dev/null 2>&1; then exec zenity --file-selection --directory --title='Select Music Folder'; " +
            "elif command -v kdialog >/dev/null 2>&1; then exec kdialog --getexistingdirectory \"$HOME\"; " +
            "elif command -v yad >/dev/null 2>&1; then exec yad --file --directory --title='Select Music Folder'; " +
            "elif command -v qarma >/dev/null 2>&1; then exec qarma --file-selection --directory --title='Select Music Folder'; " +
            "else exit 127; fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const picked = text.trim();
                if (picked)
                    root.addDir(picked);
            }
        }
        onExited: (code, status) => {
            if (code === 127)
                root.pickerUnavailable();
        }
    }
}
