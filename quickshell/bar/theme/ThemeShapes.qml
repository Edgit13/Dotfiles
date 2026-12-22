pragma Singleton
import "root:/theme"
import QtQuick
import Quickshell

// ThemeShapes — corner scale + ролі компонентів. Corner Style: material | expressive | rounded.
// radius(name, h) обмежує радіус висотою (h/2), щоб не було артефактів.
Singleton {
    id: root

    readonly property string style: ThemeSettings.linear ? "linear"
        : ThemeSettings.nothing ? "nothing"
        : ThemeSettings.punktum ? "punktum" : ThemeSettings.cornerStyle
    readonly property bool linear: ThemeSettings.linear
    readonly property bool punktum: ThemeSettings.punktum
    readonly property real k: ThemeSettings.uiScale
    readonly property real full: linear ? token("xs") : 9999
    readonly property bool pixel: style === "pixel"

    readonly property var _tables: ({
        // Linear: майже прямі кути — лінія важливіша за округлення.
        linear:     { none: 0, xs: 1, sm: 2, md: 3, lg: 4, xl: 6, xxl: 10 },
        // Pixel (Android 16): картки 28, діалоги 28, списки «connected» 28 / 4, пігулки скрізь
        pixel:      { none: 0, xs: 4, sm: 12, md: 20, lg: 28, xl: 32, xxl: 48 },
        material:   { none: 0, xs: 4, sm: 8,  md: 12, lg: 16, xl: 28, xxl: 48 },
        expressive: { none: 0, xs: 4, sm: 8,  md: 16, lg: 24, xl: 36, xxl: 56 },
        rounded:    { none: 0, xs: 8, sm: 14, md: 20, lg: 28, xl: 40, xxl: 64 },
        nothing:    ThemeNothing.corners,
        punktum:    ThemePunktum.corners
    })

    function token(name) {
        if (name === "full") return full
        const t = _tables[style] || _tables.pixel
        return t[name] !== undefined ? Math.round(t[name] * k) : 0
    }
    function radius(name, h) {
        const r = token(name)
        return h > 0 ? Math.min(r, h / 2) : r
    }

    // scale
    readonly property real none: 0
    readonly property real xs: token("xs")
    readonly property real sm: token("sm")
    readonly property real md: token("md")
    readonly property real lg: token("lg")
    readonly property real xl: token("xl")
    readonly property real xxl: token("xxl")

    // ролі (M3E: різні форми для різних компонентів; pressed — морф у менший радіус)
    // Linear: усе — майже прямокутник; різниця між ролями 0–4 px, не пігулки.
    readonly property real button: linear ? token("xs") : full
    readonly property real buttonPressed: linear ? token("none") : punktum ? token("lg") : token("md")
    readonly property real iconButton: linear ? token("xs") : full
    readonly property real iconButtonPressed: linear ? token("none") : punktum ? token("lg") : token("md")
    readonly property real chip: linear ? token("xs") : punktum ? full : pixel ? token("md") : token("sm")
    readonly property real field: linear ? token("xs") : punktum ? token("md") : pixel ? token("lg") : token("xs")
    readonly property real card: linear ? token("sm") : punktum ? token("lg") : pixel ? token("lg") : token("md")
    readonly property real cardLarge: linear ? token("md") : punktum ? token("xl") : pixel ? token("xl") : token("lg")
    readonly property real menu: linear ? token("sm") : punktum ? token("md") : token("md")
    readonly property real tooltip: linear ? token("xs") : punktum ? token("sm") : pixel ? token("sm") : token("xs")
    readonly property real dialog: linear ? token("lg") : punktum ? token("xl") : pixel ? token("lg") : token("xl")
    readonly property real sheet: linear ? token("xl") : punktum ? token("xxl") : pixel ? token("xl") : token("xxl")
    readonly property real listItem: linear ? token("none") : punktum ? token("md") : pixel ? token("lg") : token("md")
    readonly property real listEdge: linear ? token("sm") : punktum ? token("lg") : token("lg")     // перший/останній елемент згрупованого списку
    readonly property real listInner: linear ? token("none") : punktum ? token("sm") : token("xs")    // внутрішні елементи (connected list)
    readonly property real navItem: linear ? token("xs") : full
    readonly property real slider: linear ? full : full
    readonly property real switchShape: linear ? full : full
    readonly property real badge: linear ? token("none") : full

    // bar / morph-поверхні: pill → expanded → dialog
    readonly property real island: linear ? token("sm") : full
    readonly property real islandExpanded: linear ? token("md") : token("xl")
    readonly property real islandDialog: linear ? token("lg") : token("xxl")
}
