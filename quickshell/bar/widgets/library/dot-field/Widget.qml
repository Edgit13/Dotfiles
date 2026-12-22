import qs.theme
import qs.punktum
import qs.services
import qs.widgets.desktop
import QtQuick
import Quickshell

// Dot field — the Punktum halftone as a desktop ornament.
CustomWidget {
    id: root
    DotField {
        anchors.fill: parent
        auto: root.opt("drift", false)
        track: !root.opt("drift", false)
        density: root.opt("density", 0.6)
        cell: root.opt("cell", 11)
        colorA: root.onColor
        colorB: root.accentColor
        alphaB: 0.8
    }
}
