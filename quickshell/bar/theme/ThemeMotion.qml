pragma Singleton
import "root:/theme"
import QtQuick
import Quickshell

// ThemeMotion — M3 Expressive motion: spatial (з overshoot) та effects (без), ролі руху.
// Поважає: Animations on/off, Expressive Motion, Animation Speed, Reduce Motion.
//   Behavior on width { MotionAnimation { role: "morph" } }
//   Behavior on color { MotionColorAnimation { role: "hover" } }
Singleton {
    id: root

    readonly property bool enabled: ThemeSettings.animations
    readonly property bool reduced: ThemeSettings.reduceMotion
    readonly property bool expressive: ThemeSettings.expressiveMotion && !reduced && !ThemeSettings.nothing && !ThemeSettings.linear && !ThemeSettings.punktum
    readonly property bool linear: ThemeSettings.linear
    readonly property bool punktum: ThemeSettings.punktum
    readonly property real speed: ThemeSettings.animationSpeed

    // cubic-bezier: [x1, y1, x2, y2, 1, 1]
    function curve(name) {
        // Linear: механіка. Жодного overshoot; короткий розгін і різке гальмування,
        // щоб рух читався як перемикання приладу, а не як «пружна гума».
        if (linear || punktum) {      // Punktum: теж без overshoot, але в спокійному темпі
            switch (name) {
            case "standard":             return [0.2, 0, 0, 1, 1, 1]
            case "standardDecelerate":   return [0, 0, 0.2, 1, 1, 1]
            case "standardAccelerate":   return [0.4, 0, 1, 1, 1, 1]
            case "emphasizedDecelerate": return [0, 0, 0.2, 1, 1, 1]
            case "emphasizedAccelerate": return [0.4, 0, 1, 1, 1, 1]
            case "spatialFast":          return [0.2, 0, 0, 1, 1, 1]
            case "spatialDefault":       return [0.2, 0, 0, 1, 1, 1]
            case "spatialSlow":          return [0.2, 0, 0, 1, 1, 1]
            case "effectsFast":          return [0.4, 0, 0.2, 1, 1, 1]
            case "effectsDefault":       return [0.4, 0, 0.2, 1, 1, 1]
            case "effectsSlow":          return [0.4, 0, 0.2, 1, 1, 1]
            default:                     return [0.2, 0, 0, 1, 1, 1]
            }
        }
        switch (name) {
        // M3 standard / emphasized
        case "standard":             return [0.2, 0, 0, 1, 1, 1]
        case "standardDecelerate":   return [0, 0, 0, 1, 1, 1]
        case "standardAccelerate":   return [0.3, 0, 1, 1, 1, 1]
        case "emphasizedDecelerate": return [0.05, 0.7, 0.1, 1, 1, 1]
        case "emphasizedAccelerate": return [0.3, 0, 0.8, 0.15, 1, 1]
        // M3 Expressive spatial (overshoot) — fallback на standard без Expressive Motion
        case "spatialFast":    return expressive ? [0.42, 1.67, 0.21, 0.90, 1, 1] : [0.2, 0, 0, 1, 1, 1]
        case "spatialDefault": return expressive ? [0.38, 1.21, 0.22, 1.00, 1, 1] : [0.2, 0, 0, 1, 1, 1]
        case "spatialSlow":    return expressive ? [0.39, 1.29, 0.35, 0.98, 1, 1] : [0.2, 0, 0, 1, 1, 1]
        // M3 Expressive effects (без overshoot: колір/opacity)
        case "effectsFast":    return [0.31, 0.94, 0.34, 1, 1, 1]
        case "effectsDefault": return [0.34, 0.80, 0.34, 1, 1, 1]
        case "effectsSlow":    return [0.34, 0.88, 0.34, 1, 1, 1]
        default:               return [0.2, 0, 0, 1, 1, 1]
        }
    }

    // ролі: ms — базова тривалість, spatial — чи це рух/форма (reduce motion → миттєво)
    readonly property var _roles: ({
        enter:       { ms: 400, spatial: false, curve: "emphasizedDecelerate" },
        exit:        { ms: 200, spatial: false, curve: "emphasizedAccelerate" },
        expand:      { ms: 500, spatial: true,  curve: "spatialDefault" },
        collapse:    { ms: 350, spatial: true,  curve: "standard" },
        morph:       { ms: 500, spatial: true,  curve: "spatialDefault" },
        move:        { ms: 350, spatial: true,  curve: "spatialFast" },
        // морф поверхонь: БЕЗ overshoot (тіло не виходить за межі вікна — інакше композитор його обрізає)
        morphIn:     { ms: 460, spatial: true,  curve: "emphasizedDecelerate" },
        morphOut:    { ms: 300, spatial: true,  curve: "standard" },
        // контент усередині морфу: з'являється м'яко, зникає майже миттєво
        contentIn:   { ms: 320, spatial: false, curve: "emphasizedDecelerate" },
        contentOut:  { ms: 110, spatial: false, curve: "standardAccelerate" },
        press:       { ms: 100, spatial: false, curve: "standard" },
        hover:       { ms: 150, spatial: false, curve: "effectsFast" },
        stateChange: { ms: 200, spatial: false, curve: "effectsDefault" },
        fade:        { ms: 300, spatial: false, curve: "effectsSlow" },
        // Linear: лінія, що проходить/проявляється (hover-підкреслення, scan-смуга)
        wipe:        { ms: 280, spatial: false, curve: "effectsDefault" },
        scan:        { ms: 800, spatial: false, curve: "standard" }
    })

    function scaled(ms, spatial) {
        if (!enabled) return 0
        if (reduced) return spatial ? 0 : Math.min(ms, 100)
        // Linear: усе швидше й без «дихання» — 45% від M3-тривалості.
        const factor = linear ? 0.45 : punktum ? 1.15 : 1
        return Math.max(60, Math.round(ms * factor / speed))
    }
    function _role(role) { return _roles[role] || _roles.stateChange }
    function duration(role) { const r = _role(role); return scaled(r.ms, r.spatial) }
    function curveFor(role) { return curve(_role(role).curve) }
}
