import "root:/theme"
import QtQuick

// WidgetPreview — живе неклікабельне прев'ю віджета для пікера.
// Розмір кореня такий самий, як у віджета на столі: unit × фактор розміру.
// Вбудовані віджети створюються напряму, віджети з реєстру — через Loader
// (той самий підхід, що й у DesktopWidgetsWindow: widgetId + unit).
Item {
    id: root

    property string kind: "clock"
    property real unit: 200

    readonly property bool builtin: WidgetsConfig.isBuiltin(kind)
    readonly property var def: builtin ? null : WidgetRegistry.byId(kind)
    readonly property var factors: WidgetsConfig.sizeFactors(kind)

    implicitWidth: unit * factors[0]
    implicitHeight: unit * factors[1]
    enabled: false

    Loader {
        anchors.fill: parent
        active: root.builtin
        sourceComponent: root.kind === "clock" ? cClock
                       : root.kind === "weather" ? cWeather
                       : root.kind === "media" ? cMedia
                       : root.kind === "resources" ? cResources
                       : root.kind === "calendar" ? cCalendar
                       : root.kind === "todo" ? cTodo
                       : root.kind === "timer" ? cTimer : null
        onLoaded: if (item && item.unit !== undefined)
            item.unit = Qt.binding(function () { return root.unit })
    }

    Loader {
        anchors.fill: parent
        active: !root.builtin && !!root.def
        source: root.def ? "file://" + encodeURI(root.def.qml) : ""
        onLoaded: {
            if (!item) return
            if (item.widgetId !== undefined)
                item.widgetId = Qt.binding(function () { return root.kind })
            if (item.unit !== undefined)
                item.unit = Qt.binding(function () { return root.unit })
        }
    }

    Component { id: cClock; ClockWidget {} }
    Component { id: cWeather; WeatherWidget {} }
    Component { id: cMedia; MediaWidget {} }
    Component { id: cResources; ResourcesWidget {} }
    Component { id: cCalendar; CalendarWidget {} }
    Component { id: cTodo; TodoWidget {} }
    Component { id: cTimer; TimerWidget {} }
}
