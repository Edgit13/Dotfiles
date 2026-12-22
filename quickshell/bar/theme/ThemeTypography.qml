pragma Singleton
import "root:/theme"
import QtQuick
import Quickshell

// ThemeTypography — M3 type scale (display/headline/title/body/label × L/M/S).
// Використання: font.family/pixelSize/weight/letterSpacing + lineHeight (див. ThemedText.qml).
Singleton {
    id: root

    readonly property real k: ThemeSettings.uiScale

    function _pick(list) {
        try {
            const fams = Qt.fontFamilies()
            for (let i = 0; i < list.length; i++)
                if (fams.indexOf(list[i]) >= 0) return list[i]
        } catch (e) {}
        return list[0]
    }
    readonly property bool nothing: ThemeSettings.nothing
    readonly property bool linear: ThemeSettings.linear
    readonly property bool punktum: ThemeSettings.punktum
    // Pixel: Google Sans (Flex) → Roboto Flex; без них — як раніше
    readonly property string sans: nothing ? ThemeNothing.sans
        : punktum ? ThemePunktum.sans
        : linear ? _pick(["IBM Plex Sans", "Inter", "Roboto", "Noto Sans", "Cantarell"])
        : ThemeSettings.cornerStyle === "pixel"
            ? _pick(["Google Sans Flex", "Google Sans", "Google Sans Text", "Product Sans", "Roboto Flex", "Inter", "Roboto", "Noto Sans", "Cantarell"])
            : _pick(["SF Pro Display", "Inter", "Roboto", "Noto Sans", "Cantarell"])
    readonly property string mono: nothing ? ThemeNothing.mono
        : punktum ? ThemePunktum.mono
        : linear ? _pick(["JetBrainsMono Nerd Font", "JetBrains Mono", "IBM Plex Mono", "SF Mono", "monospace"])
        : _pick(["SF Mono", "JetBrainsMono Nerd Font", "JetBrains Mono", "monospace"])
    // dot-matrix (лише Nothing; в Material = звичайний sans)
    readonly property string dot:  nothing ? ThemeNothing.dot : punktum ? ThemePunktum.dot : sans
    // Punktum: широкий display-шрифт для заголовків
    readonly property string display: punktum ? ThemePunktum.display : sans
    readonly property string icons: "Material Symbols Rounded"

    // size / line-height / weight / tracking (px, M3 spec) × uiScale
    function _t(size, line, weight, tracking, family, caps) {
        const upper = !!caps && nothing
        return {
            caps: upper,
            family: family || sans,
            size: Math.round(size * k),
            line: Math.round(line * k),
            weight: weight,
            emphasizedWeight: Math.min(weight + 200, 700),   // M3 Expressive: emphasized варіант
            tracking: (upper && linear ? Math.max(tracking, 1.1) : tracking) * k
        }
    }

    readonly property var displayLarge:  punktum ? _t(48, 54, 900, -2.0, display) : _t(57, 64, 400, nothing ? 1 : -0.25, nothing ? dot : sans)
    readonly property var displayMedium: punktum ? _t(38, 44, 900, -1.6, display) : _t(45, 52, 400, nothing ? 1 : 0, nothing ? dot : sans)
    readonly property var displaySmall:  punktum ? _t(30, 36, 900, -1.2, display) : _t(36, 44, 400, nothing ? 1 : 0, nothing ? dot : sans)
    readonly property var headlineLarge:  punktum ? _t(26, 32, 800, -1.0, display) : _t(32, 40, 400, 0)
    readonly property var headlineMedium: punktum ? _t(22, 28, 800, -0.8, display) : _t(28, 36, 400, 0)
    readonly property var headlineSmall:  punktum ? _t(19, 26, 800, -0.6, display) : _t(24, 32, 400, 0)
    readonly property var titleLarge:  _t(22, 28, 400, 0)
    readonly property var titleMedium: _t(16, 24, 500, 0.15)
    readonly property var titleSmall:  _t(14, 20, 500, 0.1)
    readonly property var bodyLarge:  _t(16, 24, 400, 0.5)
    readonly property var bodyMedium: _t(14, 20, 400, 0.25)
    readonly property var bodySmall:  _t(12, 16, 400, 0.4)
    readonly property var labelLarge:  _t(14, 20, 500, nothing ? 0.8 : linear ? 0.1 : 0.1, nothing ? mono : sans, true)
    readonly property var labelMedium: _t(12, 16, 500, nothing ? 1.0 : linear ? 0.1 : 0.5, nothing ? mono : sans, true)
    readonly property var labelSmall:  _t(11, 16, 500, nothing ? 1.2 : linear ? 0.1 : 0.5, nothing ? mono : sans, true)

    // Linear: приладова типографіка — мікро-підписи, індекси, показники.
    // micro — «01 / CLOCK», кнопки, секції (10 px, широкий трекінг)
    // data — числа, адреси, метрики (tabular)
    readonly property var micro:        linear ? _t(10, 14, 600, 1.6, mono) : _t(10, 14, 600, 1.0, mono, true)
    readonly property var microStrong:  linear ? _t(11, 14, 700, 1.8, mono) : _t(11, 14, 700, 1.2, mono, true)
    readonly property var data:         _t(13, 18, 500, linear ? 0.1 : 0, mono)
    readonly property var dataLarge:    _t(18, 24, 400, linear ? 0.1 : 0, mono)
    readonly property var readout:      _t(30, 32, 300, linear ? -0.4 : 0, mono)
    readonly property var readoutLarge: _t(46, 48, 200, linear ? -1.0 : 0, mono)

    // моно (годинник, числа): tabular-вигляд
    readonly property var monoLarge:  _t(22, 28, (nothing || punktum) ? 400 : 500, 0, (nothing || punktum) ? dot : mono)
    readonly property var monoMedium: _t(14, 20, 500, 0, mono)
    readonly property var monoSmall:  _t(12, 16, 500, 0, mono)

    // годинник у барі: у Nothing — dot-matrix (мін. ~18px, щоб точки читались)
    readonly property var clockBar: nothing ? _t(18, 22, 400, 0.5, dot)
        : punktum ? _t(18, 22, 700, 0.6, dot)
        : linear ? _t(13, 18, 500, 0.7, mono)
        : _t(14, 20, 500, 0, mono)

    // іконки (Material Symbols Rounded — єдиний icon pack)
    readonly property int iconXS: Math.round(16 * k)
    readonly property int iconS:  Math.round(20 * k)
    readonly property int iconM:  Math.round(24 * k)
    readonly property int iconL:  Math.round(32 * k)
    readonly property int iconXL: Math.round(40 * k)
}
