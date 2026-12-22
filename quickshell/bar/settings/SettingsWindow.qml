pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/linear"
import "root:/punktum"
import "."
import "material"
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: win
    visible: false

    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: win.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors { top: true; bottom: true; left: true; right: true }

    function open(): void   { win.visible = true }
    function close(): void  { win.visible = false }
    function toggle(): void { win.visible ? win.close() : win.open() }

    // Open the settings app directly on one page: edots apps → page.apps.
    function openPage(name: string): void {
        win.open()
        app.openPage(name)
    }

    onVisibleChanged: if (visible) { Settings.refresh(); card.forceActiveFocus() }

    // scrim
    Rectangle {
        anchors.fill: parent
        color: Theme.color.scrim
        opacity: win.visible ? 0.5 : 0
        Behavior on opacity { MotionAnimation { role: "fade" } }
        MouseArea { anchors.fill: parent; onClicked: win.close() }

        // Punktum: тиха сітка з крапок
        DotBackdrop {
            visible: Theme.punktum
            anchors.fill: parent
            anchors.margins: Theme.shape.dialog * 0.4
        }
    }

    // main card (M3E: shape.dialog, scale-морф із overshoot; Linear: аркуш із засічками)
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(Theme.components.dp(1080), parent.width - Theme.space.xxl * 2)
        height: Math.min(Theme.components.dp(700), parent.height - Theme.space.xxl * 2)
        radius: Theme.shape.dialog
        color: Theme.linear ? ThemeLinear.panel : Theme.color.surface
        border.width: 1
        border.color: Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant

        scale: Theme.linear ? 1 : (win.visible ? 1 : 0.92)
        opacity: win.visible ? 1 : 0
        Behavior on scale { MotionAnimation { role: "expand" } }
        Behavior on opacity { MotionAnimation { role: "fade" } }

        LinearBrackets {
            visible: Theme.linear
            anchors.fill: parent
            color: ThemeLinear.accentLine
            inset: -1
            length: Math.round(12 * Theme.settings.uiScale)
        }
        Rectangle {
            visible: Theme.linear
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 2
            color: ThemeLinear.accent
        }

        focus: true
        Keys.onEscapePressed: win.close()

        SettingsApp {
            id: app
            anchors.fill: parent
            anchors.margins: Theme.space.sm
        }
    }
}
