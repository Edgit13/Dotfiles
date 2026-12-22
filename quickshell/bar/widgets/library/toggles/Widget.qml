import qs.theme
import qs.punktum
import qs.services
import qs.widgets.desktop
import QtQuick
import Quickshell

// Quick toggles.
CustomWidget {
    id: root
    readonly property var items: [
        { glyph: "notifications_off", label: "DND",   on: NotificationService.dnd, act: 0 },
        { glyph: "nightlight",        label: "Night", on: NightLightService.enabled, act: 1 },
        { glyph: "drag_pan",          label: "Move",  on: WidgetsConfig.editing, act: 2 }
    ]
    Row {
        anchors.centerIn: parent
        spacing: root.unit * 0.06
        Repeater {
            model: root.items
            Rectangle {
                id: btn
                required property var modelData
                width: root.opt("labels", true) ? root.unit * 0.52 : root.unit * 0.3
                height: root.unit * 0.3
                radius: height / 2
                color: modelData.on ? root.accentColor : Theme.alpha(root.onColor, ma.containsMouse ? 0.2 : 0.12)
                Behavior on color { ColorAnimation { duration: 150 } }
                Row {
                    anchors.centerIn: parent
                    spacing: root.unit * 0.03
                    Text {
                        text: btn.modelData.glyph
                        color: btn.modelData.on ? Theme.color.fgPrimary : root.onColor
                        font { family: Theme.type.icons; pixelSize: root.unit * 0.13 }
                    }
                    Text {
                        visible: root.opt("labels", true)
                        anchors.verticalCenter: parent.verticalCenter
                        text: btn.modelData.label
                        color: btn.modelData.on ? Theme.color.fgPrimary : root.onColor
                        font { family: ThemePunktum.mono; pixelSize: root.unit * 0.065 }
                    }
                }
                MouseArea {
                    id: ma
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (btn.modelData.act === 0) NotificationService.toggleDnd()
                        else if (btn.modelData.act === 1) NightLightService.toggle()
                        else { if (WidgetsConfig.editing) WidgetsConfig.setEditing(false); else WidgetsConfig.startEdit() }
                    }
                }
            }
        }
    }
}
