import qs.theme
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

// Mini Games — a small bundled plugin surface with three compact games:
// Hearts (osu!-style target clicking), Snake and 2048. Best scores persist in
// ~/.local/state/edots/mini-games.json and every game follows Theme tokens.
Item {
    id: root

    focus: true
    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/edots"
    readonly property string stateFile: stateDir + "/mini-games.json"
    property var best: ({ hearts: 0, snake: 0, puzzle: 0 })
    property string gameId: "hearts"
    property string _lastWritten: ""
    property string _pendingSave: ""

    readonly property var games: [
        { id: "hearts", name: "Hearts", icon: "favorite" },
        { id: "snake", name: "Snake", icon: "gesture" },
        { id: "puzzle", name: "2048", icon: "grid_view" }
    ]
    readonly property int currentScore: gameLoader.item && gameLoader.item.score !== undefined
        ? gameLoader.item.score : 0
    readonly property string currentHelp: gameLoader.item && gameLoader.item.helpText
        ? gameLoader.item.helpText : ""

    function bestFor(id) {
        return Number(best[id] || 0)
    }

    function submitScore(id, value) {
        const v = Math.floor(Number(value) || 0)
        if (v <= bestFor(id)) return false
        const next = Object.assign({}, root.best)
        next[id] = v
        root.best = next
        root.saveScores()
        return true
    }

    function loadScores(text) {
        if (!text || text === root._lastWritten) return
        let data
        try { data = JSON.parse(text) } catch (e) { return }
        if (!data || typeof data !== "object" || Array.isArray(data)) return
        const next = Object.assign({}, root.best)
        const keys = ["hearts", "snake", "puzzle"]
        for (let i = 0; i < keys.length; i++) {
            const v = Number(data[keys[i]])
            if (Number.isFinite(v) && v > 0 && v > Number(next[keys[i]] || 0))
                next[keys[i]] = Math.floor(v)
        }
        if (next.hearts !== root.best.hearts || next.snake !== root.best.snake
                || next.puzzle !== root.best.puzzle)
            root.best = next
    }

    function saveScores() {
        const payload = JSON.stringify(root.best, null, 2)
        root._lastWritten = payload
        if (mkdir.running) {
            root._pendingSave = payload
            return
        }
        root._pendingSave = ""
        writer.setText(payload)
    }

    function restartCurrent() {
        if (gameLoader.item && gameLoader.item.restart)
            gameLoader.item.restart()
    }

    function switchGame(id) {
        if (root.gameId === id) return
        root.gameId = id
        Qt.callLater(function () { root.forceActiveFocus() })
    }

    Component.onCompleted: Qt.callLater(function () { root.forceActiveFocus() })

    // Keep keyboard focus inside the surface even when a shell host has just
    // focused its own container (SurfaceOverlay and the morph panels differ).
    Timer {
        interval: 200
        repeat: true
        running: root.visible
        onTriggered: if (!root.activeFocus) root.forceActiveFocus()
    }

    Keys.onPressed: function (event) {
        if (event.key === Qt.Key_R && !event.isAutoRepeat) {
            root.restartCurrent()
            event.accepted = true
            return
        }
        if (event.key >= Qt.Key_1 && event.key <= Qt.Key_3 && !event.isAutoRepeat) {
            root.switchGame(root.games[event.key - Qt.Key_1].id)
            event.accepted = true
            return
        }
        if ((event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) && !event.isAutoRepeat) {
            const count = root.games.length
            let idx = 0
            for (let i = 0; i < count; i++) if (root.games[i].id === root.gameId) idx = i
            const step = event.key === Qt.Key_Backtab ? count - 1 : 1
            root.switchGame(root.games[(idx + step) % count].id)
            event.accepted = true
            return
        }
        const game = gameLoader.item
        if (game && game.handleKey && game.handleKey(event.key, event.text, event.isAutoRepeat))
            event.accepted = true
    }

    Process {
        id: mkdir
        command: ["mkdir", "-p", root.stateDir]
        running: true
        onExited: {
            if (root._pendingSave.length === 0) return
            const payload = root._pendingSave
            root._pendingSave = ""
            writer.setText(payload)
        }
    }

    FileView {
        path: root.stateFile
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onTextChanged: root.loadScores(text())
    }

    FileView {
        id: writer
        path: root.stateFile
        atomicWrites: true
        printErrors: false
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.space.md

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.space.sm

            Row {
                id: tabs
                spacing: Theme.space.xs

                Repeater {
                    model: root.games

                    delegate: Rectangle {
                        id: tab
                        required property var modelData
                        readonly property bool sel: root.gameId === modelData.id

                        implicitHeight: Theme.components.buttonS
                        implicitWidth: tabRow.implicitWidth + Theme.space.lg * 2
                        radius: Theme.linear ? Theme.shape.xs : Theme.shape.radius("full", height)
                        color: sel ? Theme.color.primary
                             : (Theme.settings.nothing ? "transparent" : Theme.color.surfaceContainerHigh)
                        border.width: (!sel && (Theme.settings.nothing || Theme.linear)) ? 1 : 0
                        border.color: Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant

                        Behavior on color { MotionColorAnimation { role: "stateChange" } }

                        Row {
                            id: tabRow
                            anchors.centerIn: parent
                            spacing: Theme.space.xs

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: tab.modelData.icon
                                color: tab.sel ? Theme.color.fgPrimary : Theme.color.fgSurfaceVariant
                                font { family: Theme.type.icons; pixelSize: Theme.type.iconXS }
                            }
                            ThemedText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: tab.modelData.name
                                style: Theme.type.labelLarge
                                color: tab.sel ? Theme.color.fgPrimary : Theme.color.fgSurfaceVariant
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.switchGame(tab.modelData.id)
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                implicitWidth: stats.implicitWidth + Theme.space.lg * 2
                implicitHeight: stats.implicitHeight + Theme.space.sm * 2
                radius: Theme.linear ? Theme.shape.xs : Theme.shape.card
                color: Theme.settings.nothing ? "transparent" : Theme.color.surfaceContainerLow
                border.width: (Theme.settings.nothing || Theme.linear) ? 1 : 0
                border.color: Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant

                RowLayout {
                    id: stats
                    anchors.centerIn: parent
                    spacing: Theme.space.lg

                    ColumnLayout {
                        spacing: 0
                        ThemedText {
                            text: "SCORE"
                            style: Theme.type.labelSmall
                            color: Theme.color.fgSurfaceVariant
                        }
                        ThemedText {
                            text: String(root.currentScore)
                            style: Theme.type.titleMedium
                            emphasized: true
                            color: Theme.color.fgSurface
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: Theme.components.dp(26)
                        color: Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant
                        opacity: 0.7
                    }

                    ColumnLayout {
                        spacing: 0
                        ThemedText {
                            text: "BEST"
                            style: Theme.type.labelSmall
                            color: Theme.color.fgSurfaceVariant
                        }
                        ThemedText {
                            text: String(root.bestFor(root.gameId))
                            style: Theme.type.titleMedium
                            emphasized: true
                            color: Theme.color.primary
                        }
                    }
                }
            }

            GameButton {
                text: "Restart"
                icon: "refresh"
                onClicked: root.restartCurrent()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Theme.linear ? Theme.shape.md : Theme.shape.cardLarge
            color: Theme.settings.nothing ? "transparent"
                 : (Theme.linear ? ThemeLinear.panel : Theme.color.surfaceContainerLow)
            border.width: (Theme.settings.nothing || Theme.linear) ? 1 : 0
            border.color: Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant
            clip: true

            Loader {
                id: gameLoader
                anchors.fill: parent
                anchors.margins: Theme.linear ? Theme.space.md : Theme.space.lg
                sourceComponent: root.gameId === "hearts" ? heartsComponent
                    : root.gameId === "snake" ? snakeComponent : puzzleComponent
                onLoaded: Qt.callLater(function () { root.forceActiveFocus() })
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.space.sm

            ThemedText {
                Layout.fillWidth: true
                text: root.currentHelp
                style: Theme.type.bodySmall
                color: Theme.color.fgSurfaceVariant
                elide: Text.ElideRight
            }
            ThemedText {
                text: "1-3 switch  ·  R restart  ·  Esc close"
                style: Theme.type.labelSmall
                color: Theme.color.outline
            }
        }
    }

    Component {
        id: heartsComponent
        HeartsGame {
            onScoreUpdated: function (score) { root.submitScore("hearts", score) }
        }
    }

    Component {
        id: snakeComponent
        SnakeGame {
            onScoreUpdated: function (score) { root.submitScore("snake", score) }
        }
    }

    Component {
        id: puzzleComponent
        Puzzle2048 {
            onScoreUpdated: function (score) { root.submitScore("puzzle", score) }
        }
    }
}
