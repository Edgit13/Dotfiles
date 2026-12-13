import "root:/theme"
import QtQuick
import QtQuick.Layouts

// WidgetSlot — обгортка віджета: або в авто-кластері (GridLayout), або вільно на екрані (за збереженими x/y).
// У режимі редагування — рамка, перетягування мишею та кутовий ресайз (50–250%), як у Ryoku.
// Правий клік будь-коли відкриває меню віджета (перемістити / замкнути / сховати / розмір / позиція).
Item {
    id: slot

    required property string kind
    property Item layoutHost
    property Item freeHost
    property real unit: 200
    property real wFactor: 1
    property real hFactor: 1
    default property alias content: box.data

    signal menuRequested(string kind, real x, real y)

    readonly property bool free: WidgetsConfig.placementOf(kind) === "free"
    readonly property bool locked: WidgetsConfig.lockedOf(kind)
    property bool dragging: false
    property bool resizing: false
    // під час ресайзу показуємо проміжний масштаб, у конфіг пишемо лише на відпусканні
    property real liveScale: 1
    readonly property real sizeScale: WidgetsConfig.scaleOf(kind)
    readonly property real shownScale: resizing ? liveScale : sizeScale
    // контент усередині теж масштабується, інакше віджет лише отримує порожні поля
    readonly property real contentUnit: unit * shownScale

    readonly property real rangeX: Math.max(0, (freeHost ? freeHost.width : 0) - width)
    readonly property real rangeY: Math.max(0, (freeHost ? freeHost.height : 0) - height)

    parent: free ? freeHost : layoutHost
    implicitWidth: unit * wFactor * shownScale
    implicitHeight: unit * hFactor * shownScale
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight
    z: dragging || resizing ? 10 : 0

    // координати вільного віджета: частка від доступного діапазону (завжди лишається на екрані)
    Binding { target: slot; property: "x"; value: WidgetsConfig.fxOf(slot.kind) * slot.rangeX; when: slot.free && !slot.dragging && !slot.resizing }
    Binding { target: slot; property: "y"; value: WidgetsConfig.fyOf(slot.kind) * slot.rangeY; when: slot.free && !slot.dragging && !slot.resizing }

    Item { id: box; anchors.fill: parent }

    Rectangle {
        anchors.fill: parent
        visible: WidgetsConfig.editing
        color: slot.locked ? Theme.alpha(ThemeColors.warning, slot.dragging ? 0.16 : 0.05)
             : slot.dragging ? Theme.alpha(ThemeColors.primary, 0.14)
             : Theme.alpha(ThemeColors.primary, handle.containsMouse ? 0.08 : 0)
        radius: Math.min(Theme.shape.token("xl"), Math.min(width, height) / 2)
        border.width: 2
        border.color: slot.locked ? ThemeColors.warning : ThemeColors.primary
        opacity: handle.containsMouse || slot.dragging || slot.locked ? 1 : 0.6
        Behavior on opacity { MotionAnimation { role: "hover" } }
    }

    // замкнений віджет не рухається й не змінює розмір, але меню працює
    Rectangle {
        visible: WidgetsConfig.editing && slot.locked
        z: 55
        width: Math.max(20, unit * 0.11); height: width; radius: width / 2
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: 6
        color: ThemeColors.warningContainer
        Text {
            anchors.centerIn: parent
            text: "lock"
            font { family: Theme.type.icons; pixelSize: parent.width * 0.58 }
            color: ThemeColors.fgWarningContainer
        }
    }

    MouseArea {
        id: handle
        anchors.fill: parent
        enabled: WidgetsConfig.editing && !slot.locked
        visible: WidgetsConfig.editing
        hoverEnabled: true
        preventStealing: true
        cursorShape: slot.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

        property real grabX: 0       // зміщення курсора всередині віджета
        property real grabY: 0
        property real startX: 0      // позиція курсора при натисканні (координати freeHost)
        property real startY: 0
        property bool armed: false

        function _clamp(v, max) { return Math.max(0, Math.min(max, v)) }

        onPressed: (m) => {
            if (!slot.freeHost) return
            const p = slot.mapToItem(slot.freeHost, m.x, m.y)
            grabX = m.x; grabY = m.y
            startX = p.x; startY = p.y
            armed = true
        }
        onPositionChanged: (m) => {
            if (!armed || !slot.freeHost) return
            const p = slot.mapToItem(slot.freeHost, m.x, m.y)
            if (!slot.dragging) {
                if (Math.abs(p.x - startX) + Math.abs(p.y - startY) < 4) return
                // початок перетягування: авто-віджет стає вільним на тому ж місці
                const o = slot.mapToItem(slot.freeHost, 0, 0)
                slot.dragging = true
                if (!slot.free) {
                    WidgetsConfig.setFree(slot.kind,
                        slot.rangeX > 0 ? _clamp(o.x / slot.rangeX, 1) : 0,
                        slot.rangeY > 0 ? _clamp(o.y / slot.rangeY, 1) : 0)
                }
                slot.x = _clamp(o.x, slot.rangeX)
                slot.y = _clamp(o.y, slot.rangeY)
                return
            }
            slot.x = _clamp(p.x - grabX, slot.rangeX)
            slot.y = _clamp(p.y - grabY, slot.rangeY)
        }
        onReleased: {
            if (slot.dragging) {
                WidgetsConfig.setFree(slot.kind,
                    slot.rangeX > 0 ? _clamp(slot.x / slot.rangeX, 1) : 0,
                    slot.rangeY > 0 ? _clamp(slot.y / slot.rangeY, 1) : 0)
                slot.dragging = false
            }
            armed = false
        }
        onCanceled: { slot.dragging = false; armed = false }
    }

    // кутовий ресайз: тягнеш праворуч-униз — віджет росте (50–250 %)
    Rectangle {
        id: resizeHandle
        visible: WidgetsConfig.editing && !slot.locked
        z: 60
        width: Math.max(16, unit * 0.1); height: width; radius: width / 2
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 4
        color: resizeMa.pressed ? ThemeColors.fgPrimary : ThemeColors.primary
        border.width: 2
        border.color: ThemeColors.fgPrimary
        opacity: resizeMa.containsMouse || resizeMa.pressed ? 1 : 0.9
        Text {
            anchors.centerIn: parent
            text: "south_east"
            font { family: Theme.type.icons; pixelSize: parent.width * 0.55 }
            color: ThemeColors.fgPrimary
        }

        MouseArea {
            id: resizeMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.SizeFDiagCursor

            property real startScale: 1
            property real startX: 0
            property real startY: 0

            onPressed: (m) => {
                if (!slot.freeHost) return
                const p = slot.mapToItem(slot.freeHost, m.x, m.y)
                startScale = WidgetsConfig.scaleOf(slot.kind)
                startX = p.x; startY = p.y
                slot.liveScale = startScale
                slot.resizing = true
            }
            onPositionChanged: (m) => {
                if (!slot.resizing || !slot.freeHost) return
                const p = slot.mapToItem(slot.freeHost, m.x, m.y)
                const base = Math.max(1, slot.unit * slot.wFactor)
                const s = startScale + (p.x - startX) / base
                slot.liveScale = Math.max(0.5, Math.min(2.5, s))
                if (slot.free && slot.freeHost) {
                    slot.x = Math.max(0, Math.min(slot.rangeX, slot.x))
                    slot.y = Math.max(0, Math.min(slot.rangeY, slot.y))
                }
            }
            onReleased: {
                if (!slot.resizing) return
                const s = slot.liveScale
                if (slot.free && slot.freeHost) {
                    WidgetsConfig.setFree(slot.kind,
                        slot.rangeX > 0 ? Math.max(0, Math.min(1, slot.x / slot.rangeX)) : 0,
                        slot.rangeY > 0 ? Math.max(0, Math.min(1, slot.y / slot.rangeY)) : 0)
                }
                WidgetsConfig.setScale(slot.kind, s)
                slot.resizing = false
            }
            onCanceled: { slot.resizing = false }
        }
    }

    // правий клік — меню віджета; ліві кліки проходять до контенту (кнопки медіа тощо)
    MouseArea {
        anchors.fill: parent
        z: 50
        acceptedButtons: Qt.RightButton
        onPressed: (m) => {
            if (m.button !== Qt.RightButton) { m.accepted = false; return }
            const p = slot.freeHost ? slot.mapToItem(slot.freeHost, m.x, m.y) : Qt.point(m.x, m.y)
            slot.menuRequested(slot.kind, p.x, p.y)
        }
    }
}
