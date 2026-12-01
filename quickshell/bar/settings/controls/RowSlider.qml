pragma ComponentBehavior: Bound
import "root:/theme"
import ".."
import "../material"
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: r
    required property string cat
    required property string key
    required property var field

    Layout.fillWidth: true
    spacing: Theme.space.xs
    visible: SettingsSearch.matches(Lang.searchText(r.cat, r.key, r.field))

    readonly property real value: Number(Settings.get(r.cat, r.key) ?? r.field.default)
    readonly property real lo: r.field.min !== undefined ? r.field.min : 0
    readonly property real hi: r.field.max !== undefined ? r.field.max : 100
    readonly property real fraction: (value - lo) / Math.max(0.0001, hi - lo)
    readonly property int decimals: (r.field.step !== undefined && r.field.step < 1) ? 2 : 0
    readonly property string suffix: Lang.unit(r.field.suffix || "")

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.space.sm
        ThemedText {
            Layout.fillWidth: true
            text: Theme.linear ? ThemeLinear.code(Lang.label(r.cat, r.key, r.field)) : Lang.label(r.cat, r.key, r.field)
            style: Theme.linear ? Theme.type.data : Theme.type.bodyLarge
            color: Theme.linear ? ThemeLinear.ink : Theme.color.fgSurface
        }
        // значення — chip (M3) / показник (Linear)
        Rectangle {
            implicitWidth: valTxt.implicitWidth + (Theme.linear ? Theme.space.md * 2 : Theme.space.lg)
            implicitHeight: Theme.linear ? Theme.components.dp(24) : Theme.components.chipHeight - Theme.space.xs
            radius: Theme.linear ? 0 : Theme.shape.chip
            color: Theme.linear ? "transparent" : Theme.color.surfaceContainerHighest
            border.width: Theme.linear ? ThemeLinear.hairline : 0
            border.color: ThemeLinear.rule
            ThemedText {
                id: valTxt
                anchors.centerIn: parent
                text: r.value.toFixed(r.decimals) + r.suffix
                style: Theme.linear ? Theme.type.data : Theme.type.monoSmall
                color: Theme.linear ? ThemeLinear.accent : Theme.color.fgSurfaceVariant
            }
        }
        ResetDot { cat: r.cat; key: r.key }
    }

    MaterialSlider {
        Layout.fillWidth: true
        value: r.fraction
        showValue: true
        decimals: r.decimals
        suffix: r.suffix
        onMoved: (f) => {
            const raw = r.lo + f * (r.hi - r.lo)
            const step = r.field.step || 0
            const snapped = step > 0 ? Math.round(raw / step) * step : raw
            Settings.set(r.cat, r.key, snapped)
        }
    }

    ThemedText {
        visible: Lang.desc(r.cat, r.key, r.field).length > 0
        Layout.fillWidth: true
        text: Lang.desc(r.cat, r.key, r.field)
        style: Theme.type.bodySmall
        color: Theme.color.fgSurfaceVariant
        wrapMode: Text.Wrap
    }
}
