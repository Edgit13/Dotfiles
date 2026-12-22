import "root:/theme"
import QtQuick

// DotMeter — індикатор із крапок: value 0..1 засвічує відповідну частку (зліва направо або знизу вгору).
// Вимкнені крапки тьмяні. Для гучності, яскравості, заряду, навантаження.
Item {
    id: root

    property real value: 0
    property int count: 10
    property bool vertical: false
    property real dot: Math.max(3, Theme.components.dp(6))
    property real gap: Math.max(2, Math.round(dot * 0.7))
    property color color: Theme.color.primary
    property color warnColor: Theme.color.warning
    property real warnAbove: 2                     // >1 = ніколи; 0.85 → останні крапки теплішають
    readonly property int lit: Math.round(Math.max(0, Math.min(1, value)) * count)

    implicitWidth: vertical ? dot : count * dot + (count - 1) * gap
    implicitHeight: vertical ? count * dot + (count - 1) * gap : dot

    Grid {
        anchors.centerIn: parent
        columns: root.vertical ? 1 : root.count
        spacing: root.gap
        Repeater {
            model: root.count
            Rectangle {
                required property int index
                readonly property int pos: root.vertical ? root.count - 1 - index : index
                width: root.dot
                height: root.dot
                radius: width / 2
                color: root.value >= root.warnAbove && pos >= root.count * 0.8 ? root.warnColor : root.color
                opacity: pos < root.lit ? ThemePunktum.dotOn : ThemePunktum.dotOff
                Behavior on opacity { NumberAnimation { duration: ThemePunktum.ms("state") } }
            }
        }
    }
}
