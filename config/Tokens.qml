pragma Singleton

import QtQuick
import Quickshell

// Paper / ink / one accent. Every new surface reads its colours, type and
// motion from here; the ink mode is the same system inverted.
Singleton {
    id: root

    readonly property bool ink: Config.appearance.mode === "ink"
    // the Chinese annotations: shown only when appearance.zh is on
    readonly property bool zh: Config.appearance.zh

    // a label with its annotation, "EN · 中文", or the English alone
    function bi(en: string, cn: string): string {
        return zh && cn ? `${en} · ${cn}` : en;
    }

    readonly property color bg: ink ? "#0c0d0f" : "#e4e2dd"
    readonly property color surface: ink ? "#141518" : "#edebe7"
    readonly property color surface2: ink ? "#1a1b1f" : "#f5f4f1"
    readonly property color sunk: ink ? "#08090a" : "#d9d6d0"
    readonly property color fg: ink ? "#ebe9e4" : "#111214"
    readonly property color fg2: ink ? "#bebcb6" : "#3b3b3e"
    readonly property color mute: ink ? "#77756f" : "#85827c"
    readonly property color line: alpha(fg, ink ? 0.09 : 0.1)
    readonly property color line2: alpha(fg, ink ? 0.2 : 0.24)
    readonly property color line3: alpha(fg, ink ? 0.55 : 0.62)
    readonly property color glyph: alpha(fg, ink ? 0.12 : 0.15)
    readonly property color inv: fg
    readonly property color invFg: ink ? "#0c0d0f" : "#efede9"
    readonly property color invMute: alpha(invFg, 0.6)

    readonly property var accents: ({
            lime: "#b9e432",
            cyan: "#22d0e2",
            magenta: "#ff3d81",
            amber: "#ffb21e",
            violet: "#9583ff"
        })
    readonly property color accent: {
        const a = String(Config.appearance.accent ?? "");
        if (/^#[0-9a-fA-F]{6}$/.test(a))
            return a;
        return accents[a] ?? accents.lime;
    }
    readonly property color accentFg: "#111214"
    // accent as text on paper needs ink mixed in to stay readable
    readonly property color accentText: ink ? accent : Qt.tint(accent, Qt.rgba(0.067, 0.071, 0.078, 0.52))

    readonly property color warn: "#ff7a00"
    readonly property color warnBg: "#0b0b0c"
    readonly property color warnFg: "#f2f0eb"

    // type presets fall back to IBM Plex, which install.sh always provides
    readonly property var families: Qt.fontFamilies()
    function pick(list: list<string>): string {
        for (const f of list)
            if (families.includes(f))
                return f;
        return list[list.length - 1];
    }
    readonly property string preset: Config.appearance.type
    readonly property string _plexSansName: Config._plexSans.status === FontLoader.Ready ? Config._plexSans.name : "Fira Sans"
    readonly property string _plexMonoName: Config._plexMonoRegular.status === FontLoader.Ready ? Config._plexMonoRegular.name : "JetBrains Mono"
    readonly property string display: preset === "industrial" ? _plexSansName : preset === "technical" ? pick(["Chakra Petch", "Fira Sans Condensed", _plexSansName]) : pick(["Montserrat", _plexSansName])
    readonly property string body: preset === "industrial" ? _plexSansName : preset === "technical" ? pick(["Chakra Petch", _plexSansName]) : pick(["Montserrat", _plexSansName])
    readonly property string mono: preset === "industrial" ? _plexMonoName : pick(["JetBrains Mono", "JetBrainsMono Nerd Font", _plexMonoName])
    readonly property string cjk: pick(["Noto Sans CJK TC", "Noto Sans TC", "Noto Sans CJK SC", _plexSansName])
    readonly property string icons: Config.iconFontSharp
    readonly property int heavy: preset === "geometric" ? Font.ExtraBold : Font.Bold
    readonly property int bold: preset === "geometric" ? Font.Bold : Font.DemiBold
    readonly property int thin: preset === "industrial" ? Font.Thin : preset === "technical" ? Font.Light : Font.ExtraLight
    readonly property real track: 0.16   // label letter spacing, in em

    // motion: Hyprland's `standard` curve in, `emphasizedAccel` out; nothing overshoots
    readonly property list<real> ease: [0.2, 0, 0, 1, 1, 1]
    readonly property list<real> easeIn: [0.3, 0, 0.8, 0.15, 1, 1]
    // for something crossing a whole area, where `ease` is gone before the
    // eye has caught it: slow away, quick through the middle, a long settle
    readonly property list<real> sweep: [0.5, 0, 0.15, 1, 1, 1]
    function ms(v: real): int {
        return Math.round(v * Config.animSpeed);
    }

    function alpha(c: color, a: real): color {
        return Qt.rgba(c.r, c.g, c.b, a);
    }
}
