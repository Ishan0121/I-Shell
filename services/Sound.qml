pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "../config"

// Sound feedback service for notifications, volume steps, and shell actions.
// Uses QtMultimedia when installed and falls back to pw-play / paplay.
Singleton {
    id: root

    property bool multimediaAvailable: false
    property string cliPlayer: ""   // "pw-play" | "paplay" | ""
    property var localSounds: ({})
    property var freedesktopSounds: ({})
    property var activePlayers: ({})
    property int activeCount: 0

    property double lastNotifMs: 0
    property double lastVolumeMs: 0
    property double lastActionMs: 0

    readonly property bool available: multimediaAvailable || cliPlayer !== ""

    QtObject {
        id: container
    }

    Component.onCompleted: {
        try {
            const test = Qt.createQmlObject(`
                import QtQuick
                import QtMultimedia
                Item {}
            `, root, "MultimediaProbe");
            if (test) {
                multimediaAvailable = true;
                test.destroy();
            }
        } catch (e) {
            multimediaAvailable = false;
        }
        probeProc.running = true;
    }

    Process {
        id: probeProc

        command: [
            "sh", "-c",
            'command -v pw-play >/dev/null && echo "pw-play" || { command -v paplay >/dev/null && echo "paplay" || echo ""; }; ' +
            'ls -1 "$1" 2>/dev/null | sed "s/^/L:/"; ' +
            'ls -1 /usr/share/sounds/freedesktop/stereo 2>/dev/null | sed "s/^/F:/"',
            "_", Quickshell.shellDir + "/assets/sounds"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                root.cliPlayer = (lines[0] ?? "").trim();
                const loc = {};
                const fd = {};
                for (let i = 1; i < lines.length; i++) {
                    const l = lines[i].trim();
                    if (l.startsWith("L:"))
                        loc[l.slice(2)] = true;
                    else if (l.startsWith("F:"))
                        fd[l.slice(2)] = true;
                }
                root.localSounds = loc;
                root.freedesktopSounds = fd;
            }
        }
    }

    function resolvePath(soundName: string): string {
        const s = (soundName || "").trim();
        if (!s)
            return "";
        if (s.startsWith("file://"))
            return s.slice(7);
        if (s.startsWith("/"))
            return s;
        if (s.includes("/"))
            return `${Quickshell.shellDir}/${s}`;
        if (localSounds[s])
            return `${Quickshell.shellDir}/assets/sounds/${s}`;
        if (freedesktopSounds[s])
            return `/usr/share/sounds/freedesktop/stereo/${s}`;
        return `/usr/share/sounds/freedesktop/stereo/${s}`;
    }

    function playFile(soundName: string, volume = 1.0): void {
        if (!Config.sounds.enabled || !available)
            return;
        const path = resolvePath(soundName);
        if (!path)
            return;

        const v = Math.max(0.0, Math.min(1.0, volume * Config.sounds.volume));
        if (v <= 0.005)
            return;

        if (multimediaAvailable && activeCount < 6) {
            if (_playQtMultimedia(path, v))
                return;
        }
        _playCli(path, v);
    }

    function _playCli(path: string, volume: real): void {
        if (cliPlayer === "pw-play") {
            Quickshell.execDetached(["pw-play", "--volume", volume.toFixed(2), path]);
        } else if (cliPlayer === "paplay") {
            const paVol = Math.max(0, Math.min(65536, Math.round(volume * 65536)));
            Quickshell.execDetached(["paplay", `--volume=${paVol}`, path]);
        }
    }

    function _playQtMultimedia(path: string, volume: real): bool {
        const escaped = path.replace(/\\/g, "\\\\").replace(/"/g, '\\"');
        const idKey = `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`;
        const qml = `
            import QtQuick
            import QtMultimedia
            MediaPlayer {
                property string playerKey: "${idKey}"
                property string filePath: "${escaped}"
                property real vol: ${volume}
                property var onDone: null
                source: "file://${escaped}"
                loops: 1
                audioOutput: AudioOutput {
                    volume: ${volume}
                }
                onErrorOccurred: (err, msg) => {
                    if (onDone)
                        onDone(playerKey, this, true, filePath, vol);
                }
                onPlaybackStateChanged: state => {
                    if (state === MediaPlayer.StoppedState && onDone)
                        onDone(playerKey, this, false, "", 0);
                }
            }
        `;
        try {
            const p = Qt.createQmlObject(qml, container, "Sfx_" + idKey);
            if (!p)
                return false;
            p.onDone = (k, obj, err, sPath, v) => root._onPlayerDone(k, obj, err, sPath, v);
            activePlayers[idKey] = p;
            activeCount = Object.keys(activePlayers).length;
            p.play();
            return true;
        } catch (e) {
            return false;
        }
    }

    function _onPlayerDone(key: string, player, errored: bool, path: string, volume: real): void {
        if (activePlayers[key]) {
            delete activePlayers[key];
            activeCount = Object.keys(activePlayers).length;
        }
        if (player)
            player.destroy();
        if (errored && path)
            _playCli(path, volume);
    }

    function playNotification(urgency, appName = ""): void {
        if (!Config.sounds.enabled || !Config.sounds.notifications)
            return;
        if (Config.sounds.muteInDnd && Notifs.quiet)
            return;

        const excluded = Config.sounds.excludedApps ?? [];
        const appLower = (appName || "").toLowerCase();
        if (appLower && excluded.some(x => String(x).toLowerCase() === appLower))
            return;

        const now = Date.now();
        if (now - lastNotifMs < 350)
            return;
        lastNotifMs = now;

        let sound = Config.sounds.normalSound;
        let scale = 1.0;
        if (urgency === NotificationUrgency.Critical) {
            sound = Config.sounds.criticalSound || Config.sounds.normalSound;
            scale = 1.0;
        } else if (urgency === NotificationUrgency.Low) {
            sound = Config.sounds.lowSound || Config.sounds.normalSound;
            scale = 0.75;
        }
        playFile(sound, Config.sounds.notificationVolume * scale);
    }

    function playVolume(currentVolume = 1.0): void {
        if (!Config.sounds.enabled || !Config.sounds.volumeFeedback)
            return;
        if (Config.sounds.muteInDnd && Notifs.quiet)
            return;

        const now = Date.now();
        if (now - lastVolumeMs < 90)
            return;
        lastVolumeMs = now;

        // Keep feedback clearly audible at low volumes without getting harsh at high volumes
        const scaled = Math.max(0.25, Math.min(1.0, currentVolume));
        playFile(Config.sounds.volumeSound, Config.sounds.volumeFeedbackVolume * scaled);
    }

    function playAction(kind = "action"): void {
        if (!Config.sounds.enabled || !Config.sounds.actions)
            return;
        if (Config.sounds.muteInDnd && Notifs.quiet && kind !== "shutter")
            return;

        const now = Date.now();
        if (now - lastActionMs < 120)
            return;
        lastActionMs = now;

        let file = Config.sounds.actionSound;
        let vol = 0.85;
        if (kind === "shutter") {
            file = Config.sounds.shutterSound;
            vol = 0.9;
        } else if (kind === "warning" || kind === "error") {
            file = Config.sounds.warningSound;
            vol = kind === "error" ? 1.0 : 0.85;
        } else if (kind === "wipe") {
            file = freedesktopSounds["trash-empty.oga"] ? "trash-empty.oga" : Config.sounds.actionSound;
            vol = 0.75;
        } else if (kind === "login" || kind === "unlock") {
            file = freedesktopSounds["service-login.oga"] ? "service-login.oga" : Config.sounds.actionSound;
            vol = 0.7;
        } else if (kind === "lock") {
            file = freedesktopSounds["service-logout.oga"] ? "service-logout.oga" : Config.sounds.actionSound;
            vol = 0.65;
        } else if (kind === "copy") {
            file = freedesktopSounds["complete.oga"] ? "complete.oga" : Config.sounds.actionSound;
            vol = 0.55;
        }
        playFile(file, vol);
    }

    IpcHandler {
        target: "sound"

        function play(name: string): void {
            root.playFile(name, 1.0);
        }

        function test(): void {
            root.playFile(Config.sounds.normalSound, Config.sounds.notificationVolume);
        }

        function toggle(): void {
            Config.setValue("sounds", "enabled", !Config.sounds.enabled);
        }

        function enable(): void {
            Config.setValue("sounds", "enabled", true);
        }

        function disable(): void {
            Config.setValue("sounds", "enabled", false);
        }

        function isEnabled(): bool {
            return Config.sounds.enabled;
        }
    }
}
