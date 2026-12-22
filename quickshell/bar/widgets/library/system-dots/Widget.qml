import qs.theme
import qs.punktum
import qs.services
import qs.widgets.desktop
import QtQuick
import Quickshell

// System dots — DotMeter rows fed by PerformanceService.
CustomWidget {
    id: root
    Component.onCompleted: PerformanceService.subscribe()
    Component.onDestruction: PerformanceService.unsubscribe()

    readonly property var rows: [
        { name: "CPU",  value: PerformanceService.cpuPercent },
        { name: "RAM",  value: PerformanceService.ramPercent },
        { name: "DISK", value: PerformanceService.diskPercent }
    ]
    Column {
        anchors.centerIn: parent
        spacing: root.unit * 0.09
        Repeater {
            model: root.rows
            Row {
                required property var modelData
                spacing: root.unit * 0.07
                Text {
                    width: root.unit * 0.2
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name
                    color: root.onColor
                    opacity: 0.7
                    font { family: ThemePunktum.mono; pixelSize: root.unit * 0.065; letterSpacing: 1 }
                }
                DotMeter {
                    anchors.verticalCenter: parent.verticalCenter
                    value: modelData.value / 100
                    count: Math.round(root.opt("dots", 14))
                    dot: Math.max(3, root.unit * 0.042)
                    color: root.accentColor
                    warnColor: Theme.color.error
                    warnAbove: 0.85
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(modelData.value)
                    color: root.onColor
                    font { family: ThemePunktum.dot; pixelSize: root.unit * 0.13; weight: Font.Black }
                }
            }
        }
    }
}
