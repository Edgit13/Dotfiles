pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/linear"
import "root:/punktum"
import "."
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

// SettingsWindow — координатор вікна налаштувань. Тип вікна зберігається в
// general.json → settings.windowMode:
//   overlay    — прозорий fullscreen-шар із затемненням і карткою по центру;
//   window     — справжнє FloatingWindow на робочому столі (переміщується/змінює розмір);
//   fullscreen — той самий шар, але картка заповнює весь екран.
// Обидва подання поділяють pageName і показують один SettingsApp, тому зміна
// типу вікна на льоту не скидає відкриту сторінку.
Item {
    id: root

    property bool opened: false
    property string pageName: "page.appearance"

    readonly property string presentation: String(Settings.get("settings", "windowMode") || "overlay")
    readonly property bool floatingMode: presentation === "window"
    readonly property bool fullscreenMode: presentation === "fullscreen"
    readonly property bool overlayMode: !floatingMode && !fullscreenMode
    readonly property bool closeOnBackdrop: !!Settings.get("settings", "closeOnBackdrop")

    function ensurePage(): void {
        if (SettingsPages.list.length === 0) return
        if (!SettingsPages.has(root.pageName))
            root.pageName = SettingsPages.list[0].name
    }

    function open(): void {
        Settings.refresh()
        root.ensurePage()
        root.opened = true
    }
    function close(): void  { root.opened = false }
    function toggle(): void { root.opened ? root.close() : root.open() }

    // Open the settings app directly on one page: edots apps → page.apps.
    function openPage(name: string): void {
        const page = String(name || "")
        if (SettingsPages.has(page))
            root.pageName = page
        root.open()
    }

    Connections {
        target: Settings
        function onChanged(cat, key) {
            if (cat === "settings" && (key === "pageOrder" || key === "hiddenPages"))
                root.ensurePage()
        }
    }

    // ───────── overlay / fullscreen layer ─────────
    PanelWindow {
        id: panel
        visible: root.opened && !root.floatingMode

        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        anchors { top: true; bottom: true; left: true; right: true }

        onVisibleChanged: if (visible) card.forceActiveFocus()

        // scrim (лише overlay)
        Rectangle {
            anchors.fill: parent
            visible: root.overlayMode
            color: Theme.color.scrim
            opacity: root.overlayMode ? 0.5 : 0
            Behavior on opacity { MotionAnimation { role: "fade" } }

            // Punktum: тиха сітка з крапок
            DotBackdrop {
                visible: Theme.punktum
                anchors.fill: parent
                anchors.margins: full ? 0 : Theme.shape.dialog * 0.4
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.overlayMode && root.closeOnBackdrop
                onClicked: root.close()
            }
        }

        // main card (M3E: shape.dialog, scale-морф із overshoot; Linear: аркуш із засічками)
        Rectangle {
            id: card
            readonly property bool full: root.fullscreenMode

            width: full ? parent.width : Math.min(Theme.components.dp(1080), parent.width - Theme.space.xxl * 2)
            height: full ? parent.height : Math.min(Theme.components.dp(700), parent.height - Theme.space.xxl * 2)
            x: full ? 0 : Math.round((parent.width - width) / 2)
            y: full ? 0 : Math.round((parent.height - height) / 2)
            radius: full ? 0 : Theme.shape.dialog
            color: Theme.linear ? ThemeLinear.panel : Theme.color.surface
            border.width: full ? 0 : 1
            border.color: Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant

            scale: Theme.linear ? 1 : (panel.visible ? 1 : 0.92)
            opacity: panel.visible ? 1 : 0
            Behavior on scale { MotionAnimation { role: "expand" } }
            Behavior on opacity { MotionAnimation { role: "fade" } }

            // Не пропускає кліки по порожніх місцях картки до scrim.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onWheel: wheel => wheel.accepted = true
            }

            LinearBrackets {
                visible: Theme.linear && !card.full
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
            Keys.onEscapePressed: root.close()

            SettingsApp {
                id: panelApp
                anchors.fill: parent
                anchors.margins: Theme.space.sm
                currentPageName: root.pageName
                onPageSelected: name => root.pageName = name
            }
        }
    }

    // ───────── real desktop window ─────────
    LazyLoader {
        active: root.opened && root.floatingMode
        FloatingWindow {
            id: fw
            visible: true
            title: Lang.t("settings.title") + " — Edots"
            color: Theme.linear ? ThemeLinear.panel : Theme.color.background

            implicitWidth: Theme.components.dp(1080)
            implicitHeight: Theme.components.dp(700)
            minimumSize: Qt.size(Theme.components.dp(760), Theme.components.dp(520))

            // Ignore the close that LazyLoader emits while switching to
            // another window type; only a real window-manager close should
            // dismiss Settings.
            onClosed: if (root.floatingMode) root.close()
            Component.onCompleted: Qt.callLater(() => surface.forceActiveFocus())

            Item {
                id: surface
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.close()

                SettingsApp {
                    anchors.fill: parent
                    anchors.margins: Theme.space.sm
                    currentPageName: root.pageName
                    onPageSelected: name => root.pageName = name
                }
            }
        }
    }
}
