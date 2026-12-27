import "root:/theme"
import "root:/services"
import Quickshell
import Quickshell.Wayland
import QtQuick

// WidgetPickerWindow — повноекранний Overlay-шар огляду віджетів на кожному екрані.
// Відкривається з EditToolbar або IPC: qs -c bar ipc call widgets picker
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property string monitorName: win.screen ? win.screen.name : ""
    readonly property bool wanted: {
        if (!WidgetsConfig.pickerOpen) return false
        const wantedMonitor = WidgetsConfig.pickerMonitor
        if (wantedMonitor.length > 0) return win.monitorName === wantedMonitor
        if (Quickshell.screens.length <= 1) return true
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
    WlrLayershell.namespace: "edots-widget-picker"
    WlrLayershell.keyboardFocus: win.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }

    function focusStage() {
        const it = pickerLoader.item
        if (it) it.forceActiveFocus()
    }

    onVisibleChanged: if (win.visible) Qt.callLater(focusStage)

    Loader {
        id: pickerLoader
        anchors.fill: parent
        active: win.visible
        source: "WidgetPickerStage.qml"
        onLoaded: {
            const it = pickerLoader.item
            if (it) Qt.callLater(function () { if (it) it.forceActiveFocus() })
        }
    }
}
