import qs.theme
import qs.punktum
import qs.services
import qs.widgets.desktop
import QtQuick
import Quickshell

// Countdown to a date.
CustomWidget {
    id: root
    SystemClock { id: clk; precision: SystemClock.Minutes }
    readonly property var target: { const d = new Date(String(root.opt("date", "")) + "T00:00:00"); return isNaN(d.getTime()) ? null : d }
    readonly property int days: target ? Math.ceil((target.getTime() - clk.date.getTime()) / 86400000) : 0

    Column {
        anchors.centerIn: parent
        spacing: root.unit * 0.02
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.target ? Math.abs(root.days) : "—"
            color: root.onColor
            font { family: ThemePunktum.dot; pixelSize: root.unit * 0.5; weight: Font.Black }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: !root.target ? "set a date" : root.days >= 0 ? "days to " + root.opt("label", "") : "days since " + root.opt("label", "")
            color: root.onColor
            opacity: 0.75
            font { family: ThemePunktum.mono; pixelSize: root.unit * 0.07 }
        }
    }
}
