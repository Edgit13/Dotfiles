pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/lockscreen"
import "."
import "material"
import QtQuick
import QtQuick.Layouts

// Settings → Punktum. Власна сторінка дизайну: варіант (монохром / extended), стиль локскріну
// (field — крапкове поле, band — плакат без крапок), сила й поступові крапки. Усе — ті самі ключі Settings,
// що й на сторінці «Вигляд», тож обидва місця завжди показують однакове.
Item {
    id: root

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + Theme.space.xl

    readonly property string design: ThemeSettings.design
    readonly property string lockStyle: ThemeSettings.punktumLock
    readonly property var powers: ["full", "balanced", "light"]

    function put(key, value) { Settings.set("theme", key, value) }

    // ---- картка вибору з малюнком ----
    component Choice: Rectangle {
        id: ch
        property bool selected: false
        property string title: ""
        property string desc: ""
        default property alias art: artBox.data
        signal picked()

        Layout.fillWidth: true
        Layout.alignment: Qt.AlignTop
        implicitHeight: chCol.implicitHeight + Theme.space.lg * 2
        radius: Theme.shape.cardLarge
        color: selected ? Theme.color.primaryContainer : Theme.color.surfaceContainerHigh
        border.width: selected ? 2 : 0
        border.color: Theme.color.primary
        Behavior on color { ColorAnimation { duration: ThemePunktum.ms("hover") } }

        ColumnLayout {
            id: chCol
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Theme.space.lg }
            spacing: Theme.space.sm
            Item {
                id: artBox
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(width * 9 / 16)
                clip: true
            }
            ThemedText {
                Layout.fillWidth: true
                text: ch.title
                style: Theme.type.titleMedium
                emphasized: true
                color: ch.selected ? Theme.color.fgPrimaryContainer : Theme.color.fgSurface
            }
            ThemedText {
                Layout.fillWidth: true
                text: ch.desc
                style: Theme.type.bodySmall
                color: ch.selected ? Theme.color.fgPrimaryContainer : Theme.color.fgSurfaceVariant
                wrapMode: Text.Wrap
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: ch.picked()
        }
    }

    component Heading: ThemedText {
        Layout.fillWidth: true
        Layout.topMargin: Theme.space.lg
        Layout.leftMargin: Theme.space.md
        style: Theme.type.labelMedium
        emphasized: true
        color: Theme.color.primary
        font.letterSpacing: 1.2 * Theme.space.k
    }

    ColumnLayout {
        id: col
        width: parent.width
        spacing: Theme.space.md

        // ---------------------------------------------------------------- шапка
        ThemedText {
            Layout.fillWidth: true
            Layout.topMargin: Theme.space.lg
            Layout.leftMargin: Theme.space.md
            text: Lang.t("page.punktum")
            style: Theme.type.headlineSmall
            emphasized: true
        }
        ThemedText {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.space.md
            Layout.rightMargin: Theme.space.md
            text: Lang.t("pk.sub")
            style: Theme.type.bodyMedium
            color: Theme.color.fgSurfaceVariant
            wrapMode: Text.Wrap
        }

        // ---------------------------------------------------------------- варіант
        Heading { text: Lang.t("pk.variant").toUpperCase() }
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.space.md
            Choice {
                selected: root.design === "punktum"
                title: Lang.t("pk.variantMono")
                desc: Lang.t("pk.variantMonoDesc")
                onPicked: root.put("design", "punktum")
                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: Theme.color.surface
                    Row {
                        anchors.centerIn: parent
                        spacing: parent.width * 0.04
                        Repeater {
                            model: [0.08, 0.2, 0.42, 0.7, 0.9]
                            Rectangle { required property real modelData; width: parent.parent.width * 0.12; height: width; radius: width / 2; color: Qt.hsla(0, 0, modelData, 1) }
                        }
                    }
                }
            }
            Choice {
                selected: root.design === "punktum-extended"
                title: Lang.t("pk.variantExt")
                desc: Lang.t("pk.variantExtDesc")
                onPicked: root.put("design", "punktum-extended")
                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: Theme.color.surface
                    Row {
                        anchors.centerIn: parent
                        spacing: parent.width * 0.04
                        Repeater {
                            model: [0.02, 0.1, 0.38, 0.58, 0.8]
                            Rectangle { required property real modelData; width: parent.parent.width * 0.12; height: width; radius: width / 2; color: Qt.hsla(modelData, 0.55, 0.6, 1) }
                        }
                    }
                }
            }
        }
        ThemedText {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.space.md
            visible: !Theme.punktum
            text: Lang.t("pk.notActive")
            style: Theme.type.bodySmall
            color: Theme.color.fgSurfaceVariant
        }

        // ---------------------------------------------------------------- стиль локскріну
        Heading { text: Lang.t("pk.lock").toUpperCase() }
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.space.md
            Choice {
                selected: root.lockStyle === "field"
                title: Lang.t("pk.lockField")
                desc: Lang.t("pk.lockFieldDesc")
                onPicked: root.put("punktumLock", "field")
                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: Theme.color.surface
                    Repeater {
                        model: 70
                        Rectangle {
                            required property int index
                            readonly property real u: ((index % 10) + 0.5) / 10
                            readonly property real v: (Math.floor(index / 10) + 0.5) / 7
                            readonly property real s: Math.max(0, 1 - Math.hypot(u - 0.5, (v - 0.5) * 0.7) * 1.9)
                            width: parent.width / 10 * 0.85 * Math.sqrt(s)
                            height: width
                            radius: width / 2
                            x: u * parent.width - width / 2
                            y: v * parent.height - height / 2
                            color: Theme.color.fgSurface
                        }
                    }
                }
            }
            Choice {
                selected: root.lockStyle === "band"
                title: Lang.t("pk.lockBand")
                desc: Lang.t("pk.lockBandDesc")
                onPicked: root.put("punktumLock", "band")
                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: Theme.color.surface
                    clip: true
                    Rectangle { width: parent.width * 1.4; height: parent.height * 0.16; x: -parent.width * 0.2; y: parent.height * 0.12; rotation: -7; color: Theme.color.fgSurface }
                    Rectangle { width: parent.width * 1.4; height: parent.height * 0.16; x: -parent.width * 0.2; y: parent.height * 0.74; rotation: -7; color: Theme.color.surfaceContainerHighest }
                    Text {
                        anchors.centerIn: parent
                        text: "12:30"
                        color: Theme.color.fgSurface
                        font { family: ThemePunktum.display; pixelSize: parent.height * 0.34; weight: Font.Black }
                    }
                }
            }
        }

        // Band wallpaper option
        Rectangle {
            Layout.fillWidth: true
            visible: root.lockStyle === "band"
            implicitHeight: bandWallpaperRow.implicitHeight + Theme.space.lg * 2
            radius: Theme.shape.cardLarge
            color: Theme.color.surfaceContainer
            RowLayout {
                id: bandWallpaperRow
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Theme.space.lg }
                spacing: Theme.space.md
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    ThemedText { Layout.fillWidth: true; text: Lang.t("pk.bandWallpaper"); style: Theme.type.titleSmall; emphasized: true }
                    ThemedText { Layout.fillWidth: true; text: Lang.t("pk.bandWallpaperDesc"); style: Theme.type.bodySmall; color: Theme.color.fgSurfaceVariant; wrapMode: Text.Wrap }
                }
                MaterialSwitch {
                    checked: ThemeSettings.punktumBandWallpaper
                    onToggled: root.put("punktumBandWallpaper", !ThemeSettings.punktumBandWallpaper)
                }
            }
        }

        // ---------------------------------------------------------------- прев'ю
        Heading { text: Lang.t("pk.preview").toUpperCase() }
        Item {
            id: previewBox
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(root.width - Theme.space.xl * 2, Theme.components.dp(640))
            Layout.preferredHeight: Math.round(Layout.preferredWidth * 9 / 16)
            Loader {
                anchors.fill: parent
                active: Theme.punktum
                sourceComponent: Component { LockPreview { editable: false } }
            }
            ThemedText {
                anchors.centerIn: parent
                visible: !Theme.punktum
                text: Lang.t("pk.previewOff")
                style: Theme.type.bodyMedium
                color: Theme.color.fgSurfaceVariant
            }
        }

        // ---------------------------------------------------------------- продуктивність
        Heading { text: Lang.t("pk.perf").toUpperCase() }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: perfCol.implicitHeight + Theme.space.lg * 2
            radius: Theme.shape.cardLarge
            color: Theme.color.surfaceContainer

            ColumnLayout {
                id: perfCol
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Theme.space.lg }
                spacing: Theme.space.md

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.space.md
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        ThemedText { Layout.fillWidth: true; text: Lang.t("pk.power"); style: Theme.type.titleSmall; emphasized: true }
                        ThemedText { Layout.fillWidth: true; text: Lang.t("pk.powerDesc"); style: Theme.type.bodySmall; color: Theme.color.fgSurfaceVariant; wrapMode: Text.Wrap }
                    }
                    MaterialSegmented {
                        options: root.powers.map(function (p) { return Lang.opt("theme", "punktumPower", p) })
                        selectedIndex: Math.max(0, root.powers.indexOf(ThemeSettings.punktumPower))
                        onSelected: i => root.put("punktumPower", root.powers[i])
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.space.md
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        ThemedText { Layout.fillWidth: true; text: Lang.t("pk.progressive"); style: Theme.type.titleSmall; emphasized: true }
                        ThemedText { Layout.fillWidth: true; text: Lang.t("pk.progressiveDesc"); style: Theme.type.bodySmall; color: Theme.color.fgSurfaceVariant; wrapMode: Text.Wrap }
                    }
                    MaterialSwitch {
                        checked: ThemeSettings.punktumProgressive
                        onToggled: root.put("punktumProgressive", !ThemeSettings.punktumProgressive)
                    }
                }
            }
        }
    }
}
