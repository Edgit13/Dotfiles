pragma Singleton
import Quickshell
import QtQuick

// SettingsPages — єдине джерело порядку та видимості сторінок Settings.
// Навігація, пошук і сторінка Settings → Settings користуються одним списком.
// Невідомі/повторні назви в pageOrder ігноруються; нові сторінки з Schema
// автоматично з'являються в кінці. Сторінку налаштувань приховати не можна.
Singleton {
    id: root

    readonly property var hidden: {
        const v = Settings.get("settings", "hiddenPages")
        return Array.isArray(v) ? v : []
    }

    // Усі сторінки у вибраному порядку, включно з прихованими — для редактора.
    readonly property var editable: {
        const order = Settings.get("settings", "pageOrder")
        const byName = {}
        for (let i = 0; i < Schema.pages.length; i++)
            byName[Schema.pages[i].name] = Schema.pages[i]
        const seen = {}
        const out = []
        const requested = Array.isArray(order) ? order : []
        for (let i = 0; i < requested.length; i++) {
            const name = requested[i]
            if (typeof name === "string" && byName[name] && !seen[name]) {
                seen[name] = true
                out.push(byName[name])
            }
        }
        for (let i = 0; i < Schema.pages.length; i++) {
            const name = Schema.pages[i].name
            if (!seen[name]) {
                seen[name] = true
                out.push(Schema.pages[i])
            }
        }
        return out
    }

    // Видимі сторінки в порядку навігації та пошуку.
    readonly property var list: editable.filter(p => root.isVisible(p.name))

    function isVisible(name) {
        if (name === "page.settings") return true
        return hidden.indexOf(name) < 0
    }

    function indexOf(name) {
        for (let i = 0; i < list.length; i++)
            if (list[i].name === name) return i
        return -1
    }

    function has(name) { return indexOf(name) >= 0 }

    function setVisible(name, visible) {
        if (name === "page.settings") return
        const next = hidden.filter(n => n !== name)
        if (!visible) next.push(name)
        Settings.set("settings", "hiddenPages", next)
    }

    function move(name, delta) {
        const names = editable.map(p => p.name)
        const from = names.indexOf(name)
        const to = from + delta
        if (from < 0 || to < 0 || to >= names.length) return
        const tmp = names[from]
        names[from] = names[to]
        names[to] = tmp
        Settings.set("settings", "pageOrder", names)
    }

    function reset() {
        Settings.setMany("settings", { pageOrder: [], hiddenPages: [] })
    }
}
