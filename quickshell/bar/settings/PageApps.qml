pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/linear"
import "."
import "material"
import Quickshell
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Settings → Applications.
//
// Nine roles the whole session should agree on. The page only reports what
// AppsService returns; the script does the writing, so `edots apps set` and
// this window are interchangeable.
Item {
    id: root

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + Theme.space.xl

    readonly property var groups: [
        { key: "web",   label: "app.group.web",   roles: ["browser", "mail", "terminal"] },
        { key: "files", label: "app.group.files", roles: ["fileManager", "archive"] },
        { key: "docs",  label: "app.group.docs",  roles: ["editor", "pdfViewer"] },
        { key: "media", label: "app.group.media", roles: ["imageViewer", "videoPlayer"] }
    ]

    // One flat model keeps the delegate context simple: a QVariantMap nested
    // inside another Repeater is not a reliable modelData source in QML.
    readonly property var rows: {
        const out = []
        for (let g = 0; g < groups.length; g++) {
            const group = groups[g]
            out.push({ header: true, label: group.label, index: g })
            for (let r = 0; r < group.roles.length; r++)
                out.push({ header: false, role: group.roles[r] })
        }
        return out
    }

    function configured(role) {
        const v = Settings.get("apps", role)
        return !!(v && typeof v === "object" && (v.desktop || v.exec))
    }
    function entryFor(role) {
        const v = Settings.get("apps", role)
        if (v && typeof v === "object" && (v.desktop || v.exec)) return v
        return AppsService.detected[role] || null
    }
    function roleLabel(role) { return Lang.t("app.role." + role) }
    function roleIcon(role) {
        const icons = {
            browser: "public", mail: "mail", terminal: "terminal",
            fileManager: "folder", archive: "folder_zip",
            editor: "edit_document", pdfViewer: "picture_as_pdf",
            imageViewer: "image", videoPlayer: "movie"
        }
        return icons[role] || "apps"
    }
    function roleDescription(role) {
        return Lang.t("app.desc." + role)
    }

    function openPicker(role) {
        picker.role = role
        pickerSearch.clear()
        picker.showAll = false
        custom.clear()
        picker.open = true
        AppsService.loadRoleApps(role, false)
        Qt.callLater(pickerSearch.focusInput)
    }

    component AppIcon: Item {
        id: icon

        property string name: ""
        property string fallback: "apps"

        readonly property string source: icon.name.length > 0
            ? Quickshell.iconPath(icon.name, "")
            : ""

        Image {
            id: img
            anchors.fill: parent
            source: icon.source
            visible: icon.source.length > 0 && img.status === Image.Ready
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
        }
        Text {
            anchors.centerIn: parent
            visible: !img.visible
            text: icon.fallback
            color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
            font.family: Theme.type.icons
            font.pixelSize: Theme.type.iconM
        }
    }

    component RoleCard: Rectangle {
        id: card
        required property string role
        required property var page

        readonly property var app: card.page.entryFor(card.role)
        readonly property bool chosen: card.page.configured(card.role)

        Layout.fillWidth: true
        implicitHeight: cardRow.implicitHeight + Theme.space.lg * 2
        radius: Theme.linear ? Theme.shape.field : Theme.shape.cardLarge
        color: Theme.linear ? ThemeLinear.panel
             : Theme.settings.nothing ? Theme.color.surfaceContainerLowest
             : Theme.color.surfaceContainer
        border.width: 1
        border.color: hover.hovered
            ? (Theme.linear ? ThemeLinear.accentLine : Theme.color.primary)
            : (Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant)
        Behavior on border.color { MotionColorAnimation { role: "hover" } }

        HoverHandler { id: hover }

        RowLayout {
            id: cardRow
            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
                leftMargin: Theme.space.lg
                rightMargin: Theme.space.lg
            }
            spacing: Theme.space.lg

            Rectangle {
                Layout.preferredWidth: Theme.components.dp(46)
                Layout.preferredHeight: Layout.preferredWidth
                radius: Theme.linear ? Theme.shape.field : Theme.shape.card
                color: Theme.linear ? "transparent"
                     : Theme.settings.nothing ? "transparent" : Theme.color.surfaceContainerHighest
                border.width: Theme.linear || Theme.settings.nothing ? 1 : 0
                border.color: Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant

                AppIcon {
                    anchors.fill: parent
                    anchors.margins: Theme.space.sm
                    name: card.app ? (card.app.icon || "") : ""
                    fallback: card.page.roleIcon(card.role)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.space.xxs

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.space.sm
                    ThemedText {
                        Layout.fillWidth: true
                        text: Theme.linear ? ThemeLinear.code(card.page.roleLabel(card.role))
                                          : card.page.roleLabel(card.role)
                        style: Theme.linear ? Theme.type.microStrong : Theme.type.labelMedium
                        emphasized: true
                        color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
                    }
                    Rectangle {
                        visible: !card.chosen
                        implicitWidth: autoTag.implicitWidth + Theme.space.sm * 2
                        implicitHeight: autoTag.implicitHeight + Theme.space.xxs * 2
                        radius: Theme.linear ? 0 : height / 2
                        color: Theme.linear ? "transparent"
                             : Theme.settings.nothing ? "transparent" : Theme.color.secondaryContainer
                        border.width: Theme.linear || Theme.settings.nothing ? 1 : 0
                        border.color: Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant
                        Text {
                            id: autoTag
                            anchors.centerIn: parent
                            text: Lang.t("app.auto").toUpperCase()
                            color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSecondaryContainer
                            font.family: Theme.linear ? Theme.type.microStrong.family : Theme.type.labelSmall.family
                            font.pixelSize: Theme.linear ? Theme.type.microStrong.size : Theme.type.labelSmall.size
                            font.letterSpacing: Theme.linear ? Theme.type.microStrong.tracking : 0.6
                        }
                    }
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: card.app ? (card.app.name || card.app.exec || "—") : Lang.t("app.none")
                    style: Theme.linear ? Theme.type.dataLarge : Theme.type.titleMedium
                    color: Theme.linear ? ThemeLinear.ink : Theme.color.fgSurface
                    elide: Text.ElideRight
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: {
                        if (!card.app) return card.page.roleDescription(card.role)
                        if (card.app.custom) return Lang.t("app.customEntry") + " · " + (card.app.exec || "")
                        return (card.app.desktop || "") + (card.app.genericName ? "  ·  " + card.app.genericName : "")
                    }
                    style: Theme.type.bodySmall
                    color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
                    elide: Text.ElideRight
                }
            }

            MaterialButton {
                text: Lang.t("app.change")
                icon: "swap_horiz"
                style: Theme.linear ? "outlined" : "tonal"
                onClicked: card.page.openPicker(card.role)
            }
        }
    }

    ColumnLayout {
        id: col
        width: parent.width
        spacing: Theme.space.md

        // ── header ──
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Theme.space.md
            Layout.leftMargin: Theme.space.md
            Layout.rightMargin: Theme.space.sm
            spacing: Theme.space.sm

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                ThemedText {
                    Layout.fillWidth: true
                    text: Lang.t("page.apps").toUpperCase()
                    style: Theme.type.labelMedium
                    emphasized: true
                    color: Theme.settings.nothing ? Theme.color.fgSurfaceVariant : Theme.color.primary
                    font.letterSpacing: (Theme.settings.nothing ? 2.5 : 1.2) * Theme.space.k
                }
                ThemedText {
                    Layout.fillWidth: true
                    text: AppsService.scanning
                        ? Lang.t("app.scanning")
                        : Lang.tn("app.count", AppsService.apps.length)
                    style: Theme.type.bodySmall
                    color: Theme.color.fgSurfaceVariant
                }
            }

            MaterialButton {
                text: Lang.t("app.rescan")
                icon: "refresh"
                style: "outlined"
                enabled_: !AppsService.scanning && !AppsService.busy
                onClicked: AppsService.scan()
            }
            MaterialButton {
                text: Lang.t("app.applyAll")
                icon: "check"
                style: "tonal"
                enabled_: !AppsService.busy
                onClicked: AppsService.applyAll()
            }
        }

        ThemedText {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.space.lg
            Layout.rightMargin: Theme.space.lg
            text: Lang.t("app.intro")
            style: Theme.type.bodyMedium
            color: Theme.color.fgSurfaceVariant
            wrapMode: Text.Wrap
        }

        // ── status ──
        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.space.lg
            Layout.rightMargin: Theme.space.lg
            visible: AppsService.error.length > 0 || AppsService.status.length > 0
            implicitHeight: statusText.implicitHeight + Theme.space.md * 2
            radius: Theme.linear ? 0 : Theme.shape.card
            color: AppsService.error.length > 0
                ? Theme.color.errorContainer
                : Theme.linear ? "transparent" : Theme.color.surfaceContainerLow
            border.width: AppsService.error.length > 0 ? 0 : (Theme.linear ? 1 : 0)
            border.color: ThemeLinear.line
            ThemedText {
                id: statusText
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    margins: Theme.space.md
                }
                text: AppsService.error.length > 0 ? AppsService.error : AppsService.status
                style: Theme.type.bodySmall
                color: AppsService.error.length > 0 ? Theme.color.fgErrorContainer : Theme.color.fgSurfaceVariant
                wrapMode: Text.Wrap
            }
        }

        // ── roles, grouped ──
        Repeater {
            model: root.rows

            ColumnLayout {
                id: groupRow
                required property var modelData

                Layout.fillWidth: true
                Layout.topMargin: groupRow.modelData.header ? Theme.space.sm : 0
                spacing: Theme.space.sm

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: Theme.space.md
                    Layout.rightMargin: Theme.space.md
                    spacing: Theme.space.sm
                    visible: groupRow.modelData.header

                    Text {
                        visible: Theme.linear
                        text: ThemeLinear.index(groupRow.modelData.index + 1)
                        color: ThemeLinear.faint
                        font.family: Theme.type.data.family
                        font.pixelSize: Theme.type.data.size
                    }
                    ThemedText {
                        Layout.fillWidth: true
                        text: Lang.t(groupRow.modelData.label || "")
                        style: Theme.linear ? Theme.type.microStrong : Theme.type.labelLarge
                        emphasized: true
                        color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
                        font.capitalization: Font.AllUppercase
                        font.letterSpacing: Theme.linear ? Theme.type.microStrong.tracking : 1.1
                    }
                    Rectangle {
                        visible: Theme.linear
                        Layout.fillWidth: true
                        height: ThemeLinear.hairline
                        color: ThemeLinear.rule
                    }
                }

                RoleCard {
                    visible: !groupRow.modelData.header
                    page: root
                    role: groupRow.modelData.role || "browser"
                }
            }
        }

        Item { Layout.fillWidth: true; implicitHeight: Theme.space.lg }
    }

    // The Flickable that scrolls this page. The dialog is pinned to its
    // viewport; anchoring to the page itself put it off-screen once scrolled.
    readonly property Item flickItem: {
        let p = root.parent
        while (p && p.contentY === undefined) p = p.parent
        return p
    }

    // ── picker ──
    MaterialDialog {
        id: picker

        anchors.fill: null
        x: 0
        y: root.flickItem ? root.flickItem.contentY : 0
        width: root.width
        height: root.flickItem ? root.flickItem.height : root.height

        property string role: ""
        property bool showAll: false
        readonly property var filtered: {
            const q = pickerSearch.text.trim().toLowerCase()
            const out = []
            const list = AppsService.roleApps || []
            for (let i = 0; i < list.length; i++) {
                const a = list[i]
                if (q.length === 0
                        || String(a.name || "").toLowerCase().indexOf(q) >= 0
                        || String(a.id || "").toLowerCase().indexOf(q) >= 0
                        || String(a.binary || "").toLowerCase().indexOf(q) >= 0)
                    out.push(a)
            }
            return out
        }

        open: false
        title: Lang.t("app.pick.title").replace("{role}", root.roleLabel(picker.role))
        supporting: root.roleDescription(picker.role)

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.space.sm

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space.sm

                MaterialTextField {
                    id: pickerSearch
                    Layout.fillWidth: true
                    placeholder: Lang.t("app.pick.search")
                    onAccepted: {
                        if (picker.filtered.length > 0)
                            root._choose(picker.filtered[0].id)
                    }
                }
                MaterialButton {
                    text: picker.showAll ? Lang.t("app.pick.relevant") : Lang.t("app.pick.all")
                    style: "text"
                    onClicked: {
                        picker.showAll = !picker.showAll
                        AppsService.loadRoleApps(picker.role, picker.showAll)
                    }
                }
            }

            // Automatic
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: autoRow.implicitHeight + Theme.space.md * 2
                radius: Theme.linear ? Theme.shape.field : Theme.shape.card
                color: autoMa.containsMouse && !root.configured(picker.role)
                    ? Theme.alpha(Theme.color.primary, 0.10) : "transparent"
                border.width: 1
                border.color: !root.configured(picker.role)
                    ? (Theme.linear ? ThemeLinear.accentLine : Theme.color.primary)
                    : (Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant)

                RowLayout {
                    id: autoRow
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: Theme.space.md
                        rightMargin: Theme.space.md
                    }
                    spacing: Theme.space.md
                    Text {
                        text: "auto_awesome"
                        color: Theme.linear ? ThemeLinear.accent : Theme.color.primary
                        font.family: Theme.type.icons
                        font.pixelSize: Theme.type.iconM
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        ThemedText {
                            Layout.fillWidth: true
                            text: Lang.t("app.autoTitle")
                            style: Theme.type.titleSmall
                            color: Theme.linear ? ThemeLinear.ink : Theme.color.fgSurface
                        }
                        ThemedText {
                            Layout.fillWidth: true
                            text: Lang.t("app.autoHint")
                            style: Theme.type.bodySmall
                            color: Theme.color.fgSurfaceVariant
                        }
                    }
                    Text {
                        visible: !root.configured(picker.role)
                        text: "check"
                        color: Theme.linear ? ThemeLinear.accent : Theme.color.primary
                        font.family: Theme.type.icons
                        font.pixelSize: Theme.type.iconS
                    }
                }
                MouseArea {
                    id: autoMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root._choose("")
                }
            }

            // Results
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(140, Math.min(Theme.components.dp(290),
                                                              picker.height - Theme.components.dp(360)))

                ListView {
                    id: list
                    anchors.fill: parent
                    clip: true
                    spacing: 0
                    model: picker.filtered
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        id: result
                        required property var modelData
                        required property int index

                        width: list.width
                        height: Theme.components.dp(52)
                        color: resMa.containsMouse
                            ? (Theme.linear ? ThemeLinear.ghost : Theme.color.surfaceContainerHigh)
                            : "transparent"

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: ThemeLinear.hairline
                            color: ThemeLinear.rule
                            visible: Theme.linear
                        }
                        Rectangle {
                            visible: result.modelData.id === root._currentDesktop(picker.role)
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 2
                            color: ThemeLinear.accent
                        }

                        RowLayout {
                            anchors {
                                fill: parent
                                leftMargin: Theme.space.sm
                                rightMargin: Theme.space.md
                            }
                            spacing: Theme.space.md

                            AppIcon {
                                Layout.preferredWidth: Theme.components.dp(26)
                                Layout.preferredHeight: Theme.components.dp(26)
                                name: result.modelData.icon || ""
                                fallback: root.roleIcon(picker.role)
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                ThemedText {
                                    Layout.fillWidth: true
                                    text: result.modelData.name || result.modelData.id
                                    style: Theme.type.bodyLarge
                                    color: Theme.linear ? ThemeLinear.ink : Theme.color.fgSurface
                                    elide: Text.ElideRight
                                }
                                ThemedText {
                                    Layout.fillWidth: true
                                    text: result.modelData.id || result.modelData.exec || ""
                                    style: Theme.type.bodySmall
                                    color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
                                    elide: Text.ElideRight
                                }
                            }
                            Text {
                                visible: result.modelData.id === root._currentDesktop(picker.role)
                                text: "check"
                                color: Theme.linear ? ThemeLinear.accent : Theme.color.primary
                                font.family: Theme.type.icons
                                font.pixelSize: Theme.type.iconS
                            }
                        }

                        MouseArea {
                            id: resMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root._choose(result.modelData.id)
                        }
                    }

                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                }

                ThemedText {
                    anchors.centerIn: parent
                    visible: picker.filtered.length === 0
                    text: AppsService.roleAppsLoading ? Lang.t("app.scanning") : Lang.t("app.pick.none")
                    style: Theme.type.bodyMedium
                    color: Theme.color.fgSurfaceVariant
                }
            }

            // Custom command
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space.sm

                MaterialTextField {
                    id: custom
                    Layout.fillWidth: true
                    label: Lang.t("app.pick.custom")
                    placeholder: Lang.t("app.pick.customHint")
                }
                MaterialButton {
                    text: Lang.t("app.pick.use")
                    icon: "terminal"
                    style: "outlined"
                    enabled_: custom.text.trim().length > 0 && !AppsService.busy
                    onClicked: root._choose(custom.text.trim())
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space.sm
                Item { Layout.fillWidth: true }
                MaterialButton {
                    text: Lang.t("app.cancel")
                    style: "text"
                    onClicked: picker.open = false
                }
            }
        }
    }

    function _currentDesktop(role) {
        const v = Settings.get("apps", role)
        return (v && typeof v === "object") ? String(v.desktop || "") : ""
    }

    function _choose(value) {
        const role = picker.role
        picker.open = false
        AppsService.setRole(role, value)
    }
}
