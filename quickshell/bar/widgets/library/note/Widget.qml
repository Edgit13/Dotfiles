import qs.theme
import qs.punktum
import qs.services
import qs.widgets.desktop
import QtQuick
import Quickshell

// Sticky note.
CustomWidget {
    id: root
    Column {
        anchors.fill: parent
        spacing: root.unit * 0.05
        Row {
            spacing: root.unit * 0.05
            Rectangle { width: root.unit * 0.05; height: width; radius: width / 2; color: root.accentColor; anchors.verticalCenter: parent.verticalCenter }
            Text {
                text: root.opt("title", "Note")
                color: root.onColor
                opacity: 0.75
                font { family: ThemePunktum.mono; pixelSize: root.unit * 0.07; letterSpacing: 1 }
            }
        }
        Text {
            width: parent.width
            height: parent.height - root.unit * 0.14
            text: root.opt("text", "")
            color: root.onColor
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
            font { family: Theme.type.bodyMedium.family; pixelSize: root.unit * (root.opt("big", false) ? 0.12 : 0.085) }
        }
    }
}
