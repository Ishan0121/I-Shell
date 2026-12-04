pragma Singleton

import QtQuick
import Quickshell
import "../services"

// Visual direction tokens. `Config.appearance.style` picks a preset; every
// component reads these instead of hard-coding shape, material or type.
Singleton {
    id: root

    readonly property string style: Config.appearance.style
    readonly property bool rim: style === "rim"
    readonly property bool ledger: style === "ledger"
    readonly property bool capsule: style === "capsule"
    readonly property bool signal: style === "signal"
    readonly property bool poster: style === "poster"
    readonly property bool frame: style === "frame"       // rounded screen frame; panels grow out of it
    readonly property bool lab: style === "lab"           // paper / ink / one accent (Tokens)

    // type
    readonly property string font: lab ? Tokens.body : (capsule || style === "classic") ? "Rubik" : signal ? Tokens.mono : Tokens.body
    readonly property string fontMono: Tokens.mono
    readonly property string fontLabel: lab ? Tokens.mono : (rim || poster) ? Tokens.display : (ledger || signal) ? Tokens.mono : capsule ? "Rubik" : Tokens.body
    readonly property int labelSize: lab ? 10 : signal ? 10 : capsule ? 12 : poster ? 14 : 11
    readonly property int labelWeight: lab ? Font.DemiBold : poster ? Font.Bold : rim ? Font.DemiBold : Font.Medium
    readonly property bool labelUpper: lab ? true : !capsule
    readonly property real labelSpacing: lab ? 1.6 : signal ? 2.4 : rim ? 1.5 : ledger ? 1 : capsule ? 0 : poster ? 0.5 : 1
    readonly property color labelColor: lab ? Tokens.mute : signal ? Colours.tertiary : ledger ? Colours.surfaceVariantText : capsule ? Colours.outline : poster ? Colours.surfaceText : Colours.primary
    readonly property bool labelRuled: lab ? true : ledger || poster  // rule under section labels
    readonly property int labelRuleWidth: lab ? 1 : poster ? 3 : 1
    readonly property color labelRuleColor: lab ? Tokens.line2 : poster ? accent : Colours.outlineVariant
    readonly property bool labelMarker: lab ? true : signal         // small square before the label

    // accent: what "current" looks like
    readonly property color accent: lab ? Tokens.accent : signal ? Colours.tertiary : Colours.primary
    readonly property color accentText: lab ? Tokens.accentFg : signal ? Colours.tertiaryText : Colours.primaryText
    readonly property color activeFill: lab ? Tokens.inv : ledger ? "transparent" : capsule ? Colours.secondaryContainer : poster ? Colours.primaryContainer : Colours.alpha(accent, rim ? 0.11 : signal ? 0.12 : 0.16)
    readonly property color activeText: lab ? Tokens.invFg : capsule ? Colours.surfaceText : poster ? Colours.primaryContainerText : accent
    readonly property color activeIcon: lab ? Tokens.invFg : poster ? Colours.primaryContainerText : accent
    readonly property bool activeBar: lab ? true : rim || ledger    // 2px indicator on the left edge
    readonly property bool activeUnderline: lab ? false : signal
    readonly property bool activePill: lab ? false : capsule

    // surfaces: `appearance.opacity` scales each skin's own panel alpha
    readonly property real panelOpacity: Config.appearance.opacity
    function fade(c: color): color {
        return Colours.alpha(c, c.a * panelOpacity);
    }
    readonly property bool translucent: panelOpacity < 1
    // surface container roles; inside a translucent panel they are tints so
    // the blur stays visible through tiles, chips and fields
    readonly property color container: translucent ? Colours.alpha(Colours.surfaceText, 0.06) : Colours.surfaceContainer
    readonly property color containerHigh: translucent ? Colours.alpha(Colours.surfaceText, 0.1) : Colours.surfaceContainerHigh
    readonly property color containerHighest: translucent ? Colours.alpha(Colours.surfaceText, 0.14) : Colours.surfaceContainerHighest
    readonly property color panel: lab ? Tokens.surface : fade(frame ? Colours.surface : poster ? Colours.surfaceContainerLow : rim ? Colours.alpha(Colours.surfaceContainerLowest, 0.86) : ledger ? Colours.mix(Colours.surfaceContainerLow, Colours.surfaceContainerLowest, 0.4) : capsule ? Colours.alpha(Colours.surfaceContainerLow, 0.96) : signal ? Colours.alpha(Colours.surfaceContainerLowest, 0.72) : Colours.surfaceContainer)
    readonly property color panelRaised: lab ? Tokens.surface2 : translucent ? containerHigh : poster ? Colours.surfaceContainerLowest : ledger ? Colours.surfaceContainer : capsule ? Colours.surfaceContainerHigh : (rim || signal) ? Colours.alpha(Colours.surfaceText, 0.05) : Colours.surfaceContainerHigh
    readonly property color field: lab ? Tokens.surface2 : translucent ? containerHighest : poster ? Colours.surfaceContainerLowest : capsule ? Colours.surfaceContainerHighest : (rim || signal) ? Colours.alpha(Colours.surfaceText, 0.05) : Colours.surfaceContainerHighest
    readonly property int radius: lab ? 0 : rim ? 18 : ledger ? 4 : capsule ? 28 : signal ? 2 : poster ? 6 : frame ? 25 : 20
    readonly property int radiusItem: lab ? 0 : rim ? 10 : ledger ? 0 : capsule ? 14 : signal ? 2 : poster ? 4 : 12
    readonly property int radiusChip: lab ? 0 : (ledger || signal) ? 2 : poster ? 4 : 999
    readonly property int radiusTile: lab ? 0 : rim ? 12 : ledger ? 2 : capsule ? 20 : signal ? 2 : poster ? 6 : 14
    readonly property bool solid: lab ? false : poster                // chips / tiles / bar entries are solid blocks
    readonly property int borderWidth: lab ? 1 : (ledger || signal || rim || style === "classic") ? 1 : 0
    readonly property color borderColor: lab ? Tokens.line2 : signal ? Colours.alpha(Colours.tertiary, 0.18) : rim ? Colours.alpha(Colours.outlineVariant, 0.45) : ledger ? Colours.outlineVariant : Colours.alpha(Colours.outlineVariant, 0.5)
    readonly property bool rimLight: lab ? false : rim                // lit top edge
    readonly property bool cornerTicks: lab ? true : signal          // HUD corner brackets
    readonly property bool outlined: lab ? true : ledger || signal   // chips / tiles drawn as outlines, not fills
    readonly property bool ruledRows: lab ? true : ledger            // dashed dividers between rows
    readonly property bool segmented: lab ? true : signal            // tick-mark sliders and meters
    readonly property int shadow: lab ? 24 : ledger ? 24 : capsule ? 40 : signal ? 0 : poster ? 30 : 28
    readonly property real shadowOpacity: lab ? 0.35 : capsule ? 0.45 : 0.5
    readonly property int padding: lab ? 14 : capsule ? 18 : 14
    readonly property int iconWeight: lab ? 300 : (ledger || signal) ? 300 : capsule ? 500 : poster ? 600 : 400
    readonly property real hoverScale: lab ? 1 : capsule ? 1.08 : 1
    readonly property real popScale: lab ? 1 : (capsule) ? 0.85 : (poster || frame) ? 1 : signal ? 0.98 : 0.92

    // motion: M3 expressive spatial spring for anything that moves or resizes
    readonly property int spatialDuration: lab ? Config.animDuration : frame ? Config.animDurationSlow : Config.animDuration
    readonly property int spatialType: lab ? Easing.BezierSpline : frame ? Easing.BezierSpline : Easing.OutCubic
    readonly property list<real> spatialCurve: lab ? Tokens.ease : [0.38, 1.21, 0.22, 1.0, 1, 1]

    // motion: emphasized decelerate, for something the pointer drags and lets
    // go of — no overshoot, so it coasts to a stop instead of springing back
    readonly property int dragDuration: Math.round(400 * Config.animSpeed)
    readonly property list<real> dragCurve: [0.05, 0.7, 0.1, 1.0, 1, 1]

    // bar
    readonly property bool barTop: Config.bar.position === "top"
    readonly property bool barRight: Config.bar.position === "right"
    readonly property int barWidth: lab ? 320 : Config.bar.width + (ledger ? -4 : (capsule || poster) ? 4 : 0)
    readonly property bool barAlways: !Config.bar.autoHide    // never hides
    readonly property int barMargin: capsule ? 10 : 0           // detached from the screen edge
    readonly property int barSpan: barWidth + barMargin * 2
    readonly property int barRadius: lab ? 0 : capsule ? 24 : rim ? 22 : (ledger || signal || poster || frame) ? 0 : 25
    readonly property color barColor: lab ? Tokens.surface : fade(frame ? Colours.surface : poster ? Colours.surfaceContainerLowest : capsule ? Colours.alpha(Colours.surfaceContainerLow, 0.96) : rim ? Colours.alpha(Colours.surfaceContainerLowest, 0.9) : ledger ? Colours.surfaceContainerLowest : signal ? Colours.alpha(Colours.surfaceContainerLowest, 0.72) : Colours.alpha(Colours.surface, 0.92))
    readonly property bool barEdgeLine: lab ? true : ledger || signal || rim
    readonly property int barItemRadius: lab ? 0 : capsule ? 20 : ledger ? 0 : signal ? 2 : poster ? 4 : 10
    readonly property bool barItemFilled: lab ? true : capsule || poster  // active bar entry is a filled block
    readonly property bool barItemOutlined: lab ? false : signal
}
