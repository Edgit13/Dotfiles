pragma ComponentBehavior: Bound

import "root:/theme"
import "root:/linear"
import QtQuick
import QtQuick.Layouts
import "FileUtil.js" as FU

Rectangle {
    id: side

    property var controller

    implicitWidth: Theme.components.dp(198)
    color: Theme.linear ? ThemeLinear.panel : Theme.color.surfaceContainerLow

    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 1
        color: Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant
        opacity: 0.6
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.space.sm
        spacing: Theme.space.xs

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.space.sm
            Layout.rightMargin: Theme.space.sm
            Layout.topMargin: Theme.space.xs
            Layout.bottomMargin: Theme.space.xs
            spacing: Theme.space.sm

            LinearLabel {
                visible: Theme.linear
                index: "01"
                value: "Places"
                accent: true
                strong: true
            }
            ThemedText {
                visible: !Theme.linear
                Layout.fillWidth: true
                text: "Places"
                style: Theme.type.labelMedium
                emphasized: true
                color: Theme.color.fgSurfaceVariant
            }
            Item { Layout.fillWidth: true }
        }

        ListView {
            id: placesView
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: side.controller ? side.controller.places : []
            spacing: Theme.space.listGap
            boundsBehavior: Flickable.StopAtBounds

            delegate: Rectangle {
                id: place
                required property var modelData
                required property int index

                readonly property bool current: side.controller
                    && side.controller.path === modelData.path
                readonly property bool hot: placeArea.containsMouse

                width: ListView.view.width
                height: Theme.linear ? Theme.components.dp(32)
                                     : Theme.components.dp(42)
                radius: Theme.linear ? 0 : Theme.shape.navItem
                color: place.current
                    ? (Theme.linear ? ThemeLinear.accentWash : Theme.color.secondaryContainer)
                    : place.hot
                        ? (Theme.linear ? ThemeLinear.ghost : Theme.color.surfaceContainerHigh)
                        : "transparent"

                Rectangle {
                    visible: Theme.linear && place.current
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 2
                    color: ThemeLinear.accent
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.space.md
                    anchors.rightMargin: Theme.space.sm
                    spacing: Theme.space.sm

                    Text {
                        text: FU.iconForPlace(place.modelData.icon)
                        color: place.current
                            ? (Theme.linear ? ThemeLinear.accent : Theme.color.fgSecondaryContainer)
                            : (Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant)
                        font.family: Theme.type.icons
                        font.pixelSize: Theme.type.iconXS
                    }
                    ThemedText {
                        Layout.fillWidth: true
                        text: place.modelData.label || ""
                        style: Theme.linear ? Theme.type.data : Theme.type.labelLarge
                        color: place.current
                            ? (Theme.linear ? ThemeLinear.ink : Theme.color.fgSecondaryContainer)
                            : Theme.color.fgSurface
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: placeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: side.controller.navigate(place.modelData.path, true)
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.linear ? ThemeLinear.rule : Theme.color.outlineVariant
            opacity: 0.6
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.space.sm
            Layout.rightMargin: Theme.space.sm
            Layout.bottomMargin: Theme.space.xs
            spacing: 1

            ThemedText {
                Layout.fillWidth: true
                text: side.controller
                    ? (side.controller.loading ? "SCANNING…"
                       : side.controller.shown + " ITEM"
                         + (side.controller.shown === 1 ? "" : "S"))
                    : ""
                style: Theme.linear ? Theme.type.micro : Theme.type.labelSmall
                color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
            }
            ThemedText {
                visible: !Theme.linear
                Layout.fillWidth: true
                text: "EDOTS FILES"
                style: Theme.type.labelSmall
                color: Theme.color.fgSurfaceVariant
                opacity: 0.7
            }
        }
    }
}
