import "root:/theme"
import QtQuick
import QtQuick.Layouts

// LinearRule — 1px лінійка з необов'язковим підписом та засічками.
// Горизонтальна:  LinearRule { index: 2; label: "SYSTEM" }
// Вертикальна:    LinearRule { vertical: true }
Item {
    id: root

    property string label: ""
    property string index: ""
    property bool vertical: false
    property bool accent: false
    property bool ticks: ThemeLinear.showTicks
    property color color: accent ? ThemeLinear.accentLine : ThemeLinear.rule

    implicitHeight: vertical ? Theme.space.xl : (label.length > 0 ? ThemeLinear.micro.line + Theme.space.xs * 2 : ThemeLinear.hairline)
    implicitWidth: vertical ? ThemeLinear.hairline : Theme.space.xxl

    // ── horizontal ──
    RowLayout {
        visible: !root.vertical
        anchors.fill: parent
        spacing: Theme.space.sm

        LinearLabel {
            visible: root.label.length > 0
            index: root.index
            value: root.label
            accent: root.accent
        }
        Rectangle {
            Layout.fillWidth: true
            height: ThemeLinear.hairline
            color: root.color
            opacity: 0.85
        }
        Row {
            visible: root.ticks
            spacing: ThemeLinear.tickGap
            Repeater {
                model: 3
                Rectangle {
                    width: ThemeLinear.hairline
                    height: ThemeLinear.tick
                    color: root.color
                    opacity: index === 0 ? 1 : 0.45
                }
            }
        }
    }

    // ── vertical ──
    Column {
        visible: root.vertical
        anchors.centerIn: parent
        spacing: ThemeLinear.tickGap
        Rectangle {
            width: ThemeLinear.hairline
            height: Math.max(1, root.height - ThemeLinear.tick * 2 - ThemeLinear.tickGap * 2)
            color: root.color
        }
        Repeater {
            model: 2
            Rectangle {
                width: ThemeLinear.tick
                height: ThemeLinear.hairline
                color: root.color
                opacity: 0.5
            }
        }
    }
}
