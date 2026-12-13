import "root:/theme"
import "root:/settings"
import QtQuick

// WidgetMenu — контекстне меню віджета робочого столу (як у Ryoku: lock / hide / move / resize).
// Живе всередині DesktopWidgetsWindow, тому не потребує окремого PopupWindow на Bottom-шарі.
Item {
    id: menu

    property string kind: ""
    property real px: 0
    property real py: 0
    signal action(string id, string kind)

    visible: kind.length > 0
    z: 400
    width: card.width
    height: card.height

    readonly property bool locked: WidgetsConfig.lockedOf(kind)
    readonly property var actions: [
        { id: "move",     glyph: "open_with",           label: Lang.t("ui.widgets.menu.move") },
        { id: "lock",     glyph: locked ? "lock_open" : "lock",
                          label: locked ? Lang.t("ui.widgets.menu.unlock") : Lang.t("ui.widgets.menu.lock") },
        { id: "size",     glyph: "restart_alt",         label: Lang.t("ui.widgets.menu.resetSize") },
        { id: "position", glyph: "center_focus_strong", label: Lang.t("ui.widgets.menu.resetPosition") },
        { id: "hide",     glyph: "visibility_off",      label: Lang.tn("ui.widgets.menu.hide", Lang.t("ui.widgets.name." + kind)) },
        { id: "settings", glyph: "settings",            label: Lang.t("ui.widgets.menu.settings") }
    ]

    function openAt(k, gx, gy) {
        kind = k
        px = gx
        py = gy
        x = parent ? Math.max(8, Math.min(px, parent.width - width - 8)) : px
        y = parent ? Math.max(8, Math.min(py, parent.height - height - 8)) : py
    }
    function close() { kind = "" }

    Rectangle {
        id: card
        width: 236
        height: body.implicitHeight + 20
        radius: Theme.shape.token("lg")
        color: ThemeColors.surfaceContainerHighest
        border.width: 1
        border.color: Theme.alpha(ThemeColors.fgSurface, 0.14)
        opacity: menu.visible ? 1 : 0
        scale: menu.visible ? 1 : 0.96
        Behavior on opacity { MotionAnimation { role: "fade" } }
        Behavior on scale { MotionAnimation { role: "expand" } }

        Column {
            id: body
            x: 10; y: 10
            width: parent.width - 20
            spacing: 2

            Row {
                width: parent.width
                height: 30
                spacing: 8
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8; height: 8; radius: 4
                    color: WidgetsConfig.accent(menu.kind)
                }
                ThemedText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Lang.t("ui.widgets.name." + menu.kind)
                    style: Theme.type.labelLarge
                    color: ThemeColors.fgSurface
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.width - width
                    visible: menu.locked
                    text: "lock"
                    font { family: Theme.type.icons; pixelSize: Theme.type.iconXS }
                    color: ThemeColors.warning
                }
            }
            Rectangle {
                width: parent.width; height: 1
                color: Theme.alpha(ThemeColors.fgSurface, 0.1)
            }
            Repeater {
                model: menu.actions
                Rectangle {
                    id: row
                    required property var modelData
                    width: body.width
                    height: 38
                    radius: Theme.shape.token("sm")
                    color: rowMa.containsMouse ? Theme.alpha(ThemeColors.fgSurface, 0.09) : "transparent"
                    Behavior on color { MotionColorAnimation { role: "hover" } }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 8
                        text: row.modelData.glyph
                        font { family: Theme.type.icons; pixelSize: Theme.type.iconS }
                        color: row.modelData.id === "hide" || row.modelData.id === "lock"
                             ? ThemeColors.fgSurfaceVariant : ThemeColors.fgSurface
                    }
                    ThemedText {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 42
                        width: parent.width - 50
                        elide: Text.ElideRight
                        text: row.modelData.label
                        style: Theme.type.bodyMedium
                        color: ThemeColors.fgSurface
                    }
                    MouseArea {
                        id: rowMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            menu.action(row.modelData.id, menu.kind)
                            menu.close()
                        }
                    }
                }
            }
        }
    }
}
