import "root:/states"
import "root:/theme"
import "root:/services"
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

// DesktopWidgetsWindow — шар Background на кожному моніторі.
// Віджети або в авто-кластері вибраного кута, або вільно (позиція користувача); клік повз них проходить крізь.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    visible: WidgetsConfig.enabled && !ReliefState.hidden("widgets")
             && (WidgetsConfig.monitor === "" || WidgetsConfig.monitor === (screen ? screen.name : ""))
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "edots-widgets"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }

    mask: Region {
        item: cluster
        Region { item: clockSlot.visible ? clockSlot : null }
        Region { item: weatherSlot.visible ? weatherSlot : null }
        Region { item: mediaSlot.visible ? mediaSlot : null }
        Region { item: resourcesSlot.visible ? resourcesSlot : null }
        Region { item: calendarSlot.visible ? calendarSlot : null }
        Region { item: todoSlot.visible ? todoSlot : null }
        Region { item: timerSlot.visible ? timerSlot : null }
        Region { item: dyn0.visible ? dyn0 : null }
        Region { item: dyn1.visible ? dyn1 : null }
        Region { item: dyn2.visible ? dyn2 : null }
        Region { item: dyn3.visible ? dyn3 : null }
        Region { item: dyn4.visible ? dyn4 : null }
        Region { item: dyn5.visible ? dyn5 : null }
        Region { item: dyn6.visible ? dyn6 : null }
        Region { item: dyn7.visible ? dyn7 : null }
        Region { item: dyn8.visible ? dyn8 : null }
        Region { item: dyn9.visible ? dyn9 : null }
        Region { item: dyn10.visible ? dyn10 : null }
        Region { item: dyn11.visible ? dyn11 : null }
        Region { item: dyn12.visible ? dyn12 : null }
        Region { item: dyn13.visible ? dyn13 : null }
        Region { item: dyn14.visible ? dyn14 : null }
        Region { item: dyn15.visible ? dyn15 : null }
        Region { item: toolbar.visible ? toolbar : null }
        Region { item: menuCatcher.visible ? menuCatcher : null }
        Region { item: menu.visible ? menu : null }
    }

    readonly property real unit: Theme.components.dp(200) * WidgetsConfig.scale

    // вільні віджети (вище авто-кластера, щоб не ховалися під ним)
    Item { id: freeLayer; anchors.fill: parent; z: 1 }

    // авто-кластер
    GridLayout {
        id: cluster

        readonly property string a: WidgetsConfig.anchor
        readonly property bool atLeft: a.endsWith("left")
        readonly property bool atRight: a.endsWith("right")
        readonly property bool atTop: a.startsWith("top")
        readonly property bool atBottom: a.startsWith("bottom")
        readonly property real m: WidgetsConfig.margin

        x: atLeft ? m : atRight ? win.width - width - m : (win.width - width) / 2
        y: atTop ? m : atBottom ? win.height - height - m : (win.height - height) / 2
        columns: WidgetsConfig.arrange === "column" ? 1 : WidgetsConfig.arrange === "grid" ? 2 : 4
        rowSpacing: WidgetsConfig.spacing
        columnSpacing: WidgetsConfig.spacing
        opacity: WidgetsConfig.opacity
    }

    WidgetSlot {
        id: clockSlot
        kind: "clock"; layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: WidgetsConfig.clockStyle === "bold" ? 1.7 : 1
        hFactor: WidgetsConfig.clockStyle === "bold" ? 0.7 : 1
        visible: WidgetsConfig.clockEnabled
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        ClockWidget { anchors.fill: parent; unit: clockSlot.contentUnit }
    }
    WidgetSlot {
        id: weatherSlot
        kind: "weather"; layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: WidgetsConfig.weatherStyle === "glance" ? 1.9 : WidgetsConfig.weatherStyle === "compact" ? 1.3 : 1
        hFactor: WidgetsConfig.weatherStyle === "glance" ? 0.62 : WidgetsConfig.weatherStyle === "compact" ? 0.5 : 1
        visible: WidgetsConfig.weatherEnabled
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        WeatherWidget { anchors.fill: parent; unit: weatherSlot.contentUnit }
    }
    WidgetSlot {
        id: mediaSlot
        kind: "media"; layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: WidgetsConfig.mediaStyle === "art" ? 2.0 : 1.7
        hFactor: WidgetsConfig.mediaStyle === "art" ? 0.72 : 1
        visible: WidgetsConfig.mediaEnabled && (WidgetsConfig.editing || !WidgetsConfig.mediaHideIdle || MediaService.has)
        opacity: free ? WidgetsConfig.opacity : 1
        Layout.columnSpan: WidgetsConfig.arrange === "grid" ? 2 : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        MediaWidget { anchors.fill: parent; unit: mediaSlot.contentUnit }
    }
    WidgetSlot {
        id: resourcesSlot
        kind: "resources"; layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: WidgetsConfig.resourcesStyle === "bars" ? 1.5 : 1
        hFactor: WidgetsConfig.resourcesStyle === "bars" ? 0.8 : 1
        visible: WidgetsConfig.resourcesEnabled
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        ResourcesWidget { anchors.fill: parent; unit: resourcesSlot.contentUnit }
    }
    WidgetSlot {
        id: calendarSlot
        kind: "calendar"; layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: 1.5
        hFactor: 1.25
        visible: WidgetsConfig.calendarEnabled
        opacity: free ? WidgetsConfig.opacity : 1
        Layout.columnSpan: WidgetsConfig.arrange === "grid" ? 2 : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        CalendarWidget { anchors.fill: parent; unit: calendarSlot.contentUnit }
    }
    WidgetSlot {
        id: todoSlot
        kind: "todo"; layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: 1.45
        hFactor: 1.0
        visible: WidgetsConfig.todoEnabled
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        TodoWidget { anchors.fill: parent; unit: todoSlot.contentUnit }
    }
    WidgetSlot {
        id: timerSlot
        kind: "timer"; layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: 1.25
        hFactor: 0.85
        visible: WidgetsConfig.timerEnabled
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        TimerWidget { anchors.fill: parent; unit: timerSlot.contentUnit }
    }

    // ---- пул власних віджетів (реєстр: бібліотека, ~/.config/edots/widgets, плагіни) ----
    // Слот N показує N-й увімкнений віджет. Щоб збільшити пул, скопіюйте блок і рядок Region у mask.
    WidgetSlot {
        id: dyn0
        readonly property var def: WidgetsConfig.activeCustom[0] || null
        kind: def ? def.id : "-dyn0"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn0.visible
            source: dyn0.def ? "file://" + encodeURI(dyn0.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn0.def ? dyn0.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn0.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn1
        readonly property var def: WidgetsConfig.activeCustom[1] || null
        kind: def ? def.id : "-dyn1"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn1.visible
            source: dyn1.def ? "file://" + encodeURI(dyn1.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn1.def ? dyn1.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn1.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn2
        readonly property var def: WidgetsConfig.activeCustom[2] || null
        kind: def ? def.id : "-dyn2"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn2.visible
            source: dyn2.def ? "file://" + encodeURI(dyn2.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn2.def ? dyn2.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn2.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn3
        readonly property var def: WidgetsConfig.activeCustom[3] || null
        kind: def ? def.id : "-dyn3"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn3.visible
            source: dyn3.def ? "file://" + encodeURI(dyn3.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn3.def ? dyn3.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn3.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn4
        readonly property var def: WidgetsConfig.activeCustom[4] || null
        kind: def ? def.id : "-dyn4"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn4.visible
            source: dyn4.def ? "file://" + encodeURI(dyn4.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn4.def ? dyn4.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn4.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn5
        readonly property var def: WidgetsConfig.activeCustom[5] || null
        kind: def ? def.id : "-dyn5"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn5.visible
            source: dyn5.def ? "file://" + encodeURI(dyn5.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn5.def ? dyn5.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn5.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn6
        readonly property var def: WidgetsConfig.activeCustom[6] || null
        kind: def ? def.id : "-dyn6"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn6.visible
            source: dyn6.def ? "file://" + encodeURI(dyn6.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn6.def ? dyn6.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn6.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn7
        readonly property var def: WidgetsConfig.activeCustom[7] || null
        kind: def ? def.id : "-dyn7"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn7.visible
            source: dyn7.def ? "file://" + encodeURI(dyn7.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn7.def ? dyn7.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn7.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn8
        readonly property var def: WidgetsConfig.activeCustom[8] || null
        kind: def ? def.id : "-dyn8"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn8.visible
            source: dyn8.def ? "file://" + encodeURI(dyn8.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn8.def ? dyn8.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn8.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn9
        readonly property var def: WidgetsConfig.activeCustom[9] || null
        kind: def ? def.id : "-dyn9"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn9.visible
            source: dyn9.def ? "file://" + encodeURI(dyn9.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn9.def ? dyn9.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn9.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn10
        readonly property var def: WidgetsConfig.activeCustom[10] || null
        kind: def ? def.id : "-dyn10"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn10.visible
            source: dyn10.def ? "file://" + encodeURI(dyn10.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn10.def ? dyn10.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn10.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn11
        readonly property var def: WidgetsConfig.activeCustom[11] || null
        kind: def ? def.id : "-dyn11"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn11.visible
            source: dyn11.def ? "file://" + encodeURI(dyn11.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn11.def ? dyn11.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn11.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn12
        readonly property var def: WidgetsConfig.activeCustom[12] || null
        kind: def ? def.id : "-dyn12"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn12.visible
            source: dyn12.def ? "file://" + encodeURI(dyn12.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn12.def ? dyn12.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn12.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn13
        readonly property var def: WidgetsConfig.activeCustom[13] || null
        kind: def ? def.id : "-dyn13"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn13.visible
            source: dyn13.def ? "file://" + encodeURI(dyn13.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn13.def ? dyn13.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn13.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn14
        readonly property var def: WidgetsConfig.activeCustom[14] || null
        kind: def ? def.id : "-dyn14"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn14.visible
            source: dyn14.def ? "file://" + encodeURI(dyn14.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn14.def ? dyn14.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn14.contentUnit })
            }
        }
    }
    WidgetSlot {
        id: dyn15
        readonly property var def: WidgetsConfig.activeCustom[15] || null
        kind: def ? def.id : "-dyn15"
        layoutHost: cluster; freeHost: freeLayer; unit: win.unit
        wFactor: def ? def.w : 1
        hFactor: def ? def.h : 1
        visible: !!def
        opacity: free ? WidgetsConfig.opacity : 1
        onMenuRequested: (kind, x, y) => menu.openAt(kind, x, y)
        Loader {
            anchors.fill: parent
            active: dyn15.visible
            source: dyn15.def ? "file://" + encodeURI(dyn15.def.qml) : ""
            onLoaded: {
                if (item.widgetId !== undefined) item.widgetId = Qt.binding(function () { return dyn15.def ? dyn15.def.id : "" })
                if (item.unit !== undefined) item.unit = Qt.binding(function () { return dyn15.contentUnit })
            }
        }
    }

    // клік повз меню закриває його (лише поки меню відкрите — решта часу шпалери вільні)
    MouseArea {
        id: menuCatcher
        anchors.fill: parent
        z: 350
        visible: menu.visible
        onClicked: menu.close()
    }

    WidgetMenu {
        id: menu
        onAction: (id, kind) => win.handleMenuAction(id, kind)
    }

    EditToolbar {
        id: toolbar
        z: 100
        monitorName: win.screen ? win.screen.name : ""
        anchors.horizontalCenter: parent.horizontalCenter
        y: 32
    }

    function handleMenuAction(id, kind) {
        if (kind.length === 0) return
        switch (id) {
        case "move":     WidgetsConfig.openPicker(win.screen ? win.screen.name : ""); break
        case "lock":     WidgetsConfig.toggleLocked(kind); break
        case "size":     WidgetsConfig.resetSize(kind); break
        case "position": WidgetsConfig.resetPosition(kind); break
        case "hide":     WidgetsConfig.setEnabled(kind, false); break
        case "settings": Quickshell.execDetached(["qs", "-c", "bar", "ipc", "call", "settingsapp", "openPage", "page.widgets"]); break
        }
    }
}
