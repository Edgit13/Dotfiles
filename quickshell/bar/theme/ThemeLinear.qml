pragma Singleton
import "root:/theme"
import QtQuick
import Quickshell

// ThemeLinear — третій дизайн Edots: "Linear".
//
// Не просто інша шкала радіусів, а власна мова: креслення/приладова панель.
//   • геометрія майже без округлень (0–4 px), 1 px контури замість тіней
//   • глибина = лінія: рамки, кутові засічки, внутрішні лінійки, сітка
//   • підписи — моноширинні, верхнім регістром, з індексами 01/02/03
//   • акцент — з нативного рушія палітри (colors-linear.json), рідко й точно:
//     лінія, засічка, заливка 10%, ніколи не «пігулка»
//   • рух — механічний: короткий, без overshoot, з wipe/scan замість scale
//
// Вмикається: Settings → Вигляд → Дизайн → Linear (theme.design = "linear").
Singleton {
    id: root

    readonly property bool active: ThemeSettings.linear
    readonly property bool dark: ThemeSettings.resolvedDark
    readonly property real k: ThemeSettings.uiScale

    // ─────────────────────────────── геометрія ───────────────────────────────
    // Свідомо дрібна шкала: лінія має відчуватись, а не округлюватись.
    readonly property var corners: ({
        none: 0, xs: 1, sm: 2, md: 3, lg: 4, xl: 6, xxl: 10
    })
    readonly property int hairline: 1
    readonly property int bracket: Math.round(6 * k)      // довжина кутової засічки
    readonly property bool showTicks: true                // поділки на слайдері/лінійці
    readonly property bool showGrid: true                 // фонова сітка
    readonly property int tick: Math.round(4 * k)         // дрібна поділка
    readonly property int tickGap: Math.round(4 * k)
    readonly property int gutter: Math.round(10 * k)

    // ─────────────────────────────── лінії ───────────────────────────────
    readonly property real outlineOpacity: dark ? 0.36 : 0.30
    readonly property real ruleOpacity:    dark ? 0.15 : 0.13
    readonly property real gridOpacity:    dark ? 0.060 : 0.050
    readonly property real tickOpacity:    dark ? 0.58 : 0.46
    readonly property real ghostOpacity:   dark ? 0.075 : 0.060

    // ─────────────────────────────── колір ───────────────────────────────
    readonly property color ink:        ThemeColors.fgSurface
    readonly property color muted:      ThemeColors.fgSurfaceVariant
    readonly property color faint:      alpha(ThemeColors.fgSurface, 0.72)
    readonly property color line:       alpha(ThemeColors.outline, outlineOpacity)
    readonly property color rule:       alpha(ThemeColors.outlineVariant, ruleOpacity)
    readonly property color grid:       alpha(ThemeColors.outlineVariant, gridOpacity)
    readonly property color tickColor:  alpha(ThemeColors.outline, tickOpacity)
    readonly property color ghost:      alpha(ThemeColors.fgSurface, ghostOpacity)
    readonly property color accent:     ThemeColors.primary
    readonly property color accentInk:  ThemeColors.fgPrimary
    readonly property color accentWash: alpha(ThemeColors.primary, dark ? 0.10 : 0.08)
    readonly property color accentLine: alpha(ThemeColors.primary, 0.45)
    readonly property color signal:     ThemeColors.tertiary
    readonly property color ok:         ThemeColors.success
    readonly property color warn:       ThemeColors.warning
    readonly property color bad:        ThemeColors.error
    readonly property color panel:      ThemeColors.surface
    readonly property color raised:     ThemeColors.surfaceContainerLow
    readonly property color sunken:     ThemeColors.surfaceContainerLowest
    readonly property color inverse:    ThemeColors.inverseSurface
    readonly property color onInverse:  ThemeColors.inverseOnSurface

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    function dim(c, a) { return alpha(c, a) }
    function index(n) {
        const s = String(n)
        return s.length < 2 ? "0" + s : s
    }
    function code(s) { return String(s === undefined || s === null ? "" : s) }
    function ticks(n) {
        const out = []
        for (let i = 0; i < n; i++) out.push(i)
        return out
    }

    // ─────────────────────── схема кольорів ───────────────────────
    // wall — вміст colors-linear.json (palette.py). Ролі беремо з нього, якщо
    // він відповідає поточній темі (dark/light); прогалини добудовує Tonal.
    function makeScheme(dark, wall, seed) {
        const base = ThemeTonal.makeScheme(seed, dark)
        if (!wall || typeof wall.primary !== "string" || wall.dark !== dark) return base
        for (const k in base) {
            const v = wall[k]
            if (typeof v === "string" && v.charAt(0) === "#") base[k] = v
        }
        return base
    }

    // ─────────────────────── нативна палітра / асоціації ───────────────────────
    // colors-linear.json пише palette.py: mood, variant, associations.
    readonly property var assoc: (ThemeColors.linearWall && ThemeColors.linearWall.associations)
        ? ThemeColors.linearWall.associations : ({})
    function assocOf(role) {
        const a = assoc ? assoc[role] : null
        return (a && a.name) ? a : ({ name: "—", temperature: "neutral", keywords: [] })
    }
    readonly property string accentName:        assocOf("primary").name
    readonly property string accentTemperature: assocOf("primary").temperature
    readonly property string accentKeywords:    (assocOf("primary").keywords || []).join(" · ")
    readonly property string mood:              ThemeColors.linearWall && ThemeColors.linearWall.mood ? ThemeColors.linearWall.mood : "quiet neutral"
    readonly property string variant:           ThemeColors.linearWall && ThemeColors.linearWall.variant ? ThemeColors.linearWall.variant : "tonal"
    readonly property string seed:              ThemeColors.linearWall && ThemeColors.linearWall.seed ? ThemeColors.linearWall.seed : ThemeSettings.accent

    // ─────────────────────────────── типографіка ───────────────────────────────
    readonly property var micro:       ThemeTypography.micro
    readonly property var microStrong: ThemeTypography.microStrong
    readonly property var data:        ThemeTypography.data
    readonly property var dataLarge:   ThemeTypography.dataLarge
    readonly property var readout:     ThemeTypography.readout
    readonly property var readoutLarge: ThemeTypography.readoutLarge

    // ─────────────────────────────── рух ───────────────────────────────
    // Механіка: короткі імпульси, жодного spring/overshoot.
    readonly property var _ms: ({
        press: 60, hover: 90, state: 120, enter: 180, exit: 110,
        morph: 180, wipe: 200, scan: 800, fade: 140
    })
    function ms(role) {
        if (!ThemeSettings.animations) return 0
        const base = _ms[role] !== undefined ? _ms[role] : 160
        return Math.max(0, Math.round(base / ThemeSettings.animationSpeed))
    }
    readonly property var curveOut: [0.0, 0.0, 0.2, 1.0, 1, 1]
    readonly property var curveIn:  [0.4, 0.0, 1.0, 1.0, 1, 1]
    readonly property var curveStd: [0.2, 0.0, 0.0, 1.0, 1, 1]

    // ─────────────────────────────── дрібні хелпери ───────────────────────────────
    // Підпис у стилі «01 / CLOCK». Використовується в барах і картках.
    function label(indexValue, text) {
        const i = (indexValue === undefined || indexValue === null || indexValue === "")
            ? "" : root.index(indexValue) + "  "
        return i + code(text)
    }
    // Відсоток для метрів: 0..1 → 0..100 без зайвих нулів.
    function percent(v) { return Math.round(Math.max(0, Math.min(1, v)) * 100) }
}
