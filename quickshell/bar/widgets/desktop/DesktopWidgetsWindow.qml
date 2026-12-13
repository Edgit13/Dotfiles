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
        anchors.horizontalCenter: parent.horizontalCenter
        y: 32
    }

    function handleMenuAction(id, kind) {
        if (kind.length === 0) return
        switch (id) {
        case "move":     WidgetsConfig.startEdit(); break
        case "lock":     WidgetsConfig.toggleLocked(kind); break
        case "size":     WidgetsConfig.resetSize(kind); break
        case "position": WidgetsConfig.resetPosition(kind); break
        case "hide":     WidgetsConfig.setEnabled(kind, false); break
        case "settings": Quickshell.execDetached(["qs", "-c", "bar", "ipc", "call", "settingsapp", "openPage", "page.widgets"]); break
        }
    }
}
