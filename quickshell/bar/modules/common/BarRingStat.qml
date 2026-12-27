import "root:/theme"
import "root:/linear"
import "root:/media"
import "root:/punktum"
import QtQuick

// BarRingStat — кільце-індикатор з іконкою + підпис поруч (горизонтально) або під ним (вертикально).
// Єдине місце для пари «MediaRing + текст», що раніше дублювалась у Media, Battery і Resources.
Grid {
    id: root

    property bool vertical: false
    property real value: 0
    property string glyph: ""
    property string dot: ""
    property real ringSize: Math.max(BarTheme.components.dp(20), BarTheme.components.islandCompact - BarTheme.space.sm)
    property color ringColor: Theme.color.primary
    property color iconColor: ringColor

    property string text: ""                  // підпис у горизонтальному барі
    property string verticalText: ""          // підпис у вертикальному ("" = лише кільце)
    property color textColor: Theme.color.fgSurface
    property color verticalTextColor: Theme.color.fgSurfaceVariant
    property real maxTextWidth: -1            // >0 → обрізати з «…»

    columns: Theme.linear ? 1 : (vertical ? 1 : 2)
    spacing: vertical ? 2 : BarTheme.space.xs
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

    MediaRing {
        visible: !Theme.linear
        width: root.ringSize
        height: root.ringSize
        value: root.value
        icon: root.glyph
        dot: root.dot
        ringColor: root.ringColor
        iconColor: root.iconColor
    }

    // Linear: іконка + відсоток + сегментована шкала замість кільця
    Column {
        visible: Theme.linear
        spacing: Math.round(2 * BarTheme.k)
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Math.round(4 * BarTheme.k)
            DotIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.dot.length > 0
                name: root.dot || "edots"
                size: Math.round(13 * BarTheme.k)
                ink: root.iconColor
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.dot.length === 0
                text: root.glyph
                color: root.iconColor
                font { family: BarTheme.type.icons; pixelSize: Math.round(13 * BarTheme.k) }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(root.value * 100) + "%"
                color: root.ringColor
                font.family: BarTheme.type.data.family
                font.pixelSize: Math.round(10 * BarTheme.k)
                font.weight: 600
            }
        }
        LinearMeter {
            width: Math.round(30 * BarTheme.k)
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
        style: root.vertical ? BarTheme.type.labelSmall : BarTheme.type.labelMedium
        color: root.vertical ? root.verticalTextColor : root.textColor
        elide: Text.ElideRight
        width: root.maxTextWidth > 0 ? Math.min(implicitWidth, root.maxTextWidth) : implicitWidth
        Behavior on color { MotionColorAnimation { role: "stateChange" } }
    }
}
