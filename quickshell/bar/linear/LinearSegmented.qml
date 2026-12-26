import "root:/theme"
import QtQuick
import QtQuick.Layouts

// LinearSegmented — сегментований перемикач: тиха рамка, вибраний сегмент —
// м'яка «плитка» всередині. API сумісний з MaterialSegmented.
Item {
    id: seg

    property var options: []
    property int selectedIndex: 0
    signal selected(int index)

    Layout.fillWidth: true
    implicitWidth: row.implicitWidth
    implicitHeight: Theme.components.buttonS

    Rectangle {
        anchors.fill: parent
        radius: Theme.shape.chip
        color: "transparent"
        border.width: ThemeLinear.hairline
        border.color: ThemeLinear.line
    }

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.margins: 2
        spacing: 0

        Repeater {
            model: seg.options
            Item {
                id: cell
                required property var modelData
                required property int index
                readonly property bool sel: seg.selectedIndex === index

                Layout.fillWidth: true
                Layout.fillHeight: true
                implicitWidth: Math.max(Theme.space.touchTarget, cellRow.implicitWidth + Theme.space.sm * 2)

                Rectangle {
                    anchors.fill: parent
                    radius: Math.max(0, Theme.shape.chip - 2)
                    color: cell.sel ? ThemeLinear.accentWash
                         : ma.pressed ? ThemeLinear.ghost
                         : ma.containsMouse ? ThemeLinear.alpha(ThemeLinear.ink, 0.04)
                         : "transparent"
                    Behavior on color { ColorAnimation { duration: ThemeLinear.ms("hover") } }
                }

                RowLayout {
                    id: cellRow
                    anchors.centerIn: parent
                    spacing: Theme.space.xs
                    Text {
                        visible: cell.modelData.icon !== undefined && cell.modelData.icon.length > 0
                        text: cell.modelData.icon || ""
                        color: cell.sel ? ThemeLinear.accent : ThemeLinear.muted
                        font.family: Theme.type.icons
                        font.pixelSize: Theme.type.iconXS
                    }
                    Text {
                        text: cell.modelData.label !== undefined ? cell.modelData.label : String(cell.modelData)
                        color: cell.sel ? ThemeLinear.accent : ThemeLinear.muted
                        font.family: Theme.type.micro.family
                        font.pixelSize: Theme.type.micro.size
                        font.weight: cell.sel ? 600 : 500
                        font.letterSpacing: Theme.type.micro.tracking
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: ma
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        seg.selectedIndex = cell.index
                        seg.selected(cell.index)
                    }
                }
            }
        }
    }
}
