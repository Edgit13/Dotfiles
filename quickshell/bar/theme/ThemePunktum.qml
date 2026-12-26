pragma Singleton
import "root:/theme"
import "root:/states"
import QtQuick
import Quickshell

// ThemePunktum — четвертий дизайн Edots: "Punktum". Усе складається з крапок.
//
// Два варіанти (theme.design):
//   punktum           — монохром: чорний, графіт, світло-сірий. Жодного кольору.
//   punktum-extended  — той самий каркас, але нейтралі підфарбовуються, а акценти
//                       беруться зі шпалер (colors.json / colors-linear.json).
//
// Мова дизайну:
//   • пігулки та м'які картки без рамок, глибина — тональна + дуже тиха тінь
//   • крапка — єдиний декоративний елемент: растр на фоні, крапкові індикатори,
//     dot-matrix цифри (Doto), напіврастрове поле на екранах очікування
//   • шрифти: Unbounded (заголовки), Onest (текст), IBM Plex Mono (підписи), Doto (цифри)
//   • рух повільний і спокійний, без overshoot
// Вмикається: Settings → Вигляд → Дизайн → Punktum / Punktum (extended).
Singleton {
    id: root

    readonly property bool active: ThemeSettings.punktum
    readonly property bool extended: ThemeSettings.punktumExtended
    readonly property bool dark: ThemeSettings.resolvedDark
    readonly property real k: ThemeSettings.uiScale

    // ---- «сила дизайну»: full / balanced / light (theme.punktumPower) ----
    // Для слабких ПК. Режим розвантаження шелла (ReliefState) завжди штовхає в light.
    //   full      — усе: розмиття шпалер, два шари растру, живе поле, фактури, анімації
    //   balanced  — крупніший растр, один шар, ~20 к/с, на локскріні шпалери зменшені й без розмиття
    //   light     — статичні крапки, без розмиття, тіней, фактур та анімацій; на локскріні без шпалер
    readonly property string power: ReliefState.effects ? "light" : ThemeSettings.punktumPower
    readonly property bool lite: power === "light"
    readonly property bool mid: power === "balanced"
    readonly property bool blur: power === "full"
    readonly property bool textures: !lite
    readonly property bool animated: !lite
    readonly property bool twoLayers: power === "full"
    // Поступове малювання: крапки з'являються потроху (від центра до країв) за кілька кадрів,
    // щоб GUI-потік не стояв, поки малюється поле чи фактура. Бюджет — мс на кадр.
    readonly property bool progressive: ThemeSettings.punktumProgressive
    readonly property bool lockBand: ThemeSettings.punktumLock === "band"      // стиль локскріну без крапок
    readonly property real dotBudgetMs: !progressive ? 1000000 : lite ? 2.5 : mid ? 4 : 6
    readonly property int fieldInterval: mid ? 50 : 33
    readonly property real fieldCellScale: lite ? 1.8 : mid ? 1.4 : 1.0

    // ---- шрифти (перший наявний у системі) ----
    function _pick(list) {
        try {
            const fams = Qt.fontFamilies()
            for (let i = 0; i < list.length; i++)
                if (fams.indexOf(list[i]) >= 0) return list[i]
        } catch (e) {}
        return list[list.length - 1]
    }
    readonly property string display: _pick(["Unbounded", "Onest", "Inter", "Roboto", "Noto Sans", "sans-serif"])
    readonly property string sans:    _pick(["Onest", "Inter", "Roboto", "Noto Sans", "Cantarell", "sans-serif"])
    readonly property string mono:    _pick(["IBM Plex Mono", "JetBrains Mono", "JetBrainsMono Nerd Font", "SF Mono", "monospace"])
    readonly property string dot:     _pick(["Doto", "Ndot57", "NDot57", "DotGothic16", "IBM Plex Mono", "monospace"])

    // ---- крапки ----
    readonly property int dotSize: Math.max(2, Math.round(3 * k))
    readonly property int dotGap: Math.max(3, Math.round(4 * k))
    readonly property int dotPitch: dotSize + dotGap
    readonly property real dotOff: dark ? 0.16 : 0.14          // «вимкнена» крапка
    readonly property real dotOn: 1.0
    readonly property real texture: extended ? 0.10 : 0.07      // прозорість растру на панелях
    readonly property int texturePitch: Math.round(22 * k)

    // ---- форма ----
    readonly property var corners: ({ none: 0, xs: 8, sm: 14, md: 20, lg: 24, xl: 32, xxl: 48 })

    // ---- рух (мс): спокійний ----
    readonly property var _ms: ({ press: 100, hover: 160, state: 220, enter: 320, exit: 180, morph: 280, fade: 300, loader: 1100 })
    function ms(role) {
        if (!ThemeSettings.animations || lite) return 0
        const base = _ms[role] !== undefined ? _ms[role] : 200
        return Math.max(0, Math.round(base / ThemeSettings.animationSpeed))
    }

    // ---- кольорові ролі для крапкових віджетів ----
    readonly property color ink:      ThemeColors.fgSurface
    readonly property color muted:    ThemeColors.fgSurfaceVariant
    readonly property color faint:    ThemeColors.outline
    readonly property color paper:    ThemeColors.surface
    readonly property color card:     ThemeColors.surfaceContainerLow
    readonly property color raised:   ThemeColors.surfaceContainerHigh
    readonly property color accent:   ThemeColors.primary
    readonly property color accentInk: ThemeColors.fgPrimary
    readonly property color accent2:  extended ? ThemeColors.tertiary : ThemeColors.secondary
    readonly property color line:     alpha(ThemeColors.fgSurface, dark ? 0.10 : 0.12)
    readonly property color lineStrong: alpha(ThemeColors.fgSurface, dark ? 0.24 : 0.28)

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // Кількість крапок для індикатора за значенням 0..1
    function lit(value, count) { return Math.round(Math.max(0, Math.min(1, value)) * count) }

    // ---- схема кольорів (формат ThemeTonal.makeScheme) ----
    // ext      — варіант extended; seedHex/seed2Hex — кольори зі шпалер (primary / tertiary)
    function makeScheme(dark, ext, seedHex, seed2Hex) {
        const T = ThemeTonal
        let h = 285, h2 = 285, nc = 1.4, pc = 0, tc = 0
        if (ext && seedHex) {
            const s = T.hexToLch(seedHex)
            if (s.c >= 8) {               // сірі шпалери лишаються сірими
                h = s.h
                pc = Math.max(34, Math.min(s.c, 62))
                nc = 2.2 + pc * 0.07
                h2 = (h + 42) % 360
                tc = pc * 0.82
                if (seed2Hex) {
                    const t2 = T.hexToLch(seed2Hex)
                    if (t2.c >= 8) { h2 = t2.h; tc = Math.max(30, Math.min(t2.c, 58)) }
                }
            }
        }
        const N  = function (t) { return T.tone(h, nc, t) }
        const NV = function (t) { return T.tone(h, nc * 2.2, t) }
        const P  = function (t) { return T.tone(h, pc, t) }
        const S  = function (t) { return T.tone(h, pc * 0.28 + nc, t) }
        const Q  = function (t) { return T.tone(h2, tc, t) }
        const E  = function (t) { return T.tone(28, ext ? 58 : 44, t) }
        const G  = function (t) { return T.tone(150, ext ? 42 : 30, t) }
        const W  = function (t) { return T.tone(82, ext ? 56 : 42, t) }
        const c = ext && pc > 0

        if (dark) return {
            primary: P(c ? 78 : 92), onPrimary: c ? P(16) : N(6),
            primaryContainer: c ? P(28) : N(23), onPrimaryContainer: c ? P(90) : N(92),
            secondary: c ? S(70) : N(62), onSecondary: N(8),
            secondaryContainer: c ? S(24) : N(18), onSecondaryContainer: N(88),
            tertiary: c ? Q(78) : N(78), onTertiary: c ? Q(16) : N(8),
            tertiaryContainer: c ? Q(28) : N(21), onTertiaryContainer: c ? Q(90) : N(90),
            error: E(76), onError: E(18), errorContainer: E(26), onErrorContainer: E(90),
            success: G(76), onSuccess: G(16), successContainer: G(26), onSuccessContainer: G(90),
            warning: W(78), onWarning: W(16), warningContainer: W(26), onWarningContainer: W(90),
            background: N(4.5), onBackground: N(93), surface: N(4.5), onSurface: N(93),
            surfaceVariant: N(18), onSurfaceVariant: N(72),
            surfaceDim: N(4.5), surfaceBright: N(22),
            surfaceContainerLowest: N(3), surfaceContainerLow: N(8), surfaceContainer: N(10.5),
            surfaceContainerHigh: N(14), surfaceContainerHighest: N(19),
            outline: NV(46), outlineVariant: NV(22),
            inverseSurface: N(92), inverseOnSurface: N(10), inversePrimary: P(c ? 40 : 8), surfaceTint: P(c ? 78 : 92),
            shadow: "#000000", scrim: "#000000"
        }
        return {
            primary: P(c ? 42 : 7), onPrimary: c ? P(99) : N(95),
            primaryContainer: c ? P(88) : N(84), onPrimaryContainer: c ? P(10) : N(8),
            secondary: c ? S(38) : N(36), onSecondary: N(97),
            secondaryContainer: c ? S(86) : N(83), onSecondaryContainer: N(12),
            tertiary: c ? Q(46) : N(40), onTertiary: c ? Q(99) : N(96),
            tertiaryContainer: c ? Q(88) : N(80), onTertiaryContainer: c ? Q(12) : N(10),
            error: E(42), onError: E(98), errorContainer: E(90), onErrorContainer: E(12),
            success: G(38), onSuccess: G(98), successContainer: G(90), onSuccessContainer: G(12),
            warning: W(42), onWarning: W(98), warningContainer: W(90), onWarningContainer: W(12),
            background: N(90), onBackground: N(8), surface: N(90), onSurface: N(8),
            surfaceVariant: N(85), onSurfaceVariant: N(36),
            surfaceDim: N(86), surfaceBright: N(97),
            surfaceContainerLowest: N(98), surfaceContainerLow: N(95), surfaceContainer: N(93.5),
            surfaceContainerHigh: N(91.5), surfaceContainerHighest: N(87),
            outline: NV(56), outlineVariant: NV(78),
            inverseSurface: N(9), inverseOnSurface: N(94), inversePrimary: P(c ? 78 : 92), surfaceTint: P(c ? 42 : 7),
            shadow: "#000000", scrim: "#000000"
        }
    }
}
