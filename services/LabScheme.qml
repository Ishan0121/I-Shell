pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// Keeps everything outside the shell on the lab look: when paper/ink or the
// accent changes, `scheme set --name lab` re-renders the terminal palette,
// GTK 3/4 (Nautilus and other libadwaita apps), Qt (qt6ct), hyprlock and the
// Hyprland border colours. Open terminals get the new palette as OSC
// sequences. Hyprland's borders are set at once with `hyprctl eval`; the new
// hypr/scheme/current.lua then also makes Hyprland auto-reload its config,
// as any scheme change always has. On start the scheme is brought in line if
// it was left on something else.
Singleton {
    id: root

    readonly property bool lab: Config.appearance.style === "lab"
    readonly property string mode: Config.appearance.mode === "ink" ? "dark" : "light"
    readonly property string accent: Config.appearance.accent
    readonly property string key: `${lab}/${mode}/${accent}`
    // the same values scheme's LAB table writes as border / borderInactive
    readonly property string border: (Config.appearance.mode === "ink" ? "ebe9e4" : "111214")
    readonly property string borderInactive: (Config.appearance.mode === "ink" ? "3a3a3b" : "b3b1ad")

    function apply(): void {
        if (!lab)
            return;
        if (render.running) {
            again = true;
            return;
        }
        const schemeBin = Quickshell.shellDir + "/bin/scheme";
        const push = Quickshell.env("DOTFILES_NESTED") ? "" : ` && seq="\${XDG_CACHE_HOME:-$HOME/.cache}/scheme/sequences.txt" && for pt in /dev/pts/[0-9]*; do [ -w "$pt" ] && timeout 0.2 cp "$seq" "$pt" 2>/dev/null; done; true`;
        render.command = ["sh", "-c", `"$0" set --name lab --flavour "$1" --mode "$2" >/dev/null${push}`, schemeBin, accent, mode];
        render.running = true;
        if (Config.appearance.syncWmBorders) {
            if (Compositor.isUmbriel) {
                Quickshell.execDetached(["umbriel", "config", "set", "colors.border.focused", `"#${border}ff"`]);
                Quickshell.execDetached(["umbriel", "config", "set", "colors.border.unfocused", `"#${borderInactive}ff"`]);
            } else if (Compositor.isHyprland) {
                Quickshell.execDetached(["hyprctl", "keyword", "general:col.active_border", `rgb(${border})`]);
                Quickshell.execDetached(["hyprctl", "keyword", "general:col.inactive_border", `rgb(${borderInactive})`]);
            }
        }
    }

    property bool again: false

    onKeyChanged: debounce.restart()
    Component.onCompleted: check.running = true

    Timer {
        id: debounce

        interval: 250
        onTriggered: root.apply()
    }

    Process {
        id: render

        onExited: code => {
            if (code !== 0)
                console.warn("LabScheme: scheme set failed with", code);
            if (root.again) {
                root.again = false;
                root.apply();
            }
        }
    }

    // left on another scheme (or another accent) since the last session
    Process {
        id: check

        command: [Quickshell.shellDir + "/bin/scheme", "get", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let s = {};
                try {
                    s = JSON.parse(text);
                } catch (e) {}
                if (root.lab && (s.name !== "lab" || s.flavour !== root.accent || s.mode !== root.mode))
                    root.apply();
            }
        }
    }
}
