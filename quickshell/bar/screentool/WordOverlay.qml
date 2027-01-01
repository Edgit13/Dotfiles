import "root:/settings"
import QtQuick
import QtQuick.Layouts

// WordOverlay — вибір слів OCR поверх скріншота в стилі Edots (M3 / MButton).
// Функціональність QuickSnip: клік/Shift/Ctrl-вибір, маркери діапазону,
// подвійний клік — розумна дія, панель Search / Copy / Translate / All / Lens.
FocusScope {
    id: root

    property var words: []
    property var selectedIndices: []
    property int startIndex: -1
    property int endIndex: -1
    property real regionX: 0
    property real regionY: 0
    property real regionW: 0
    property real regionH: 0
    property real monitorScale: 1
    property bool loading: false
    property bool isMultiSelect: false

    readonly property bool hasSelection: selectedIndices.length > 0
    readonly property int firstIdx: hasSelection ? Math.min(startIndex, endIndex) : -1
    readonly property int lastIdx: hasSelection ? Math.max(startIndex, endIndex) : -1
    readonly property color accentColor: M3.primary
    readonly property real minTouchSize: 28

    property bool ctrlHeld: false

    readonly property var selectionSet: {
        let s = ({})
        for (let i = 0; i < selectedIndices.length; i++)
            s[selectedIndices[i]] = true
        return s
    }

    signal wordTapped(int index)
    signal wordDoubleTapped(int index)
    signal wordToggled(int index)
    signal wordRangeExtended(int index)
    signal handleStartDragged(int index)
    signal handleEndDragged(int index)
    signal copyRequested()
    signal translateRequested()
    signal smartRequested()
    signal selectAllRequested()
    signal lensRequested()
    signal cancelRequested()
    signal ctrlReleased()
    signal modeToggleRequested(string mode)

    anchors.fill: parent
    z: 50
    focus: visible

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Control) {
            ctrlHeld = true
            return
        }
        if (event.key === Qt.Key_Escape) {
            event.accepted = true
            root.cancelRequested()
            return
        }
        // QuickSnip-режими лишаються активними й під час вибору слів:
        // S/R змінюють форматування виділеного тексту, D — наступний запуск.
        if (!(event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier | Qt.AltModifier | Qt.MetaModifier))) {
            if (event.key === Qt.Key_S) {
                event.accepted = true
                root.modeToggleRequested("single")
                return
            }
            if (event.key === Qt.Key_R) {
                event.accepted = true
                root.modeToggleRequested("raw")
                return
            }
            if (event.key === Qt.Key_D) {
                event.accepted = true
                root.modeToggleRequested("direct")
                return
            }
        }
        if (root.loading)
            return
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (root.hasSelection) {
                event.accepted = true
                root.copyRequested()
            }
            return
        }
        if (event.key === Qt.Key_C && (event.modifiers & Qt.ControlModifier)) {
            if (root.hasSelection) {
                event.accepted = true
                root.copyRequested()
            }
            return
        }
        if (event.key === Qt.Key_A && (event.modifiers & Qt.ControlModifier)) {
            event.accepted = true
            root.selectAllRequested()
            return
        }
        if (event.key === Qt.Key_L) {
            event.accepted = true
            root.lensRequested()
            return
        }
        event.accepted = true
    }
    Keys.onReleased: (event) => {
        if (event.key === Qt.Key_Control) {
            ctrlHeld = false
            root.ctrlReleased()
        }
    }

    onVisibleChanged: {
        if (visible) forceActiveFocus()
    }

    function findNearestWord(px, py, maxDist) {
        let minDist = Infinity
        let nearest = -1
        const thresholdSq = maxDist !== undefined ? maxDist * maxDist : Infinity
        for (let i = 0, len = words.length; i < len; i++) {
            const w = words[i]
            const wx = regionX + (w.x / monitorScale)
            const wy = regionY + (w.y / monitorScale)
            const ww = w.width / monitorScale
            const wh = w.height / monitorScale
            if (px >= wx && px <= wx + ww && py >= wy && py <= wy + wh) return i
            const dx = Math.max(0, wx - px, px - (wx + ww))
            const dy = Math.max(0, wy - py, py - (wy + wh))
            const distSq = dx * dx + dy * dy
            if (distSq < minDist && distSq <= thresholdSq) {
                minDist = distSq
                nearest = i
            }
        }
        return nearest
    }

    function handleWordClick(index, mouse) {
        if (mouse.modifiers & Qt.ControlModifier) wordToggled(index)
        else if (mouse.modifiers & Qt.ShiftModifier) wordRangeExtended(index)
        else {
            if (root.selectedIndices.indexOf(index) !== -1) return
            wordTapped(index)
        }
    }

    function handleWordDoubleClick(index) { wordDoubleTapped(index) }

    function wX(i) { return i >= 0 && i < words.length ? regionX + words[i].x / monitorScale : 0 }
    function wY(i) { return i >= 0 && i < words.length ? regionY + words[i].y / monitorScale : 0 }
    function wW(i) { return i >= 0 && i < words.length ? words[i].width / monitorScale : 0 }
    function wH(i) { return i >= 0 && i < words.length ? words[i].height / monitorScale : 0 }

    MouseArea {
        anchors.fill: parent
        z: 0
        onClicked: (mouse) => {
            const idx = root.findNearestWord(mouse.x, mouse.y, 60)
            if (idx >= 0) root.handleWordClick(idx, mouse)
        }
        onDoubleClicked: (mouse) => {
            const idx = root.findNearestWord(mouse.x, mouse.y, 60)
            if (idx >= 0) root.handleWordDoubleClick(idx)
        }
    }

    Repeater {
        model: root.words

        Rectangle {
            id: wordRect
            required property var modelData
            required property int index

            readonly property bool isSelected: root.selectionSet[index] === true
            readonly property real rawW: (modelData.width / root.monitorScale) + 6
            readonly property real rawH: (modelData.height / root.monitorScale) + 6
            readonly property real displayW: Math.max(rawW, root.minTouchSize)
            readonly property real displayH: Math.max(rawH, root.minTouchSize)

            x: root.regionX + (modelData.x / root.monitorScale) - 3 - (displayW - rawW) / 2
            y: root.regionY + (modelData.y / root.monitorScale) - 3 - (displayH - rawH) / 2
            width: displayW
            height: displayH
            color: "transparent"
            radius: 4
            z: 1

            Rectangle {
                anchors.centerIn: parent
                width: wordRect.rawW
                height: wordRect.rawH
                radius: 4
                border.width: wordRect.isSelected ? (M3.nothing ? 1 : 2) : 0
                border.color: root.accentColor
                color: {
                    if (wordRect.isSelected)
                        return Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.38)
                    if (wordMouse.containsMouse)
                        return Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.2)
                    return Qt.rgba(M3.surface.r, M3.surface.g, M3.surface.b, 0.28)
                }
                Behavior on color { ColorAnimation { duration: 120 } }
            }

            MouseArea {
                id: wordMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => root.handleWordClick(wordRect.index, mouse)
                onDoubleClicked: (mouse) => root.handleWordDoubleClick(wordRect.index)
            }
        }
    }

    component SelectionHandle: Item {
        property bool isEnd: false
        signal dragged(int index)

        visible: root.hasSelection && !root.isMultiSelect
        width: 16
        height: 16
        z: 200

        x: isEnd
            ? root.wX(root.lastIdx) + root.wW(root.lastIdx) - width / 2
            : root.wX(root.firstIdx) - width / 2
        y: isEnd
            ? root.wY(root.lastIdx) + root.wH(root.lastIdx) - height / 2
            : root.wY(root.firstIdx) - height / 2

        Rectangle {
            anchors.fill: parent
            radius: 8
            color: M3.nothing ? M3.red : M3.primary
            border.color: M3.nothing ? M3.fgSurface : M3.fgPrimary
            border.width: M3.nothing ? 1 : 2
        }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -8
            cursorShape: Qt.SizeAllCursor
            preventStealing: true
            onPositionChanged: (mouse) => {
                if (pressed) {
                    const gp = mapToItem(root, mouse.x, mouse.y)
                    const idx = root.findNearestWord(gp.x, gp.y)
                    if (idx >= 0) parent.dragged(idx)
                }
            }
        }
    }

    SelectionHandle {
        isEnd: false
        onDragged: (index) => root.handleStartDragged(index)
    }

    SelectionHandle {
        isEnd: true
        onDragged: (index) => root.handleEndDragged(index)
    }

    component StatusPill: Rectangle {
        id: pill
        property alias text: pillText.text
        property string icon: ""
        property bool animateIcon: false

        x: root.regionX + (root.regionW / 2) - (width / 2)
        y: root.regionY + (root.regionH / 2) - (height / 2)
        width: statusRow.implicitWidth + 32
        height: 44
        radius: M3.nothing ? 22 : 12
        color: M3.nothing ? M3.surfaceContainerHigh : M3.inverseSurface
        border.width: M3.nothing ? 1 : 0
        border.color: M3.outlineVariant
        z: 100

        RowLayout {
            id: statusRow
            anchors.centerIn: parent
            spacing: 8

            Text {
                visible: pill.icon !== "" && M3.hasIcons
                text: pill.icon
                color: M3.nothing ? M3.fgSurface : M3.inverseOnSurface
                font.family: M3.iconFont
                font.pixelSize: 20

                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    running: pill.animateIcon && pill.visible
                    NumberAnimation { to: 0.35; duration: 650 }
                    NumberAnimation { to: 1.0; duration: 650 }
                }
            }

            Text {
                id: pillText
                color: M3.nothing ? M3.fgSurface : M3.inverseOnSurface
                font.pixelSize: M3.nothing ? 11 : 14
                font.family: M3.nothing ? M3.monoFont : Qt.application.font.family
                font.letterSpacing: M3.nothing ? 1.5 : 0
            }
        }
    }

    StatusPill {
        visible: root.loading
        text: Lang.t("ui.ocr.loading")
        icon: "hourglass_top"
        animateIcon: true
    }

    StatusPill {
        visible: !root.loading && root.words.length === 0
        text: Lang.t("ui.ocr.empty")
        icon: "search_off"
    }

    Rectangle {
        id: actionBar
        visible: !root.loading
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40
        width: actionRow.implicitWidth + 16
        height: actionRow.implicitHeight + 16
        radius: height / 2
        color: M3.surfaceContainerHigh
        border.color: M3.outlineVariant
        border.width: 1
        z: 300

        MouseArea { anchors.fill: parent }

        RowLayout {
            id: actionRow
            anchors.centerIn: parent
            spacing: 4

            MButton {
                label: Lang.t("ui.ocr.search"); icon: "search"
                enabled: root.hasSelection
                onClicked: root.smartRequested()
            }
            MButton {
                label: Lang.t("ui.ocr.copy"); icon: "content_copy"
                enabled: root.hasSelection
                onClicked: root.copyRequested()
            }
            MButton {
                label: Lang.t("ui.ocr.translate"); icon: "translate"
                enabled: root.hasSelection
                onClicked: root.translateRequested()
            }
            MButton {
                label: Lang.t("ui.ocr.all"); icon: "select_all"
                enabled: root.words.length > 0
                onClicked: root.selectAllRequested()
            }

            Rectangle {
                width: 1; height: 24
                color: M3.outlineVariant
                Layout.leftMargin: 4; Layout.rightMargin: 4
            }

            MButton {
                label: Lang.t("ui.ocr.lensShort"); icon: "image_search"
                onClicked: root.lensRequested()
            }
        }
    }
}
