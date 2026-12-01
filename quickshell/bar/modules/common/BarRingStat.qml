import "root:/theme"
import "root:/linear"
import "root:/media"
import QtQuick

// BarRingStat — кільце-індикатор з іконкою + підпис поруч (горизонтально) або під ним (вертикально).
// Єдине місце для пари «MediaRing + текст», що раніше дублювалась у Media, Battery і Resources.
Grid {
    id: root

    property bool vertical: false
    property real value: 0
    property string glyph: ""
    property real ringSize: Math.max(Theme.components.dp(20), Theme.components.islandCompact - Theme.space.sm)
    property color ringColor: Theme.color.primary
    property color iconColor: ringColor

    property string text: ""                  // підпис у горизонтальному барі
    property string verticalText: ""          // підпис у вертикальному ("" = лише кільце)
    property color textColor: Theme.color.fgSurface
    property color verticalTextColor: Theme.color.fgSurfaceVariant
    property real maxTextWidth: -1            // >0 → обрізати з «…»

    columns: Theme.linear ? 1 : (vertical ? 1 : 2)
    spacing: vertical ? 2 : Theme.space.xs
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

    MediaRing {
        visible: !Theme.linear
        width: root.ringSize
        height: root.ringSize
        value: root.value
        icon: root.glyph
        ringColor: root.ringColor
        iconColor: root.iconColor
    }

    // Linear: іконка + відсоток + сегментована шкала замість кільця
    Column {
        visible: Theme.linear
        spacing: Math.round(2 * Theme.settings.uiScale)
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Math.round(4 * Theme.settings.uiScale)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.glyph
                color: root.iconColor
                font { family: Theme.type.icons; pixelSize: Math.round(13 * Theme.settings.uiScale) }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(root.value * 100) + "%"
                color: root.ringColor
                font.family: Theme.type.data.family
                font.pixelSize: Math.round(10 * Theme.settings.uiScale)
                font.weight: 600
            }
        }
        LinearMeter {
            width: Math.round(30 * Theme.settings.uiScale)
            height: 3
            segments: 10
            gap: 1
            value: root.value
            barColor: root.ringColor
        }
    }

    ThemedText {
        visible: !Theme.linear
        readonly property string shownText: root.vertical ? root.verticalText : root.text
        text: shownText
        style: root.vertical ? Theme.type.labelSmall : Theme.type.labelMedium
        color: root.vertical ? root.verticalTextColor : root.textColor
        elide: Text.ElideRight
        width: root.maxTextWidth > 0 ? Math.min(implicitWidth, root.maxTextWidth) : implicitWidth
        Behavior on color { MotionColorAnimation { role: "stateChange" } }
    }
}
