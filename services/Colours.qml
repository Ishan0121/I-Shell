pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Singleton {
    id: root

    readonly property string dir: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/scheme`
    property var palette: ({})
    property var meta: ({})
    readonly property bool lab: Config.appearance.style === "lab"
    readonly property bool light: lab ? !Tokens.ink : (meta.mode ?? "dark") === "light"

    // fallbacks let the shell render before the first scheme generation.
    // M3 "on*" roles are exposed as *Text: a property named on<X> resolves
    // as a signal-handler lookup inside JS expressions and reads as black.
    readonly property color background: c("background", "#151312")
    readonly property color surface: c("surface", "#151312")
    readonly property color surfaceDim: c("surfaceDim", "#151312")
    readonly property color surfaceBright: c("surfaceBright", "#3c3838")
    readonly property color surfaceContainerLowest: c("surfaceContainerLowest", "#100e0d")
    readonly property color surfaceContainerLow: c("surfaceContainerLow", "#1e1b1a")
    readonly property color surfaceContainer: c("surfaceContainer", "#221f1e")
    readonly property color surfaceContainerHigh: c("surfaceContainerHigh", "#2c2929")
    readonly property color surfaceContainerHighest: c("surfaceContainerHighest", "#373433")
    readonly property color surfaceVariant: c("surfaceVariant", "#4f4442")
    readonly property color surfaceText: c("onSurface", "#e8e1e0")
    readonly property color surfaceVariantText: c("onSurfaceVariant", "#d3c3c0")
    readonly property color outline: c("outline", "#9c8e8b")
    readonly property color outlineVariant: c("outlineVariant", "#4f4442")
    readonly property color inverseSurface: c("inverseSurface", "#e8e1e0")
    readonly property color inverseSurfaceText: c("inverseOnSurface", "#33302f")
    readonly property color primary: c("primary", "#e1bfb9")
    readonly property color primaryText: c("onPrimary", "#412b27")
    readonly property color primaryContainer: c("primaryContainer", "#7b605b")
    readonly property color primaryContainerText: c("onPrimaryContainer", "#ffded8")
    readonly property color secondary: c("secondary", "#d5c3bf")
    readonly property color secondaryText: c("onSecondary", "#392e2c")
    readonly property color secondaryContainer: c("secondaryContainer", "#534644")
    readonly property color secondaryContainerText: c("onSecondaryContainer", "#c6b5b1")
    readonly property color tertiary: c("tertiary", "#d4c5a8")
    readonly property color tertiaryText: c("onTertiary", "#392f1b")
    readonly property color tertiaryContainer: c("tertiaryContainer", "#71654d")
    readonly property color tertiaryContainerText: c("onTertiaryContainer", "#f4e3c5")
    readonly property color error: c("error", "#ffb4ab")
    readonly property color errorText: c("onError", "#690005")
    readonly property color errorContainer: c("errorContainer", "#93000a")
    readonly property color errorContainerText: c("onErrorContainer", "#ffdad6")
    readonly property color success: c("success", "#b5ccba")
    readonly property color successText: c("onSuccess", "#213528")
    readonly property color scrim: c("scrim", "#000000")

    function c(name: string, fallback: string): color {
        if (lab) {
            const t = labRole(name);
            if (t !== undefined)
                return t;
        }
        const v = root.palette[name];
        return v ? "#" + v : fallback;
    }

    // the lab style maps the M3 roles onto Tokens: selection is inversion,
    // the accent is a marker, never a large fill
    function labRole(name: string): var {
        const T = Tokens;
        switch (name) {
        case "background":
        case "surface":
        case "surfaceDim":
            return T.bg;
        case "surfaceBright":
        case "surfaceVariant":
        case "surfaceContainerHigh":
            return T.surface2;
        case "surfaceContainerLowest":
            return T.sunk;
        case "surfaceContainerLow":
        case "surfaceContainer":
            return T.surface;
        case "surfaceContainerHighest":
            return mix(T.surface2, T.fg, 0.06);
        case "onSurface":
            return T.fg;
        case "onSurfaceVariant":
            return T.fg2;
        case "outline":
            return T.mute;
        case "outlineVariant":
            return mix(T.bg, T.fg, 0.22);
        case "inverseSurface":
        case "primaryContainer":
        case "secondaryContainer":
            return T.inv;
        case "inverseOnSurface":
        case "onPrimaryContainer":
        case "onSecondaryContainer":
        case "onSecondary":
            return T.invFg;
        case "primary":
        case "tertiary":
        case "success":
            return T.accentText;
        case "onPrimary":
        case "onTertiary":
        case "onSuccess":
        case "onTertiaryContainer":
            return T.accentFg;
        case "tertiaryContainer":
            return T.accent;
        case "secondary":
            return T.fg2;
        case "error":
        case "errorContainer":
            return T.warn;
        case "onError":
        case "onErrorContainer":
            return "#111214";
        case "scrim":
            return "#000000";
        }
        return undefined;
    }

    function alpha(base: color, a: real): color {
        return Qt.rgba(base.r, base.g, base.b, a);
    }

    function mix(a: color, b: color, t: real): color {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1);
    }

    // FileView only watches a directory that exists when its path is set; on a
    // fresh machine the first `scheme` run creates it after the shell starts.
    Process {
        command: ["mkdir", "-p", root.dir]
        running: true
        onExited: file.path = root.dir + "/colours.json"
    }

    FileView {
        id: file

        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const doc = JSON.parse(text());
                root.palette = doc.colours ?? {};
                root.meta = doc;
            } catch (e) {
                console.warn("Colours: failed to parse colours.json:", e);
            }
        }
    }
}
