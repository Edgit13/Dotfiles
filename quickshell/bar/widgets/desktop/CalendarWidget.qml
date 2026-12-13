import "root:/theme"
import "root:/services"
import "root:/settings"
import QtQuick
import Quickshell

// CalendarWidget — місяць на шпалерах: сьогодні підсвічене, крапки — справи й нагадування.
// Тап по дню нічого не відкриває (десктоп не краде фокус), це оглядовий віджет.
WidgetFrame {
    id: root
    kind: "calendar"

    property real unit: 200

    SystemClock { id: clk; precision: SystemClock.Minutes }
    readonly property date today: clk.date
    readonly property int viewYear: today.getFullYear()
    readonly property int viewMonth: today.getMonth()
    readonly property var dayNames: [0, 1, 2, 3, 4, 5, 6].map(i => Lang.t("ui.dow." + i))

    function _pad(n) { return (n < 10 ? "0" : "") + n }

    // 6 тижнів × 7 днів, понеділок — перший
    readonly property var cells: {
        const offset = (new Date(viewYear, viewMonth, 1).getDay() + 6) % 7
        const t = today
        const out = []
        for (let i = 0; i < 42; i++) {
            const d = new Date(viewYear, viewMonth, 1 - offset + i)
            const y = d.getFullYear(), m = d.getMonth(), n = d.getDate()
            out.push({
                day: n,
                inMonth: m === viewMonth,
                isToday: n === t.getDate() && m === t.getMonth() && y === t.getFullYear(),
                key: y + "-" + _pad(m + 1) + "-" + _pad(n)
            })
        }
        return out
    }

    Column {
        anchors.fill: parent
        spacing: root.unit * 0.018

        Item {
            width: parent.width
            height: root.unit * 0.12

            ThemedText {
                anchors.verticalCenter: parent.verticalCenter
                text: Lang.t("ui.month." + root.viewMonth) + " " + root.viewYear
                style: Theme.type.titleSmall
                font.pixelSize: root.unit * 0.085
                emphasized: true
                color: root.onColor
            }
            ThemedText {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                text: root.today.getDate()
                style: Theme.type.labelMedium
                font.pixelSize: root.unit * 0.06
                color: root.accentColor
            }
        }

        Row {
            width: parent.width
            height: root.unit * 0.07
            Repeater {
                model: root.dayNames
                ThemedText {
                    required property string modelData
                    width: parent.width / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    style: Theme.type.labelSmall
                    font.pixelSize: Math.min(root.unit * 0.048, width * 0.32)
                    color: Theme.alpha(root.onColor, 0.55)
                }
            }
        }

        Grid {
            id: grid
            width: parent.width
            height: Math.max(0, parent.height - root.unit * 0.12 - root.unit * 0.07 - root.unit * 0.054)
            columns: 7
            rows: 6
            columnSpacing: 0
            rowSpacing: 0

            Repeater {
                model: root.cells
                Item {
                    id: cell
                    required property var modelData
                    readonly property int marks: (TodoService.dueMap[modelData.key] || 0) + (TimerService.dayMap[modelData.key] || 0)
                    width: grid.width / 7
                    height: grid.height / 6

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height) * 0.82
                        height: width
                        radius: modelData.isToday ? width / 2 : Math.min(Theme.shape.token("sm"), width / 2)
                        color: modelData.isToday ? root.accentColor : "transparent"
                    }
                    ThemedText {
                        anchors.centerIn: parent
                        text: cell.modelData.day
                        style: Theme.type.labelSmall
                        font.pixelSize: Math.min(root.unit * 0.05, cell.height * 0.48)
                        emphasized: cell.modelData.isToday
                        color: cell.modelData.isToday ? root.onOnColor
                             : cell.modelData.inMonth ? root.onColor : Theme.alpha(root.onColor, 0.35)
                    }
                    Rectangle {
                        visible: cell.marks > 0 && !cell.modelData.isToday
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.max(1, parent.height * 0.02)
                        width: Math.max(2, root.unit * 0.014); height: width; radius: width / 2
                        color: root.accentColor
                    }
                }
            }
        }
    }
}
