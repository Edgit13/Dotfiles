import "root:/theme"
import "root:/services"
import "root:/shell"
import Quickshell
import Quickshell.Wayland
import QtQuick

// BindsOverlayWindow — повноекранний Overlay-шар пошуку гарячих клавіш (Super+/).
// Відкривається через ShellState.activeSurface === "binds" (edots binds / pill toggleBinds).
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property string monitorName: win.screen ? win.screen.name : ""
    readonly property bool wanted: {
        if (ShellState.activeSurface !== "binds") return false
        if (Quickshell.screens.length <= 1) return true
        const wantedMonitor = ShellState.activeMonitor
        if (wantedMonitor && wantedMonitor.length > 0) return win.monitorName === wantedMonitor
        const focused = MangoService.focusedMonitor
        if (focused && focused.length > 0) return win.monitorName === focused
        const first = Quickshell.screens.length > 0 ? Quickshell.screens[0].name : ""
        return win.monitorName === first
    }

    visible: win.wanted
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "edots-binds"
    WlrLayershell.keyboardFocus: win.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }

    function focusStage() {
        const it = bindsLoader.item
        if (it && it.focusSearch) it.focusSearch()
    }

    onVisibleChanged: if (win.visible) Qt.callLater(focusStage)

    Loader {
        id: bindsLoader
        anchors.fill: parent
        active: win.visible
        source: "BindsSurface.qml"
        onLoaded: {
            const it = bindsLoader.item
            if (it && it.focusSearch) Qt.callLater(function () { if (it) it.focusSearch() })
        }
    }
}
