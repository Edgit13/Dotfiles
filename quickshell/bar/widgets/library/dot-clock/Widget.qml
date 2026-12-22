import qs.theme
import qs.punktum
import qs.services
import qs.widgets.desktop
import QtQuick
import Quickshell

// Dot clock — Doto digits and 60 second dots with a fading tail.
CustomWidget {
    id: root
    SystemClock { id: clk; precision: SystemClock.Seconds }
    readonly property bool h24: root.opt("format24h", true)
    readonly property int sec: clk.date.getSeconds()
    readonly property string time: {
        const d = clk.date, h = d.getHours(), hh = h24 ? h : ((h + 11) % 12) + 1, m = d.getMinutes()
        return (hh < 10 ? "0" : "") + hh + ":" + (m < 10 ? "0" : "") + m
    }

    Column {
        anchors.centerIn: parent
        spacing: root.unit * 0.05
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.time
            color: root.onColor
            renderType: Text.NativeRendering
            font { family: ThemePunktum.dot; pixelSize: root.unit * 0.42; weight: Font.Black }
        }
        Item {
            visible: root.opt("seconds", true)
            width: root.contentItem.width
            height: Math.max(3, root.unit * 0.035)
            Repeater {
                model: 60
                Rectangle {
                    required property int index
                    readonly property int dist: (root.sec - index + 60) % 60
                    x: index * (parent.width - width) / 59
                    width: parent.height
                    height: width
                    radius: width / 2
                    color: index % 5 === 0 && dist >= 14 ? root.onColor : root.accentColor
                    opacity: dist < 14 ? 1 - dist / 14 * 0.88 : (index % 5 === 0 ? 0.34 : 0.14)
                }
            }
        }
    }
}
