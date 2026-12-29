pragma Singleton

import QtQuick

QtObject {
    // The host will bind `mode` and, while in System mode, `effectiveDark` to
    // the platform appearance. Until that integration is installed, System
    // deliberately falls back to dark so startup never flashes a light theme.
    enum AppearanceMode {
        System,
        Light,
        Dark
    }

    property int mode: 0
    property bool effectiveDark: mode !== 1

    // Stable desktop density. Components consume these tokens instead of
    // drifting into slightly different heights, radii and type scales.
    readonly property int compactControlHeight: 30
    readonly property int controlHeight: 34
    readonly property int compactControlRadius: 6
    readonly property int controlRadius: 8
    readonly property int controlIconSize: 18
    readonly property int compactIconSize: 16
    readonly property int controlColorTransitionMs: 100
    readonly property int sectionSpacing: 14
    readonly property int panelPadding: 16
    readonly property int reviewThumbnailEdge: 128
    // Keep fixed chrome legible at the native window scale. Photos, gallery
    // delegates and canvas overlays own their existing text presentation.
    readonly property int controlTextRenderType:
        Qt.platform.os === "osx" ? Text.NativeRendering : Text.QtRendering
    readonly property int fontMicro: 8
    readonly property int fontCaption: 10
    readonly property int fontMeta: 11
    readonly property int fontSection: 12
    readonly property int fontBody: 13
    readonly property int fontSubheading: 14
    readonly property int fontTitle: 16
    readonly property int fontHeading: 18
    readonly property int fontHero: 20

    // Fixed panels share chrome. The workspace provides the other base surface.
    readonly property color window: effectiveDark ? "#121214" : "#f2f2f4"
    readonly property color chrome: effectiveDark ? "#19191b" : "#ffffff"
    readonly property color panel: chrome
    readonly property color panelRaised: effectiveDark ? "#232325" : chrome
    readonly property color panelInset: window
    readonly property color menuSurface: effectiveDark ? "#262628" : chrome
    readonly property color surfaceSubtle: window
    readonly property color surfaceSelected: effectiveDark ? "#2d2d30" : "#ebebee"
    readonly property color surfaceSelectedStrong: effectiveDark ? "#36363a" : "#e4e4e7"
    readonly property color surfaceNeutralSelected: effectiveDark ? "#3d3d42" : "#dedee2"
    readonly property color control: effectiveDark ? "#232325" : chrome
    readonly property color controlQuiet: effectiveDark ? "#252527" : window
    readonly property color actionSurface: surfaceSelected
    readonly property color actionPressedSurface: surfaceSelectedStrong
    readonly property color controlPressed: effectiveDark ? "#303033" : "#eaeaed"
    readonly property color controlQuietPressed: effectiveDark ? "#333336" : "#e7e7ea"
    readonly property color controlPressedStrong: effectiveDark ? "#39393c" : "#dfdfe3"
    readonly property color controlDisabled: effectiveDark ? "#242426" : window
    readonly property color photoCanvas: effectiveDark ? "#090b0d" : "#555a5f"
    readonly property color comparisonCanvas: effectiveDark ? "#08090a" : "#4d5257"
    readonly property color plot: effectiveDark ? "#0b0e11" : "#e8ebee"
    readonly property color transparent: "#00000000"

    // Floating surfaces use elevation. Fixed controls use fill, outline and focus.
    readonly property color buttonSurface: control
    readonly property color buttonGhostHover: effectiveDark ? "#12ffffff" : "#0d19191c"
    readonly property color buttonGhostPressed: effectiveDark ? "#22ffffff" : "#1a19191c"
    readonly property color buttonHoverSurface: Qt.tint(buttonSurface, buttonGhostHover)
    readonly property color buttonPressedSurface: Qt.tint(buttonSurface, buttonGhostPressed)
    readonly property color buttonDisabledSurface: controlDisabled
    readonly property color buttonBorder: borderStrong
    readonly property color focusRing: effectiveDark ? "#b2b2b8" : "#60606a"
    readonly property color shadowSoft: effectiveDark ? "#8a000000" : "#1a18202a"
    readonly property color shadowStrong: effectiveDark ? "#a6000000" : "#30151b24"

    readonly property color tabTrack: controlQuiet
    readonly property color tabTrackBorder: border
    readonly property color tabSelected: effectiveDark ? "#3d3d42" : "#222225"
    readonly property color tabSelectedHover: effectiveDark ? "#49494d" : "#333336"
    readonly property color tabSelectedText: "#ffffff"
    readonly property color tabSelectedIcon: "#e1bf87"

    // Structure and focus
    readonly property color border: effectiveDark ? "#333336" : "#e1e1e4"
    readonly property color borderStrong: effectiveDark ? "#48484d" : "#d5d5da"
    readonly property color borderEmphasis: effectiveDark ? "#636369" : "#aaaab2"
    readonly property color borderDisabled: effectiveDark ? "#2b2b2e" : "#e5e5e8"
    readonly property color imageBorder: effectiveDark ? "#252b32" : "#c9d0d7"
    readonly property color track: effectiveDark ? "#3b4652" : "#d0d6dd"
    readonly property color separatorStrong: effectiveDark ? "#404852" : "#bbc4cd"
    readonly property color previewHudBorder: effectiveDark ? "#45505a" : "#909ba5"
    readonly property color previewCompareDivider: effectiveDark ? "#dce8f2" : "#273746"

    // Text and icons
    readonly property color textPrimary: effectiveDark ? "#f3f3f5" : "#19191c"
    readonly property color textSecondary: effectiveDark ? "#cfcfd4" : "#46464d"
    readonly property color textMuted: effectiveDark ? "#aaaab2" : "#67676f"
    readonly property color textSubtle: effectiveDark ? "#7f8b97" : "#65717d"
    readonly property color textQuiet: effectiveDark ? "#707d89" : "#68737e"
    readonly property color textPending: effectiveDark ? "#6d7781" : "#87919b"
    readonly property color textFaint: effectiveDark ? "#5f6b77" : "#929ba4"
    readonly property color navigationTextDisabled: textDisabled
    readonly property color textDisabled: effectiveDark ? "#77777d" : "#98989f"
    readonly property color textDisabledQuiet: effectiveDark ? "#687480" : "#aab1b9"
    readonly property color textPlaceholder: effectiveDark ? "#97979f" : "#6c6c75"
    readonly property color rawPlaceholderText: effectiveDark ? "#727d88" : "#67727c"

    // Neutral controls leave room for photo labels, status, and color tools.
    readonly property color accent: effectiveDark ? "#d4d4d9" : "#414147"
    readonly property color accentPressed: effectiveDark ? "#bfbfc6" : "#2c2c31"
    readonly property color accentHover: effectiveDark ? "#e5e5e9" : "#34343a"
    readonly property color accentForeground: "#ffffff"
    readonly property color selectionForeground: effectiveDark ? "#15191d" : "#ffffff"
    readonly property color primaryAction: effectiveDark ? "#ededee" : "#19191c"
    readonly property color primaryActionHover: effectiveDark ? "#f8f8fa" : "#333338"
    readonly property color primaryActionPressed: effectiveDark ? "#d5d5da" : "#101012"
    readonly property color primaryActionForeground: effectiveDark ? "#202022" : "#ffffff"
    readonly property color accentHandleBorder: effectiveDark ? "#24262a" : "#5a5e69"
    readonly property color accentSurface: surfaceSelected
    readonly property color accentSurfacePressed: surfaceSelectedStrong
    readonly property color accentSurfaceQuiet: controlQuiet
    readonly property color accentBorder: effectiveDark ? "#757984" : "#989da8"
    readonly property color accentTextMuted: effectiveDark ? "#c6cad3" : "#555a66"
    readonly property color accentTextQuiet: effectiveDark ? "#aab0bc" : "#686e7b"
    readonly property color accentSelectionSurface: effectiveDark ? "#333337" : "#e7e7eb"
    readonly property color accentSelectionText: effectiveDark ? "#f0f0f3" : "#27272c"
    readonly property color sharedNodeBorder: effectiveDark ? "#6f737d" : "#aaafb9"
    readonly property color switchOnSurface: effectiveDark ? "#4b4f59" : "#cfd2d9"
    readonly property color switchOnBorder: effectiveDark ? "#7f8490" : "#8c929e"
    readonly property color switchOffSurface: effectiveDark ? "#2b2c31" : "#e3e5e9"
    readonly property color switchOffBorder: effectiveDark ? "#51545e" : "#a0a4ae"

    // Lightroom-style local color labels. Their identities stay stable across
    // themes while the surrounding focus treatment comes from the controls.
    readonly property color labelRed: effectiveDark ? "#ef787d" : "#d9535d"
    readonly property color labelYellow: effectiveDark ? "#e7c55a" : "#c89a26"
    readonly property color labelGreen: effectiveDark ? "#73c48b" : "#3c9a5d"
    readonly property color labelBlue: effectiveDark ? "#72a9e5" : "#397fca"
    readonly property color labelPurple: effectiveDark ? "#b18ae3" : "#8158bd"

    // Likes use a separate warm color for personal curation.
    readonly property color likeAccent: effectiveDark ? "#e58a91" : "#cd5b65"
    readonly property color likeSurface: effectiveDark ? "#3e292f" : "#f9e7e9"
    readonly property color likeHoverSurface: effectiveDark ? "#4b3037" : "#f4dadd"
    readonly property color likePressedSurface: effectiveDark ? "#593941" : "#eccdd1"

    function colorLabel(label) {
        switch (String(label).toLowerCase()) {
        case "red": return labelRed
        case "yellow": return labelYellow
        case "green": return labelGreen
        case "blue": return labelBlue
        case "purple": return labelPurple
        default: return transparent
        }
    }

    // Status colors
    readonly property color successSurface: effectiveDark ? "#214030" : "#e1f0e6"
    readonly property color successBorder: effectiveDark ? "#609677" : "#5b8e6c"
    readonly property color successText: effectiveDark ? "#a7d2b6" : "#2f6943"
    readonly property color successTextMuted: effectiveDark ? "#9fc7a7" : "#447b55"
    readonly property color savedSurface: effectiveDark ? "#19241f" : "#e8f4ec"
    readonly property color savedBorder: effectiveDark ? "#294436" : "#7fa68c"
    readonly property color savedText: effectiveDark ? "#91bda0" : "#376c49"
    readonly property color readyText: effectiveDark ? "#78a889" : "#3f7853"

    readonly property color dangerSurface: effectiveDark ? "#492a28" : "#f8e5e3"
    readonly property color dangerHoverSurface: effectiveDark ? "#59312e" : "#f3d8d5"
    readonly property color dangerPressedSurface: effectiveDark ? "#673733" : "#ecc8c4"
    readonly property color dangerBorder: effectiveDark ? "#a4645d" : "#b65f56"
    readonly property color dangerText: effectiveDark ? "#e2aaa3" : "#8a3028"
    readonly property color errorText: effectiveDark ? "#d28e82" : "#a43b31"
    readonly property color errorBorder: effectiveDark ? "#8b5148" : "#b8685e"

    readonly property color warningSurface: effectiveDark ? "#3b3324" : "#f8ecd2"
    readonly property color warningBorder: effectiveDark ? "#8f7a54" : "#aa7b21"
    readonly property color warningText: effectiveDark ? "#a99268" : "#76520d"
    readonly property color warningNoticeText: effectiveDark ? "#8f7a54" : "#795817"
    readonly property color currentRevisionSurface: accentSurface
    readonly property color currentRevisionBorder: accentBorder

    // Overlays preserve their original alpha in both appearances.
    readonly property color thumbnailCaptionOverlay: effectiveDark
        ? "#e615181c" : "#e6ffffff"
    readonly property color busyOverlay: effectiveDark ? "#b00c0e10" : "#b0ffffff"
    readonly property color previewHudOverlay: effectiveDark
        ? "#c9181c21" : "#c9ffffff"
    readonly property color previewHudStrongOverlay: effectiveDark
        ? "#d9181c21" : "#d9ffffff"
    // Industry-standard local-mask red. Coverage remains a native R8 alpha
    // texture; this token owns only its presentation tint and opacity.
    readonly property color maskCoverageTint: effectiveDark
        ? "#73ef5660" : "#66df3f4c"

    // Tone curve
    readonly property color curveGrid: effectiveDark ? "#293038" : "#cbd1d7"
    readonly property color curveIdentity: effectiveDark ? "#59636e" : "#7f8993"
    readonly property color curveRed: effectiveDark ? "#ef7772" : "#c44943"
    readonly property color curveGreen: effectiveDark ? "#6dc98a" : "#2f9253"
    readonly property color curveBlue: effectiveDark ? "#75a6ec" : "#3f72c5"

    // Histogram and clipping indicators
    readonly property color histogramFrameBorder: effectiveDark ? "#22282e" : "#c7cdd3"
    readonly property color histogramGrid: effectiveDark
        ? "#3d4e5760" : "#3d53606c"
    readonly property color histogramRedFill: effectiveDark
        ? "#40eb504c" : "#38d83f3b"
    readonly property color histogramGreenFill: effectiveDark
        ? "#3856cf76" : "#3850a966"
    readonly property color histogramBlueFill: effectiveDark
        ? "#454e87ee" : "#40516fc2"
    readonly property color histogramLumaStroke: effectiveDark
        ? "#ebeff3f6" : "#e622282e"
    readonly property color clippingIdleSurface: effectiveDark ? "#161a1e" : "#edf0f3"
    readonly property color shadowClipSurface: effectiveDark ? "#1b2935" : "#e0edf6"
    readonly property color shadowClipBorder: effectiveDark ? "#47657c" : "#6e94ad"
    readonly property color shadowClipText: effectiveDark ? "#88b9dc" : "#386985"
    readonly property color highlightClipSurface: effectiveDark ? "#332421" : "#f5e4e0"
    readonly property color highlightClipBorder: effectiveDark ? "#765048" : "#b77b70"
    readonly property color highlightClipText: effectiveDark ? "#dfa096" : "#934b41"
}
