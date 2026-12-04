pragma Singleton

import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Singleton {
    id: root

    readonly property list<MprisPlayer> players: {
        const seen = {};
        const out = [];
        for (const p of Mpris.players.values) {
            const key = `${p.identity ?? ""}\0${p.trackTitle ?? ""}\0${p.trackArtist ?? ""}`;
            const prev = seen[key];
            if (prev === undefined) {
                seen[key] = out.length;
                out.push(p);
            } else if (p.isPlaying && !out[prev].isPlaying) {
                out[prev] = p;
            }
        }
        return out;
    }
    property MprisPlayer selected: null
    property MprisPlayer lastActive: null
    readonly property MprisPlayer active: players.find(p => p.isPlaying)
        ?? ((selected && players.includes(selected)) ? selected : null)
        ?? ((lastActive && players.includes(lastActive)) ? lastActive : null)
        ?? players.find(p => p.canControl)
        ?? players[0]
        ?? null

    function select(p: MprisPlayer): void {
        selected = p;
        if (p)
            lastActive = p;
    }

    Instantiator {
        model: root.players

        delegate: QtObject {
            required property MprisPlayer modelData

            readonly property bool playing: modelData?.isPlaying ?? false

            Component.onCompleted: {
                if (playing)
                    root.lastActive = modelData;
            }

            onPlayingChanged: {
                if (playing) {
                    root.lastActive = modelData;
                    if (root.selected && root.selected !== modelData)
                        root.selected = null;
                }
            }
        }
    }

    IpcHandler {
        target: "media"

        function playPause(): void {
            if (root.active?.canTogglePlaying)
                root.active.togglePlaying();
        }

        function next(): void {
            if (root.active?.canGoNext)
                root.active.next();
        }

        function previous(): void {
            if (root.active?.canGoPrevious)
                root.active.previous();
        }

        function stop(): void {
            root.active?.stop();
        }
    }
}
