pragma ComponentBehavior: Bound
import ".."
import "../material"
import "root:/theme"
import Quickshell
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: r
    required property string cat
    required property string key
    required property var field

    Layout.fillWidth: true
    spacing: M3.s12
    visible: SettingsSearch.matches(Lang.searchText(r.cat, r.key, r.field))

    readonly property color value: Settings.get(r.cat, r.key)

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        Text {
            Layout.fillWidth: true
            text: Theme.linear ? ThemeLinear.code(Lang.label(r.cat, r.key, r.field)) : Lang.label(r.cat, r.key, r.field)
            color: Theme.linear ? ThemeLinear.ink : M3.m3OnSurface
            font: Theme.linear ? Theme.type.data : M3.bodyLarge
        }
        Text {
            Layout.fillWidth: true
            visible: Lang.desc(r.cat, r.key, r.field).length > 0
            text: Lang.desc(r.cat, r.key, r.field)
            color: M3.m3OnSurfaceVariant
            font: M3.bodySmall
            wrapMode: Text.Wrap
        }
    }

    Text {
        text: String(Settings.get(r.cat, r.key))
        color: M3.m3OnSurfaceVariant
        font: M3.monoMedium
    }

    Rectangle {
        id: swatch
        implicitWidth: Theme.linear ? 26 : 32; implicitHeight: Theme.linear ? 26 : 32
        radius: Theme.linear ? 0 : M3.rS
        color: r.value
        border.width: 1
        border.color: Theme.linear ? ThemeLinear.line : M3.outline
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: popup.visible = !popup.visible
        }
    }

    ResetDot { cat: r.cat; key: r.key }

    Rectangle {
        id: popup
        visible: false
        z: 100
        width: 220
        height: 130
        x: swatch.x - width + swatch.width
        y: swatch.y + swatch.height + 6
        radius: M3.rM
        color: M3.surfaceContainerHigh
        border.width: 1
        border.color: M3.outlineVariant

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: M3.s12
            spacing: M3.s8

            Text { text: Lang.t("ui.pickColor"); color: M3.m3OnSurface; font: M3.labelLarge }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 32
                radius: M3.rS
                color: M3.surfaceContainer
                border.width: 1
                border.color: hexField.activeFocus ? (Theme.settings.nothing ? M3.m3OnSurface : M3.primary) : M3.outline

                TextInput {
                    id: hexField
                    anchors.fill: parent
                    anchors.leftMargin: M3.s12
                    anchors.rightMargin: M3.s12
                    verticalAlignment: TextInput.AlignVCenter
                    color: M3.m3OnSurface
                    font: M3.monoMedium
                    text: String(Settings.get(r.cat, r.key))
                    onAccepted: {
                        const v = text.trim()
                        if (/^#[0-9a-fA-F]{6}$/.test(v)) {
                            Settings.set(r.cat, r.key, v)
                            popup.visible = false
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: M3.s8
                Repeater {
                    model: ["#74e7c8", "#d27c79", "#d1df9f", "#90d5c2", "#31816c"]
                    Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 24
                        radius: M3.rS
                        color: modelData
                        border.width: 1
                        border.color: M3.outlineVariant
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Settings.set(r.cat, r.key, modelData)
                                popup.visible = false
                            }
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }
}
