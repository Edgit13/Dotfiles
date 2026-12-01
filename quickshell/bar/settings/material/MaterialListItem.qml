pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/linear"
import QtQuick
import QtQuick.Layouts

// M3 ListItem: icon / headline / supporting / trailing.
// Linear: рядок таблиці — 1px лінійка знизу, акцентна засічка зліва на hover.
Rectangle {
    id: li

    property string icon: ""
    property string headline: ""
    property string supporting: ""
    property bool enabled_: true
    property int index: 0
    default property alias trailing: tr.children

    Layout.fillWidth: true
    implicitHeight: Math.max(supporting.length > 0 ? Theme.components.listItemTwo : Theme.components.listItemOne,
                             row.implicitHeight + Theme.space.md * 2)
    radius: Theme.shape.listItem
    color: "transparent"
    opacity: li.enabled_ ? 1 : Theme.components.disabledContent

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: Theme.linear ? ThemeLinear.ghost : Theme.color.fgSurface
        opacity: ma.pressed ? Theme.components.statePressed
               : ma.containsMouse && li.enabled_ ? (Theme.linear ? 1 : Theme.components.stateHover) : 0
        Behavior on opacity { MotionAnimation { role: "hover" } }
    }

    // Linear: акцентна засічка зліва
    Rectangle {
        visible: Theme.linear && (ma.containsMouse || ma.pressed)
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 2
        color: ThemeLinear.accent
    }

    RowLayout {
        id: row
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: Theme.space.lg
            rightMargin: Theme.space.lg
        }
        spacing: Theme.space.lg

        Text {
            visible: Theme.linear && li.index > 0
            text: ThemeLinear.index(li.index)
            color: ThemeLinear.faint
            font.family: Theme.type.data.family
            font.pixelSize: Theme.type.data.size
            font.letterSpacing: 0.5
        }
        Text {
            visible: li.icon.length > 0
            text: li.icon
            color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
            font { family: Theme.type.icons; pixelSize: Theme.linear ? Theme.type.iconXS : Theme.type.iconM }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            ThemedText {
                Layout.fillWidth: true
                text: li.headline
                style: Theme.linear ? Theme.type.bodyMedium : Theme.type.bodyLarge
                color: Theme.linear ? ThemeLinear.ink : Theme.color.fgSurface
                elide: Text.ElideRight
            }
            ThemedText {
                visible: li.supporting.length > 0
                Layout.fillWidth: true
                text: li.supporting
                style: Theme.linear ? Theme.type.data : Theme.type.bodyMedium
                color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
                elide: Text.ElideRight
            }
        }
        RowLayout {
            id: tr
            spacing: Theme.space.xs
        }
    }

    // Linear: нижня лінійка
    Rectangle {
        visible: Theme.linear
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: ThemeLinear.hairline
        color: ThemeLinear.rule
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: li.enabled_
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
}
