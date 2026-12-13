import "root:/theme"
import "root:/services"
import "root:/settings"
import QtQuick
import Quickshell

// TimerWidget — найближчий таймер/нагадування з utimer. Показує час, підпис і скільки лишилось.
WidgetFrame {
    id: root
    kind: "timer"

    property real unit: 200

    SystemClock { id: clk; precision: SystemClock.Minutes }

    readonly property var next: TimerService.next
    readonly property int minutesLeft: next ? Math.max(0, Math.round((next.at - clk.date.getTime()) / 60000)) : 0

    Column {
        anchors.fill: parent
        spacing: root.unit * 0.03

        Item {
            width: parent.width
            height: root.unit * 0.11
            ThemedText {
                anchors.verticalCenter: parent.verticalCenter
                text: Lang.t("ui.widgets.timer.title")
                style: Theme.type.titleSmall
                font.pixelSize: root.unit * 0.085
                emphasized: true
                color: root.onColor
            }
            ThemedText {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                visible: TimerService.timers.length > 0
                text: TimerService.timers.length
                style: Theme.type.labelMedium
                font.pixelSize: root.unit * 0.06
                color: root.accentColor
            }
        }

        ThemedText {
            width: parent.width
            visible: !root.next
            text: Lang.t("ui.widgets.timer.empty")
            style: Theme.type.bodySmall
            font.pixelSize: root.unit * 0.06
            color: Theme.alpha(root.onColor, 0.6)
        }

        ThemedText {
            width: parent.width
            visible: !!root.next
            text: root.next ? TimerService.hm(root.next.at) : ""
            style: Theme.type.displayMedium
            font.pixelSize: root.unit * 0.2
            emphasized: true
            color: root.onColor
        }

        ThemedText {
            width: parent.width
            visible: !!root.next && root.next.message.length > 0
            elide: Text.ElideRight
            text: root.next ? root.next.message : ""
            style: Theme.type.bodySmall
            font.pixelSize: root.unit * 0.06
            color: Theme.alpha(root.onColor, 0.75)
        }

        ThemedText {
            width: parent.width
            visible: !!root.next
            text: root.minutesLeft <= 0 ? Lang.t("ui.widgets.timer.now")
                : Lang.tn("ui.widgets.timer.in", root.minutesLeft)
            style: Theme.type.labelSmall
            font.pixelSize: root.unit * 0.052
            color: root.accentColor
        }
    }
}
