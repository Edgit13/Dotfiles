pragma Singleton
import "root:/theme"
import QtQuick
import Quickshell

// ThemeLinear — третій дизайн Edots: "Linear".
//
// Ідея: інженерна, лінійна естетика замість м'яких пігулок.
//   • майже прямі кути (2–6 px) і 1px контури замість тіней
//   • плоскі поверхні; глибина передається лінією, а не розмиттям
//   • підписи — моноширинні, верхнім регістром, з широким трекінгом
//   • акцент і семантика беруться з нативного рушія палітри
//     (colors-linear.json), а не з matugen: власні асоціації кольорів
//
// Вмикається: Settings → Вигляд → Дизайн → Linear (theme.design = "linear").
Singleton {
    id: root

    readonly property bool active: ThemeSettings.linear

    // ---- геометрія ----
    // Свідомо дрібна шкала: лінія має відчуватись, а не округлюватись.
    readonly property var corners: ({
        none: 0, xs: 2, sm: 4, md: 6, lg: 10, xl: 14, xxl: 20
    })

    readonly property int hairline: 1
    readonly property real outlineOpacity: 0.34      // 1px контур
    readonly property real ruleOpacity: 0.18         // внутрішні лінійки
    readonly property real gridOpacity: 0.055        // фонова сітка
    readonly property real tickOpacity: 0.55         // поділки/індикатори

    // ---- схема ----
    // wall — розпарсений colors-linear.json (camelCase, генерує palette.py).
    // Якщо файлу ще немає або dynamicColor вимкнено — будуємо з акценту.
    function makeScheme(dark, wall, accent) {
        const seed = (accent && String(accent).charAt(0) === "#") ? accent : "#8aa0b8"
        const base = ThemeTonal.makeScheme(seed, dark)
        if (!wall || typeof wall.primary !== "string")
            return base

        const roles = {}
        for (const key in base) {
            roles[key] = base[key]
            // palette.py пише camelCase; на випадок старого snake_case —
            // читаємо обидва варіанти.
            if (typeof wall[key] === "string" && wall[key].charAt(0) === "#") {
                roles[key] = wall[key]
            } else {
                const snake = key.replace(/[A-Z]/g, function (m) { return "_" + m.toLowerCase() })
                if (typeof wall[snake] === "string" && wall[snake].charAt(0) === "#")
                    roles[key] = wall[snake]
            }
        }
        // info є в нативній схемі, але не в ThemeTonal.
        if (typeof wall.info === "string" && wall.info.charAt(0) === "#") roles.info = wall.info
        if (typeof wall.onInfo === "string" && wall.onInfo.charAt(0) === "#") roles.onInfo = wall.onInfo
        if (typeof wall.infoContainer === "string" && wall.infoContainer.charAt(0) === "#") roles.infoContainer = wall.infoContainer
        if (typeof wall.onInfoContainer === "string" && wall.onInfoContainer.charAt(0) === "#") roles.onInfoContainer = wall.onInfoContainer
        return roles
    }
}
