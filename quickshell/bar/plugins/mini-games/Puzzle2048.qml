import qs.theme
import QtQuick
import QtQuick.Layouts

// 2048 — the classic merge puzzle. Keyboard (arrows/WASD) or drag/swipe to
// slide the board; merged values raise the score. Theme tiles follow the
// active Material / Nothing / Linear palette.
Item {
    id: root

    property int score: 0
    property bool over: false
    property bool won: false
    property var tiles: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    property real pressX: -1
    property real pressY: -1

    readonly property int boardCols: 4
    readonly property string helpText: "Arrows / WASD or drag to merge · R restarts"

    signal scoreUpdated(int score)

    function reset() {
        tiles = [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
        score = 0
        over = false
        won = false
        addTile()
        addTile()
        scoreUpdated(score)
    }

    function restart() { reset() }

    function addTile() {
        const empty = []
        for (let i = 0; i < 16; i++)
            if (tiles[i] === 0) empty.push(i)
        if (empty.length === 0) return
        const idx = empty[Math.floor(Math.random() * empty.length)]
        const next = tiles.slice()
        next[idx] = Math.random() < 0.9 ? 2 : 4
        tiles = next
    }

    function hasMoves() {
        for (let i = 0; i < 16; i++) {
            if (tiles[i] === 0) return true
            const x = i % 4
            const y = Math.floor(i / 4)
            if (x < 3 && tiles[i] === tiles[i + 1]) return true
            if (y < 3 && tiles[i] === tiles[i + 4]) return true
        }
        return false
    }

    function slide(dx, dy) {
        if (over) return
        const next = tiles.slice()
        let moved = false
        let gained = 0
        const lines = []
        if (dx !== 0) {
            for (let y = 0; y < 4; y++) {
                const line = []
                for (let k = 0; k < 4; k++) line.push(y * 4 + (dx > 0 ? 3 - k : k))
                lines.push(line)
            }
        } else {
            for (let x = 0; x < 4; x++) {
                const line = []
                for (let k = 0; k < 4; k++) line.push((dy > 0 ? 3 - k : k) * 4 + x)
                lines.push(line)
            }
        }

        for (let li = 0; li < lines.length; li++) {
            const line = lines[li]
            const vals = []
            for (let k = 0; k < 4; k++) {
                const v = tiles[line[k]]
                if (v !== 0) vals.push(v)
            }
            const merged = []
            for (let i = 0; i < vals.length; i++) {
                if (i + 1 < vals.length && vals[i] === vals[i + 1]) {
                    const v = vals[i] * 2
                    merged.push(v)
                    gained += v
                    if (v >= 2048) won = true
                    i++
                } else {
                    merged.push(vals[i])
                }
            }
            while (merged.length < 4) merged.push(0)
            for (let k = 0; k < 4; k++) {
                if (next[line[k]] !== merged[k]) moved = true
                next[line[k]] = merged[k]
            }
        }

        if (!moved) return
        tiles = next
        if (gained > 0) {
            score += gained
            scoreUpdated(score)
        }
        addTile()
        if (!hasMoves()) over = true
    }

    function handleKey(key, text, autoRepeat) {
        if (key === Qt.Key_Left || key === Qt.Key_A) { slide(-1, 0); return true }
        if (key === Qt.Key_Right || key === Qt.Key_D) { slide(1, 0); return true }
        if (key === Qt.Key_Up || key === Qt.Key_W) { slide(0, -1); return true }
        if (key === Qt.Key_Down || key === Qt.Key_S) { slide(0, 1); return true }
        if (key === Qt.Key_Space || key === Qt.Key_Return || key === Qt.Key_Enter) {
            if (root.over && !autoRepeat) reset()
            return true
        }
        return false
    }

    function tileColor(v) {
        if (v <= 0) return Theme.settings.nothing
            ? "transparent" : Theme.alpha(Theme.color.fgSurface, 0.05)
        if (v === 2) return Theme.color.surfaceContainerHighest
        if (v === 4) return Theme.mix(Theme.color.surfaceContainerHighest, Theme.color.primaryContainer, 0.6)
        if (v === 8) return Theme.color.primaryContainer
        if (v === 16) return Theme.mix(Theme.color.primaryContainer, Theme.color.primary, 0.22)
        if (v === 32) return Theme.mix(Theme.color.primaryContainer, Theme.color.primary, 0.38)
        if (v === 64) return Theme.mix(Theme.color.primaryContainer, Theme.color.primary, 0.55)
        if (v === 128) return Theme.mix(Theme.color.primaryContainer, Theme.color.primary, 0.75)
        if (v <= 512) return Theme.color.primary
        if (v === 1024) return Theme.color.tertiary
        if (v === 2048) return Theme.mix(Theme.color.tertiary, Theme.color.primary, 0.35)
        return Theme.color.secondary
    }

    Component.onCompleted: reset()

    GridLayout {
        id: grid
        anchors.fill: parent
        columns: 4
        rowSpacing: Theme.components.dp(Theme.linear ? 6 : 8)
        columnSpacing: rowSpacing

        Repeater {
            model: 16

            delegate: Rectangle {
                id: tile
                required property int index
                readonly property int value: root.tiles[index] || 0

                Layout.fillWidth: true
                Layout.fillHeight: true
                implicitWidth: 10
                implicitHeight: 10
                radius: Theme.linear ? Theme.shape.xs
                    : Theme.shape.radius("md", Math.min(width, height))
                color: root.tileColor(value)
                border.width: value > 0 && Theme.settings.nothing ? 1 : 0
                border.color: Theme.color.outlineVariant
                scale: value > 0 && Theme.settings.animations
                    ? (value >= 128 ? 1.0 : 0.98) : 1.0

                Behavior on color { MotionColorAnimation { role: "stateChange" } }

                Text {
                    anchors.centerIn: parent
                    visible: tile.value > 0
                    text: tile.value
                    color: Theme.readableOn(tile.color)
                    font.family: Theme.linear ? Theme.type.mono : Theme.type.sans
                    font.weight: 700
                    font.pixelSize: Math.round(Math.min(tile.width, tile.height)
                        * (tile.value >= 1024 ? 0.27 : tile.value >= 128 ? 0.32 : 0.4))
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onPressed: function (mouse) {
            root.pressX = mouse.x
            root.pressY = mouse.y
        }
        onReleased: function (mouse) {
            if (root.pressX < 0) return
            const dx = mouse.x - root.pressX
            const dy = mouse.y - root.pressY
            root.pressX = -1
            root.pressY = -1
            if (Math.max(Math.abs(dx), Math.abs(dy)) < Theme.components.dp(28)) return
            if (Math.abs(dx) > Math.abs(dy)) root.slide(dx > 0 ? 1 : -1, 0)
            else root.slide(0, dy > 0 ? 1 : -1)
        }
        onCanceled: {
            root.pressX = -1
            root.pressY = -1
        }
    }

    Rectangle {
        visible: root.won && !root.over
        z: 8
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Theme.space.sm
        implicitWidth: wonText.implicitWidth + Theme.space.md * 2
        implicitHeight: wonText.implicitHeight + Theme.space.xs * 2
        radius: Theme.linear ? Theme.shape.xs : Theme.shape.radius("full", height)
        color: Theme.settings.nothing ? Theme.color.surface : Theme.alpha(Theme.color.tertiary, 0.18)
        border.width: 1
        border.color: Theme.linear ? ThemeLinear.accentLine : Theme.color.outlineVariant

        ThemedText {
            id: wonText
            anchors.centerIn: parent
            text: "2048 reached!"
            style: Theme.type.labelMedium
            emphasized: true
            color: Theme.color.tertiary
        }
    }

    Rectangle {
        visible: root.over
        z: 10
        anchors.centerIn: parent
        width: overCol.implicitWidth + Theme.space.xl * 2
        height: overCol.implicitHeight + Theme.space.lg * 2
        radius: Theme.linear ? Theme.shape.xs : Theme.shape.card
        color: Theme.alpha(Theme.color.surfaceContainerHigh, 0.96)
        border.width: 1
        border.color: Theme.linear ? ThemeLinear.accentLine : Theme.color.outlineVariant

        Column {
            id: overCol
            anchors.centerIn: parent
            spacing: Theme.space.xs

            ThemedText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "No moves left"
                style: Theme.type.titleMedium
                emphasized: true
                color: Theme.color.fgSurface
            }
            ThemedText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Press Space or R to restart"
                style: Theme.type.bodySmall
                color: Theme.color.fgSurfaceVariant
            }
        }
    }
}
