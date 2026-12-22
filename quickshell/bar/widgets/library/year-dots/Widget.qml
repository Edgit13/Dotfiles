import qs.theme
import qs.punktum
import qs.services
import qs.widgets.desktop
import QtQuick
import Quickshell

// Year in dots — 53 weeks x 7 days.
CustomWidget {
    id: root
    SystemClock { id: clk; precision: SystemClock.Minutes }
    readonly property int year: clk.date.getFullYear()
    readonly property int total: Math.round((new Date(year, 11, 31) - new Date(year, 0, 0)) / 86400000)
    readonly property int today: Math.round((new Date(year, clk.date.getMonth(), clk.date.getDate()) - new Date(year, 0, 0)) / 86400000)
    readonly property int jan1: new Date(year, 0, 1).getDay()
    readonly property int offset: root.opt("weekStart", "mon") === "mon" ? (jan1 + 6) % 7 : jan1
    readonly property real cell: root.contentItem.width / 53

    Column {
        anchors.centerIn: parent
        spacing: root.unit * 0.06
        Row {
            visible: root.opt("title", true)
            spacing: root.unit * 0.1
            Text {
                text: root.year
                color: root.onColor
                font { family: ThemePunktum.dot; pixelSize: root.unit * 0.2; weight: Font.Black }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(root.today / root.total * 100) + "%  ·  " + (root.total - root.today) + " left"
                color: root.onColor
                opacity: 0.7
                font { family: ThemePunktum.mono; pixelSize: root.unit * 0.075 }
            }
        }
        Grid {
            rows: 7
            flow: Grid.TopToBottom
            spacing: 0
            Repeater {
                model: 53 * 7
                Item {
                    required property int index
                    readonly property int day: index - root.offset + 1       // index = week * 7 + weekday
                    width: root.cell
                    height: root.cell
                    Rectangle {
                        visible: parent.day >= 1 && parent.day <= root.total
                        anchors.centerIn: parent
                        width: parent.day === root.today ? root.cell * 0.9 : root.cell * 0.58
                        height: width
                        radius: width / 2
                        color: parent.day === root.today ? root.accentColor : root.onColor
                        opacity: parent.day === root.today ? 1 : parent.day < root.today ? 0.85 : 0.16
                    }
                }
            }
        }
    }
}
