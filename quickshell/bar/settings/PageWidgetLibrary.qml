pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/services"
import "root:/widgets/desktop"
import "."
import "material"
import QtQuick
import QtQuick.Layouts

// Settings → Widgets → Widget library.
// Реєстр власних віджетів: бібліотека, ~/.config/edots/widgets, віджети плагінів.
// Перемикач вмикає віджет на столі; опції з widget.json малюються автоматично; новий віджет створюється одним кліком.
Item {
    id: root

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + Theme.space.xl

    property bool creating: false
    property string newTemplate: "basic"
    property var expanded: ({})
    function isOpen(id) { return expanded[id] === true }
    function toggleOpen(id) {
        const e = Object.assign({}, expanded)
        e[id] = !e[id]
        expanded = e
    }

    component Chip: Rectangle {
        id: chip
        property string label: ""
        implicitWidth: chipText.implicitWidth + Theme.space.md * 2
        implicitHeight: chipText.implicitHeight + Theme.space.xs * 2
        radius: height / 2
        color: Theme.settings.nothing ? "transparent" : Theme.color.surfaceContainerHighest
        border.width: Theme.settings.nothing ? 1 : 0
        border.color: Theme.alpha(Theme.color.fgSurface, 0.18)
        ThemedText {
            id: chipText
            anchors.centerIn: parent
            text: chip.label
            style: Theme.type.labelSmall
            color: Theme.color.fgSurfaceVariant
        }
    }

    ColumnLayout {
        id: col
        width: parent.width
        spacing: Theme.space.md

        // ---------------------------------------------------------------- шапка
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Theme.space.lg
            Layout.leftMargin: Theme.space.md
            Layout.rightMargin: Theme.space.sm
            spacing: Theme.space.sm

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                ThemedText {
                    Layout.fillWidth: true
                    text: Lang.t("wl.title").toUpperCase()
                    style: Theme.type.labelMedium
                    emphasized: true
                    color: Theme.settings.nothing ? Theme.color.fgSurfaceVariant : Theme.color.primary
                    font.letterSpacing: (Theme.settings.nothing ? 2.5 : 1.2) * Theme.space.k
                }
                ThemedText {
                    Layout.fillWidth: true
                    text: Lang.tn("wl.count", (WidgetRegistry.items || []).length)
                    style: Theme.type.bodySmall
                    color: Theme.color.fgSurfaceVariant
                }
            }
            MaterialButton {
                text: Lang.t("wl.new")
                icon: "add"
                style: "filled"
                onClicked: root.creating = !root.creating
            }
            MaterialButton {
                text: Lang.t("wl.refresh")
                icon: "refresh"
                style: "tonal"
                enabled_: !WidgetRegistry.loading
                onClicked: WidgetRegistry.reload()
            }
            MaterialButton {
                text: Lang.t("wl.folder")
                icon: "folder_open"
                style: "outlined"
                onClicked: WidgetRegistry.openFolder()
            }
        }

        ThemedText {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.space.md
            Layout.rightMargin: Theme.space.md
            text: Lang.t("wl.hint")
            style: Theme.type.bodySmall
            color: Theme.color.fgSurfaceVariant
            wrapMode: Text.Wrap
        }

        ThemedText {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.space.lg
            visible: WidgetRegistry.error.length > 0
            text: WidgetRegistry.error
            style: Theme.type.bodySmall
            color: Theme.color.error
            wrapMode: Text.Wrap
        }
        ThemedText {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.space.lg
            visible: WidgetRegistry.created.length > 0
            text: Lang.t("wl.created") + WidgetRegistry.created
            style: Theme.type.bodySmall
            color: Theme.color.fgSurfaceVariant
            wrapMode: Text.WrapAnywhere
        }

        // ---------------------------------------------------------------- створення
        Rectangle {
            Layout.fillWidth: true
            visible: root.creating
            implicitHeight: newCol.implicitHeight + Theme.space.lg * 2
            radius: Theme.shape.cardLarge
            color: Theme.color.surfaceContainer
            border.width: Theme.settings.nothing ? 1 : 0
            border.color: Theme.alpha(Theme.color.fgSurface, 0.16)

            ColumnLayout {
                id: newCol
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Theme.space.lg }
                spacing: Theme.space.md

                MaterialTextField {
                    id: idField
                    Layout.fillWidth: true
                    label: Lang.t("wl.id")
                    placeholder: "my-widget"
                }
                MaterialTextField {
                    id: nameField
                    Layout.fillWidth: true
                    label: Lang.t("wl.name")
                    placeholder: "My widget"
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.space.md
                    ThemedText {
                        text: Lang.t("wl.template")
                        style: Theme.type.bodyMedium
                        color: Theme.color.fgSurfaceVariant
                    }
                    MaterialSegmented {
                        options: [Lang.t("wl.tplBasic"), Lang.t("wl.tplDots"), Lang.t("wl.tplText")]
                        selectedIndex: ["basic", "dots", "text"].indexOf(root.newTemplate)
                        onSelected: i => root.newTemplate = ["basic", "dots", "text"][i]
                    }
                    Item { Layout.fillWidth: true }
                    MaterialButton {
                        text: Lang.t("wl.cancel")
                        style: "text"
                        onClicked: root.creating = false
                    }
                    MaterialButton {
                        text: Lang.t("wl.create")
                        icon: "check"
                        style: "filled"
                        enabled_: idField.text.trim().length > 0
                        onClicked: {
                            if (WidgetRegistry.create(idField.text.trim(), nameField.text.trim(), root.newTemplate)) {
                                idField.text = ""
                                nameField.text = ""
                                root.creating = false
                            }
                        }
                    }
                }
            }
        }

        // ---------------------------------------------------------------- зламані манифести
        Rectangle {
            Layout.fillWidth: true
            visible: (WidgetRegistry.errors || []).length > 0
            implicitHeight: errCol.implicitHeight + Theme.space.lg * 2
            radius: Theme.shape.cardLarge
            color: Theme.color.errorContainer

            ColumnLayout {
                id: errCol
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Theme.space.lg }
                spacing: Theme.space.xs
                ThemedText {
                    Layout.fillWidth: true
                    text: Lang.tn("wl.errors", (WidgetRegistry.errors || []).length)
                    style: Theme.type.titleSmall
                    emphasized: true
                    color: Theme.color.fgErrorContainer
                }
                Repeater {
                    model: WidgetRegistry.errors || []
                    delegate: ThemedText {
                        required property var modelData
                        Layout.fillWidth: true
                        text: modelData.name + " — " + modelData.error
                        style: Theme.type.bodySmall
                        color: Theme.color.fgErrorContainer
                        wrapMode: Text.Wrap
                    }
                }
            }
        }

        ThemedText {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.space.lg
            visible: (WidgetRegistry.items || []).length === 0 && !WidgetRegistry.loading
            text: Lang.t("wl.empty")
            style: Theme.type.bodyMedium
            color: Theme.color.fgSurfaceVariant
        }

        // ---------------------------------------------------------------- картки віджетів
        Repeater {
            model: WidgetRegistry.items || []
            delegate: Rectangle {
                id: card
                required property var modelData
                readonly property string wid: modelData.id
                readonly property bool on: WidgetsConfig.enabledOf(wid)
                readonly property var vals: WidgetRegistry.optionValues(wid)

                Layout.fillWidth: true
                implicitHeight: cardCol.implicitHeight + Theme.space.lg * 2
                radius: Theme.shape.cardLarge
                color: Theme.settings.nothing ? "transparent" : Theme.color.surfaceContainer
                border.width: Theme.settings.nothing ? 1 : 0
                border.color: Theme.alpha(Theme.color.fgSurface, 0.16)

                ColumnLayout {
                    id: cardCol
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Theme.space.lg }
                    spacing: Theme.space.sm

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.space.md

                        Rectangle {
                            implicitWidth: Theme.components.dp(44)
                            implicitHeight: implicitWidth
                            radius: Theme.shape.radius("lg", height)
                            color: Theme.settings.nothing ? "transparent" : Theme.color.primaryContainer
                            border.width: Theme.settings.nothing ? 1 : 0
                            border.color: Theme.alpha(Theme.color.fgSurface, 0.22)
                            Text {
                                anchors.centerIn: parent
                                text: card.modelData.icon || "widgets"
                                font { family: Theme.type.icons; pixelSize: Theme.type.iconM }
                                color: Theme.settings.nothing ? Theme.color.fgSurface : Theme.color.fgPrimaryContainer
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            ThemedText {
                                Layout.fillWidth: true
                                text: card.modelData.name
                                style: Theme.type.titleMedium
                                emphasized: true
                                elide: Text.ElideRight
                            }
                            ThemedText {
                                Layout.fillWidth: true
                                text: card.wid + (card.modelData.version ? "  ·  v" + card.modelData.version : "")
                                style: Theme.type.bodySmall
                                color: Theme.color.fgSurfaceVariant
                                elide: Text.ElideRight
                            }
                        }
                        MaterialIconButton {
                            visible: (card.modelData.options || []).length > 0 || card.on
                            icon: root.isOpen(card.wid) ? "expand_less" : "tune"
                            tooltip: Lang.t("wl.options")
                            onClicked: root.toggleOpen(card.wid)
                        }
                        MaterialSwitch {
                            Layout.alignment: Qt.AlignVCenter
                            checked: card.on
                            onToggled: WidgetsConfig.setEnabled(card.wid, !card.on)
                        }
                    }

                    ThemedText {
                        Layout.fillWidth: true
                        visible: !!card.modelData.description && card.modelData.description.length > 0
                        text: card.modelData.description
                        style: Theme.type.bodyMedium
                        color: Theme.color.fgSurfaceVariant
                        wrapMode: Text.Wrap
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.space.sm
                        Chip { label: Lang.t("wl.src." + card.modelData.source) }
                        Chip { visible: !!card.modelData.plugin; label: card.modelData.plugin }
                        Chip { visible: !!card.modelData.author; label: card.modelData.author }
                        Item { Layout.fillWidth: true }
                    }

                    // ---- розгорнуті налаштування
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.isOpen(card.wid)
                        spacing: Theme.space.md

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.space.md
                            ThemedText {
                                Layout.preferredWidth: Theme.components.dp(120)
                                text: Lang.t("wl.size")
                                style: Theme.type.bodyMedium
                            }
                            MaterialSlider {
                                Layout.fillWidth: true
                                value: (WidgetsConfig.scaleOf(card.wid) - 0.5) / 2
                                showValue: true
                                decimals: 2
                                suffix: "×"
                                onMoved: v => WidgetsConfig.setScale(card.wid, 0.5 + v * 2)
                            }
                        }

                        Repeater {
                            model: card.modelData.options || []
                            delegate: RowLayout {
                                id: optRow
                                required property var modelData
                                readonly property var o: modelData
                                Layout.fillWidth: true
                                spacing: Theme.space.md

                                ColumnLayout {
                                    Layout.preferredWidth: Theme.components.dp(120)
                                    Layout.alignment: Qt.AlignTop
                                    spacing: 0
                                    ThemedText {
                                        Layout.fillWidth: true
                                        text: optRow.o.label
                                        style: Theme.type.bodyMedium
                                        wrapMode: Text.Wrap
                                    }
                                    ThemedText {
                                        Layout.fillWidth: true
                                        visible: !!optRow.o.desc
                                        text: optRow.o.desc || ""
                                        style: Theme.type.bodySmall
                                        color: Theme.color.fgSurfaceVariant
                                        wrapMode: Text.Wrap
                                    }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    implicitHeight: optLoader.item ? optLoader.item.implicitHeight : 0
                                    Loader {
                                        id: optLoader
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        sourceComponent: optRow.o.type === "bool" ? boolC
                                                       : optRow.o.type === "number" ? numC
                                                       : optRow.o.type === "choice" ? choiceC : textC
                                    }
                                }

                                Component {
                                    id: boolC
                                    Item {
                                        implicitHeight: sw.implicitHeight
                                        MaterialSwitch {
                                            id: sw
                                            anchors.left: parent.left
                                            checked: card.vals[optRow.o.key] === true
                                            onToggled: WidgetsConfig.setOpt(card.wid, optRow.o.key, !checked)
                                        }
                                    }
                                }
                                Component {
                                    id: numC
                                    MaterialSlider {
                                        readonly property real lo: optRow.o.min
                                        readonly property real hi: optRow.o.max
                                        value: hi > lo ? (Number(card.vals[optRow.o.key]) - lo) / (hi - lo) : 0
                                        showValue: true
                                        decimals: optRow.o.step >= 1 ? 0 : 2
                                        onMoved: v => {
                                            const step = optRow.o.step || 1
                                            const raw = lo + v * (hi - lo)
                                            WidgetsConfig.setOpt(card.wid, optRow.o.key, Math.round(raw / step) * step)
                                        }
                                    }
                                }
                                Component {
                                    id: choiceC
                                    MaterialSegmented {
                                        options: optRow.o.options || []
                                        selectedIndex: Math.max(0, (optRow.o.options || []).indexOf(card.vals[optRow.o.key]))
                                        onSelected: i => WidgetsConfig.setOpt(card.wid, optRow.o.key, optRow.o.options[i])
                                    }
                                }
                                Component {
                                    id: textC
                                    MaterialTextField {
                                        text: String(card.vals[optRow.o.key] === undefined ? "" : card.vals[optRow.o.key])
                                        placeholder: String(optRow.o.default === undefined ? "" : optRow.o.default)
                                        onAccepted: WidgetsConfig.setOpt(card.wid, optRow.o.key, text)
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.space.sm
                            MaterialButton {
                                text: Lang.t("wl.resetPos")
                                icon: "my_location"
                                style: "tonal"
                                onClicked: WidgetsConfig.resetPosition(card.wid)
                            }
                            MaterialButton {
                                visible: (card.modelData.options || []).length > 0
                                text: Lang.t("wl.resetOpts")
                                icon: "restart_alt"
                                style: "outlined"
                                onClicked: WidgetsConfig.resetOpts(card.wid)
                            }
                            Item { Layout.fillWidth: true }
                        }
                    }
                }
            }
        }
    }
}
