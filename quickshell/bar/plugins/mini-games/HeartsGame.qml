import qs.theme
import QtQuick

// Hearts — a compact osu!-style rhythm clicker. Hearts approach on a beat;
// click them (or move the crosshair with arrows/WASD and press Space) when
// the outer ring reaches the heart. Misses break the combo.
Item {
    id: root

    property int score: 0
    property int combo: 0
    property int misses: 0
    property bool running: true
    property real now: Date.now()
    property real nextSpawnAt: 0
    property real crosshairX: width / 2
    property real crosshairY: height / 2

    readonly property real targetRadius: Theme.components.dp(26)
    readonly property int approachMs: 1000
    readonly property int hitWindowMs: 230
    readonly property real crosshairSpeed: Theme.components.dp(34)
    readonly property string helpText: "Click hearts on the beat · arrows/WASD + Space aim"

    signal scoreUpdated(int score)

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

    function reset() {
        score = 0
        combo = 0
        misses = 0
        running = true
        const t = Date.now()
        now = t
        nextSpawnAt = t + 450
        for (let i = 0; i < targets.count; i++)
            targets.setProperty(i, "phase", 0)
        crosshairX = width > 0 ? width / 2 : 0
        crosshairY = height > 0 ? height / 2 : 0
        scoreUpdated(score)
    }

    function restart() { reset() }

    function spawn(atTime) {
        if (width <= 0 || height <= 0) return
        for (let i = 0; i < targets.count; i++) {
            if (targets.get(i).phase !== 0) continue
            const m = targetRadius + Theme.components.dp(14)
            const tx = clamp(m + Math.random() * Math.max(1, width - m * 2), m, Math.max(m, width - m))
            const ty = clamp(m + Math.random() * Math.max(1, height - m * 2), m, Math.max(m, height - m))
            targets.setProperty(i, "tx", tx)
            targets.setProperty(i, "ty", ty)
            targets.setProperty(i, "at", atTime + approachMs)
            targets.setProperty(i, "resolved", 0)
            targets.setProperty(i, "phase", 1)
            return
        }
    }

    function resolve(index, hit) {
        const target = targets.get(index)
        if (!target || target.phase !== 1) return
        if (hit) {
            combo += 1
            score += 100 + Math.min(combo, 10) * 10
            targets.setProperty(index, "phase", 2)
            targets.setProperty(index, "resolved", now)
            scoreUpdated(score)
        } else {
            combo = 0
            misses += 1
            targets.setProperty(index, "phase", 3)
            targets.setProperty(index, "resolved", now)
        }
    }

    function attemptHit(px, py) {
        if (!running) return
        let bestIndex = -1
        let bestDist = Infinity
        for (let i = 0; i < targets.count; i++) {
            const t = targets.get(i)
            if (t.phase !== 1) continue
            const dx = t.tx - px
            const dy = t.ty - py
            const d = Math.sqrt(dx * dx + dy * dy)
            if (d > targetRadius * 1.55 || d >= bestDist) continue
            bestDist = d
            bestIndex = i
        }
        if (bestIndex < 0) return
        const t = targets.get(bestIndex)
        const delta = now - t.at
        if (delta < -hitWindowMs * 1.4) return        // too early — ignore, don't punish
        resolve(bestIndex, Math.abs(delta) <= hitWindowMs)
    }

    function tick() {
        const t = Date.now()
        now = t
        if (t >= nextSpawnAt) {
            spawn(t)
            nextSpawnAt = t + 620 + Math.random() * 300
        }
        for (let i = 0; i < targets.count; i++) {
            const target = targets.get(i)
            if (target.phase === 1 && t > target.at + hitWindowMs)
                resolve(i, false)
            else if ((target.phase === 2 || target.phase === 3) && t > target.resolved + 360)
                targets.setProperty(i, "phase", 0)
        }
    }

    function handleKey(key, text, autoRepeat) {
        if (key === Qt.Key_Left || key === Qt.Key_A) {
            crosshairX = clamp(crosshairX - crosshairSpeed, 0, width)
            return true
        }
        if (key === Qt.Key_Right || key === Qt.Key_D) {
            crosshairX = clamp(crosshairX + crosshairSpeed, 0, width)
            return true
        }
        if (key === Qt.Key_Up || key === Qt.Key_W) {
            crosshairY = clamp(crosshairY - crosshairSpeed, 0, height)
            return true
        }
        if (key === Qt.Key_Down || key === Qt.Key_S) {
            crosshairY = clamp(crosshairY + crosshairSpeed, 0, height)
            return true
        }
        if (key === Qt.Key_Space || key === Qt.Key_Return || key === Qt.Key_Enter) {
            if (!autoRepeat) attemptHit(crosshairX, crosshairY)
            return true
        }
        return false
    }

    onWidthChanged: {
        if (crosshairX <= 0 || crosshairX > width) crosshairX = width / 2
        if (nextSpawnAt === 0) nextSpawnAt = Date.now() + 450
    }
    onHeightChanged: {
        if (crosshairY <= 0 || crosshairY > height) crosshairY = height / 2
    }

    Timer {
        interval: 16
        repeat: true
        running: root.visible && root.running
        onTriggered: root.tick()
    }

    ListModel { id: targets }

    Component.onCompleted: {
        for (let i = 0; i < 8; i++)
            targets.append({ tx: 0, ty: 0, at: 0, resolved: 0, phase: 0 })
        reset()
    }

    Repeater {
        model: targets

        delegate: Item {
            id: heart
            required property int index
            required property real tx
            required property real ty
            required property real at
            required property real resolved
            required property int phase

            readonly property real remaining: at - root.now
            readonly property bool waiting: phase === 1
            readonly property real appear: waiting
                ? Math.max(0, Math.min(1, (root.approachMs - remaining) / 180)) : 1
            readonly property real fadeOut: waiting
                ? 1 : Math.max(0, 1 - (root.now - resolved) / 280)

            x: tx - width / 2
            y: ty - height / 2
            width: root.targetRadius * 2
            height: root.targetRadius * 2
            opacity: phase === 0 ? 0 : appear * fadeOut
            scale: phase === 2 ? 1 + (root.now - resolved) / 600 : 1

            Rectangle {
                visible: heart.waiting
                anchors.centerIn: parent
                readonly property real ringScale: 1 + 1.8 * Math.max(0, Math.min(1, heart.remaining / root.approachMs))
                width: heart.width * ringScale
                height: width
                radius: width / 2
                color: "transparent"
                border.width: Math.max(2, Theme.components.dp(2))
                border.color: Math.abs(heart.remaining) <= root.hitWindowMs
                    ? Theme.color.primary : Theme.alpha(Theme.color.primary, 0.5)
            }

            Rectangle {
                anchors.centerIn: parent
                width: heart.width * 0.86
                height: width
                radius: width / 2
                color: Theme.alpha(Theme.color.primary, 0.14)
                border.width: 1
                border.color: Theme.linear ? ThemeLinear.accentLine : Theme.alpha(Theme.color.primary, 0.42)
            }

            Text {
                anchors.centerIn: parent
                text: "favorite"
                color: heart.phase === 3 ? Theme.color.error : Theme.color.primary
                font.family: Theme.type.icons
                font.pixelSize: Math.round(root.targetRadius * 1.1)
            }
        }
    }

    // Crosshair (mouse hover / keyboard aim)
    Item {
        id: crosshair
        z: 10
        width: Theme.components.dp(26)
        height: width
        x: root.crosshairX - width / 2
        y: root.crosshairY - height / 2
        opacity: 0.9

        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: parent.height
            color: Theme.color.primary
            opacity: 0.65
        }
        Rectangle {
            anchors.centerIn: parent
            height: 1
            width: parent.width
            color: Theme.color.primary
            opacity: 0.65
        }
        Rectangle {
            anchors.centerIn: parent
            width: Theme.components.dp(12)
            height: width
            radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: Theme.color.primary
        }
    }

    // Combo readout
    Rectangle {
        visible: root.combo > 1
        z: 11
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: Theme.space.md
        implicitWidth: comboText.implicitWidth + Theme.space.md * 2
        implicitHeight: comboText.implicitHeight + Theme.space.xs * 2
        radius: Theme.linear ? Theme.shape.xs : Theme.shape.radius("full", height)
        color: Theme.settings.nothing ? "transparent" : Theme.alpha(Theme.color.primary, 0.14)
        border.width: (Theme.settings.nothing || Theme.linear) ? 1 : 0
        border.color: Theme.linear ? ThemeLinear.accentLine : Theme.color.outlineVariant

        ThemedText {
            id: comboText
            anchors.centerIn: parent
            text: root.combo + "× combo"
            style: Theme.type.labelMedium
            emphasized: true
            color: Theme.color.primary
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.CrossCursor
        onPositionChanged: function (mouse) {
            root.crosshairX = root.clamp(mouse.x, 0, root.width)
            root.crosshairY = root.clamp(mouse.y, 0, root.height)
        }
        onClicked: function (mouse) {
            root.crosshairX = root.clamp(mouse.x, 0, root.width)
            root.crosshairY = root.clamp(mouse.y, 0, root.height)
            root.attemptHit(mouse.x, mouse.y)
        }
    }
}
