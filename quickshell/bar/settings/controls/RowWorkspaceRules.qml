pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/linear"
import ".."
import "../material"
import QtQuick
import QtQuick.Layouts

// RowWorkspaceRules — per-tag rules for MangoWM:
//   • persistent (no_hide) makes an empty tag stay visible
//   • optional per-tag layout override (otherwise the global layout is used)
// Stored as { "1": { persistent: true, layout: "grid" }, ... }.
ColumnLayout {
    id: r
    required property string cat
    required property string key
    required property var field

    Layout.fillWidth: true
    spacing: Theme.space.sm
    visible: SettingsSearch.matches(Lang.searchText(r.cat, r.key, r.field))

    readonly property var rules: {
        const v = Settings.get(r.cat, r.key)
        return (v && typeof v === "object" && !Array.isArray(v)) ? v : ({})
    }
    readonly property var layoutOptions: {
        const f = Settings.schemaFor("layout", "active")
        return (f && Array.isArray(f.options)) ? f.options : []
    }
    readonly property int count: {
        const n = Number(Settings.get("workspaces", "tagCount") ?? 9)
        return Math.max(1, Math.min(31, isNaN(n) ? 9 : n))
    }

    function ruleFor(i) {
        const v = r.rules[String(i)]
        return (v && typeof v === "object" && !Array.isArray(v)) ? v : ({})
    }
    function isPersistent(i) {
        const v = r.ruleFor(i).persistent
        return v === true || v === 1
    }
    function layoutFor(i) {
        const v = r.ruleFor(i).layout
        return (typeof v === "string" && r.layoutOptions.indexOf(v) >= 0) ? v : ""
    }
    function update(i, patch) {
        const next = {}
        for (const k in r.rules) {
            const old = r.rules[k]
            if (old && typeof old === "object" && !Array.isArray(old))
                next[k] = Object.assign({}, old)
        }
        const k = String(i)
        const cur = Object.assign({}, next[k] || {})
        for (const p in patch) {
            const v = patch[p]
            if (v === "" || v === false || v === null || v === undefined) delete cur[p]
            else cur[p] = v
        }
        if (Object.keys(cur).length === 0) delete next[k]
        else next[k] = cur
        Settings.set(r.cat, r.key, next)
    }
    function togglePersistent(i) { r.update(i, { persistent: !r.isPersistent(i) }) }
    function setLayout(i, v) { r.update(i, { layout: String(v || "") }) }
    function layoutMenu() {
        const out = [{ value: "", label: Lang.t("ui.ws.rules.global") }]
        for (let i = 0; i < r.layoutOptions.length; i++) {
            const name = r.layoutOptions[i]
            out.push({ value: name, label: Lang.t("ui.layout." + name) })
        }
        return out
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.space.sm

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            ThemedText {
                Layout.fillWidth: true
                text: Theme.linear ? ThemeLinear.code(Lang.label(r.cat, r.key, r.field)) : Lang.label(r.cat, r.key, r.field)
                style: Theme.linear ? Theme.type.data : Theme.type.bodyLarge
                color: Theme.linear ? ThemeLinear.ink : Theme.color.fgSurface
            }
            ThemedText {
                Layout.fillWidth: true
                visible: Lang.desc(r.cat, r.key, r.field).length > 0
                text: Lang.desc(r.cat, r.key, r.field)
                style: Theme.type.bodySmall
                color: Theme.color.fgSurfaceVariant
                wrapMode: Text.Wrap
            }
        }
        ResetDot { cat: r.cat; key: r.key }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0

        Repeater {
            model: r.count

            Rectangle {
                id: tagRow
                required property int index
                readonly property int tag: index + 1
                readonly property bool persistent: r.isPersistent(tag)

                Layout.fillWidth: true
                implicitHeight: rowBox.implicitHeight + Theme.space.sm * 2
                radius: Theme.linear ? 0 : Theme.shape.listInner
                color: Theme.linear
                    ? (tagHover.hovered ? ThemeLinear.ghost : "transparent")
                    : tagHover.hovered ? Theme.color.surfaceContainerHighest : "transparent"
                Behavior on color { MotionColorAnimation { role: "hover" } }
                HoverHandler { id: tagHover }

                RowLayout {
                    id: rowBox
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: Theme.space.sm
                        rightMargin: Theme.space.sm
                    }
                    spacing: Theme.space.md

                    ThemedText {
                        Layout.preferredWidth: Theme.components.dp(Theme.linear ? 32 : 72)
                        text: Theme.linear
                            ? ThemeLinear.index(tagRow.tag)
                            : Lang.tn("ui.ws.tag", tagRow.tag)
                        style: Theme.linear ? Theme.type.data : Theme.type.labelLarge
                        emphasized: tagRow.persistent
                        color: Theme.linear
                            ? (tagRow.persistent ? ThemeLinear.accent : ThemeLinear.ink)
                            : Theme.color.fgSurface
                    }

                    RowLayout {
                        spacing: Theme.space.xs
                        MaterialSwitch {
                            checked: tagRow.persistent
                            onToggled: r.togglePersistent(tagRow.tag)
                        }
                        ThemedText {
                            text: Lang.t("ui.ws.rules.persistent")
                            style: Theme.linear ? Theme.type.data : Theme.type.bodyLarge
                            color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
                        }
                    }

                    Item { Layout.fillWidth: true }

                    MaterialDropdown {
                        id: layoutDrop
                        Layout.preferredWidth: Theme.components.dp(Theme.linear ? 190 : 220)
                        value: r.layoutFor(tagRow.tag)
                        options: r.layoutMenu()
                        onSelected: (v) => r.setLayout(tagRow.tag, v)
                    }
                }

                Rectangle {
                    visible: tagRow.index < r.count - 1
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: Theme.linear ? ThemeLinear.hairline : 1
                    color: Theme.linear ? ThemeLinear.rule : Theme.color.outlineVariant
                    opacity: Theme.linear ? 1 : 0.45
                }
            }
        }
    }
}
