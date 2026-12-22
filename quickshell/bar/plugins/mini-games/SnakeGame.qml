import qs.theme
import QtQuick

// Snake — classic grid snake drawn on a Canvas so it stays light and follows
// the shared theme colors. Arrows/WASD steer; Space restarts after game over.
Item {
    id: root

    property int score: 0
    property bool gameOver: false
    property bool started: false
    property var snake: []
    property int dirX: 1
    property int dirY: 0
    property int nextDirX: 1
    property int nextDirY: 0
    property int foodX: 0
    property int foodY: 0
    property int tickMs: 140

    readonly property int cols: 18
    readonly property int rows: 14
    readonly property real cell: Math.max(4, Math.floor(Math.min(width / cols, height / rows)))
    readonly property real boardW: cell * cols
    readonly property real boardH: cell * rows
    readonly property string helpText: "Arrows / WASD to steer · Space restarts after game over"

    signal scoreUpdated(int score)

    function reset() {
        const midY = Math.floor(rows / 2)
        snake = [
            { x: 5, y: midY },
            { x: 4, y: midY },
            { x: 3, y: midY }
        ]
        dirX = 1
        dirY = 0
        nextDirX = 1
        nextDirY = 0
        score = 0
        gameOver = false
        started = true
        placeFood()
        canvas.requestPaint()
        scoreUpdated(score)
    }

    function restart() { reset() }

    function placeFood() {
        const free = []
        for (let y = 0; y < rows; y++) {
            for (let x = 0; x < cols; x++) {
                let occupied = false
                for (let i = 0; i < snake.length; i++) {
                    if (snake[i].x === x && snake[i].y === y) { occupied = true; break }
                }
                if (!occupied) free.push({ x: x, y: y })
            }
        }
        if (free.length === 0) {
            foodX = -1
            foodY = -1
            return
        }
        const pick = free[Math.floor(Math.random() * free.length)]
        foodX = pick.x
        foodY = pick.y
    }

    function steer(dx, dy) {
        if (gameOver) return
        if (snake.length > 1 && dx === -dirX && dy === -dirY) return
        nextDirX = dx
        nextDirY = dy
    }

    function endGame() {
        gameOver = true
        canvas.requestPaint()
    }

    function tick() {
        if (!started || gameOver) return
        dirX = nextDirX
        dirY = nextDirY
        const head = snake[0]
        const nx = head.x + dirX
        const ny = head.y + dirY
        if (nx < 0 || ny < 0 || nx >= cols || ny >= rows) {
            endGame()
            return
        }
        const ate = (nx === foodX && ny === foodY)
        const limit = ate ? snake.length : snake.length - 1
        for (let i = 0; i < limit; i++) {
            if (snake[i].x === nx && snake[i].y === ny) {
                endGame()
                return
            }
        }
        const next = [{ x: nx, y: ny }]
        for (let i = 0; i < limit; i++) next.push(snake[i])
        snake = next
        if (ate) {
            score += 10
            scoreUpdated(score)
            placeFood()
        }
        canvas.requestPaint()
    }

    function handleKey(key, text, autoRepeat) {
        if (key === Qt.Key_Left || key === Qt.Key_A) { steer(-1, 0); return true }
        if (key === Qt.Key_Right || key === Qt.Key_D) { steer(1, 0); return true }
        if (key === Qt.Key_Up || key === Qt.Key_W) { steer(0, -1); return true }
        if (key === Qt.Key_Down || key === Qt.Key_S) { steer(0, 1); return true }
        if (key === Qt.Key_Space || key === Qt.Key_Return || key === Qt.Key_Enter) {
            if (gameOver && !autoRepeat) reset()
            return true
        }
        return false
    }

    Component.onCompleted: reset()

    Timer {
        interval: root.tickMs
        repeat: true
        running: root.visible && root.started && !root.gameOver
        onTriggered: root.tick()
    }

    Item {
        id: boardArea
        anchors.centerIn: parent
        width: root.boardW
        height: root.boardH

        Canvas {
            id: canvas
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                const ctx = getContext("2d")
                const c = root.cell
                ctx.clearRect(0, 0, width, height)

                // board backing + faint cell grid
                ctx.fillStyle = Theme.alpha(Theme.color.fgSurface, 0.035)
                ctx.fillRect(0, 0, width, height)
                if (!Theme.settings.nothing) {
                    ctx.lineWidth = 1
                    ctx.strokeStyle = Theme.alpha(Theme.color.outlineVariant, 0.22)
                    ctx.beginPath()
                    for (let x = 0.5; x < width; x += c) {
                        ctx.moveTo(x, 0)
                        ctx.lineTo(x, height)
                    }
                    for (let y = 0.5; y < height; y += c) {
                        ctx.moveTo(0, y)
                        ctx.lineTo(width, y)
                    }
                    ctx.stroke()
                }

                // food
                if (root.foodX >= 0) {
                    const fx = (root.foodX + 0.5) * c
                    const fy = (root.foodY + 0.5) * c
                    ctx.fillStyle = Theme.color.tertiary
                    ctx.beginPath()
                    ctx.arc(fx, fy, c * 0.32, 0, Math.PI * 2)
                    ctx.fill()
                    ctx.fillStyle = Theme.alpha(Theme.color.fgTertiary, 0.55)
                    ctx.beginPath()
                    ctx.arc(fx - c * 0.1, fy - c * 0.1, c * 0.09, 0, Math.PI * 2)
                    ctx.fill()
                }

                // snake
                const pad = Math.max(1, c * 0.12)
                for (let i = root.snake.length - 1; i >= 0; i--) {
                    const seg = root.snake[i]
                    const alpha = i === 0 ? 1 : Math.max(0.4, 0.86 - i * 0.02)
                    ctx.fillStyle = i === 0
                        ? Theme.color.primary
                        : Theme.alpha(Theme.color.primary, alpha)
                    ctx.fillRect(seg.x * c + pad, seg.y * c + pad, c - pad * 2, c - pad * 2)
                }

                // eyes on the head
                const head = root.snake[0]
                if (head) {
                    const hx = head.x * c
                    const hy = head.y * c
                    const eye = Math.max(1.5, c * 0.11)
                    ctx.fillStyle = Theme.color.fgPrimary
                    let ex1, ey1, ex2, ey2
                    if (root.dirX !== 0) {
                        ex1 = hx + c * (root.dirX > 0 ? 0.66 : 0.34)
                        ex2 = ex1
                        ey1 = hy + c * 0.34
                        ey2 = hy + c * 0.66
                    } else {
                        ey1 = hy + c * (root.dirY > 0 ? 0.66 : 0.34)
                        ey2 = ey1
                        ex1 = hx + c * 0.34
                        ex2 = hx + c * 0.66
                    }
                    ctx.beginPath()
                    ctx.arc(ex1, ey1, eye, 0, Math.PI * 2)
                    ctx.arc(ex2, ey2, eye, 0, Math.PI * 2)
                    ctx.fill()
                }
            }
        }

        Rectangle {
            visible: root.gameOver
            anchors.centerIn: parent
            width: overCol.implicitWidth + Theme.space.xl * 2
            height: overCol.implicitHeight + Theme.space.lg * 2
            radius: Theme.linear ? Theme.shape.xs : Theme.shape.card
            color: Theme.alpha(Theme.color.surfaceContainerHigh, 0.95)
            border.width: 1
            border.color: Theme.linear ? ThemeLinear.accentLine : Theme.color.outlineVariant

            Column {
                id: overCol
                anchors.centerIn: parent
                spacing: Theme.space.xs

                ThemedText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Game over"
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
}
