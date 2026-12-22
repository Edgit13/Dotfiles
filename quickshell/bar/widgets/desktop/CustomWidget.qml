import "root:/settings"
import "root:/theme"
import QtQuick

// ==========================================================================
// CustomWidget — база для віджетів з реєстру (вбудована бібліотека, ваші, плагінні).
// Дає ту саму оболонку, що й у вбудованих: форма, фон, колір ролі, дизайн Punktum/Material/Nothing/Linear.
// У своєму Widget.qml просто наслідуйте її й малюйте вміст:
//
//   import qs.theme
//   import qs.widgets.desktop
//   CustomWidget { Text { text: root.opts.title; color: onColor } }
//
// Автоматично доступно:
//   unit         розмір «клітинки» віджета в px (з урахуванням масштабу користувача)
//   widgetId     id з widget.json
//   opts         значення опцій з widget.json (типові + змінені користувачем у Settings → Widgets)
//   onColor      читабельний колір тексту на фоні віджета
//   accentColor  акцент ролі (у Punktum — сірий/зі шпалер, у Nothing — червоний)
//   punktum      true, коли активний дизайн Punktum
//   opt(k, def)  значення однієї опції;  setOpt(k, v) — зберегти значення (переживає перезапуск)
// ==========================================================================
WidgetFrame {
    id: root

    property real unit: 200
    property string widgetId: ""
    kind: widgetId
    readonly property var opts: WidgetRegistry.optionValues(widgetId)
    readonly property bool punktum: Theme.punktum

    function opt(key, fallback) { const v = opts[key]; return v === undefined ? fallback : v }
    function setOpt(key, value) { WidgetsConfig.setOpt(widgetId, key, value) }
}
