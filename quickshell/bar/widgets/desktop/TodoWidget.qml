import "root:/theme"
import "root:/services"
import "root:/settings"
import QtQuick

// TodoWidget — активні справи на шпалерах. Клік по рядку позначає справу виконаною.
WidgetFrame {
    id: root
    kind: "todo"

    property real unit: 200

    readonly property var items: TodoService.list("active", "").slice(0, 4)
    readonly property int more: Math.max(0, TodoService.activeCount - items.length)

    Column {
        anchors.fill: parent
        spacing: root.unit * 0.025

        Item {
            width: parent.width
            height: root.unit * 0.11
            ThemedText {
                anchors.verticalCenter: parent.verticalCenter
                text: Lang.t("ui.widgets.todo.title")
                style: Theme.type.titleSmall
                font.pixelSize: root.unit * 0.085
                emphasized: true
                color: root.onColor
            }
            ThemedText {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                text: TodoService.activeCount
                style: Theme.type.labelMedium
                font.pixelSize: root.unit * 0.06
                color: root.accentColor
            }
        }

        ThemedText {
            width: parent.width
            visible: root.items.length === 0
            text: Lang.t("ui.widgets.todo.empty")
            style: Theme.type.bodySmall
            font.pixelSize: root.unit * 0.06
            color: Theme.alpha(root.onColor, 0.6)
        }

        Repeater {
            model: root.items
            Item {
                id: row
                required property var modelData
                width: parent.width
                height: root.unit * 0.13

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.unit * 0.075; height: width; radius: width / 2
                    color: "transparent"
                    border.width: Math.max(1, root.unit * 0.008)
                    border.color: Theme.alpha(root.onColor, 0.55)
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.unit * 0.022
                    width: root.unit * 0.03; height: width; radius: width / 2
                    color: root.accentColor
                    opacity: rowMa.containsMouse ? 1 : 0
                    Behavior on opacity { MotionAnimation { role: "hover" } }
                }
                ThemedText {
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.unit * 0.105
                    width: parent.width - x - (row.modelData.due ? root.unit * 0.3 : 0)
                    elide: Text.ElideRight
                    text: row.modelData.text
                    style: Theme.type.bodySmall
                    font.pixelSize: root.unit * 0.062
                    color: root.onColor
                }
                ThemedText {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    visible: row.modelData.due.length > 0
                    text: row.modelData.due === TodoService.today() ? Lang.t("ui.widgets.todo.today")
                        : row.modelData.due < TodoService.today() ? Lang.t("ui.widgets.todo.overdue")
                        : row.modelData.due
                    style: Theme.type.labelSmall
                    font.pixelSize: root.unit * 0.048
                    color: row.modelData.due <= TodoService.today() ? root.accentColor : Theme.alpha(root.onColor, 0.55)
                }
                MouseArea {
                    id: rowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: TodoService.toggle(row.modelData.id)
                }
            }
        }

        ThemedText {
            width: parent.width
            visible: root.more > 0
            text: Lang.tn("ui.widgets.todo.more", root.more)
            style: Theme.type.labelSmall
            font.pixelSize: root.unit * 0.048
            color: Theme.alpha(root.onColor, 0.55)
        }
    }
}
