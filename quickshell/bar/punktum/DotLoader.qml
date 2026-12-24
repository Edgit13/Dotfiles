import "root:/theme"
import QtQuick

// DotLoader — індикатор завантаження з крапок. Три анімації, що змінюють одна одну, поки щось реально вантажиться:
//   0 поле (напіврастр дрейфує)  1 хвиля 5×5  2 стрибки
// Показуй лише поки є що чекати (running: true), приховуй, коли готово.
//   mode: -1 — цикл усіх трьох; 0/1/2 — одна фіксована.
Item {
    id: root

    property real size: 40
    property color color: Theme.color.fgSurface
    property bool running: true
    property int mode: -1
    property int stepMs: 1100
    property int cycle: 0
    readonly property int stage: mode >= 0 ? mode : (ThemePunktum.lite && cycle === 0 ? 1 : cycle)
    property real phase: 0

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    Timer {
        interval: root.stepMs
        repeat: true
        running: root.running && root.mode < 0 && root.visible
        onTriggered: root.cycle = (root.cycle + 1) % 3
    }
    NumberAnimation on phase {
        from: 0; to: 1
        duration: 1300
        loops: Animation.Infinite
        running: root.running && root.visible && root.stage > 0 && !Theme.motion.reduced
    }

    // 0 — поле
    DotField {
        anchors.fill: parent
        visible: root.stage === 0
        auto: true
        track: false
        cell: Math.max(4, root.size / 7)
        colorA: root.color
        colorB: Theme.alpha(root.color, 0.55)
        density: 0.7
        driftSpeed: 1.2
    }

    // 1 — хвиля
    Grid {
        anchors.centerIn: parent
        visible: root.stage === 1
        columns: 5
        spacing: root.size * 0.07
        Repeater {
            model: 25
            Rectangle {
                required property int index
                readonly property int k: (index % 5) + Math.floor(index / 5)
                readonly property real p: ((root.phase - k * 0.07) % 1 + 1) % 1
                width: root.size * 0.12
                height: width
                radius: width / 2
                color: root.color
                opacity: 0.15 + 0.85 * Math.max(0, 1 - Math.abs(p - 0.4) / 0.4)
                scale: 0.55 + 0.45 * Math.max(0, 1 - Math.abs(p - 0.4) / 0.4)
            }
        }
    }

    // 2 — стрибки
    Row {
        anchors.centerIn: parent
        visible: root.stage === 2
        spacing: root.size * 0.13
        Repeater {
            model: 3
            Rectangle {
                required property int index
                readonly property real p: ((root.phase - index * 0.14) % 1 + 1) % 1
                width: root.size * 0.16
                height: width
                radius: width / 2
                color: root.color
                y: -Math.sin(Math.min(1, p * 2) * Math.PI) * root.size * 0.22 * (p < 0.5 ? 1 : 0)
            }
        }
    }
}
