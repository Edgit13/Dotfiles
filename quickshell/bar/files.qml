// Entry point for the standalone Edots Files process.
//
// Quickshell only allows directory imports inside the launch config folder,
// and the app lives in quickshell/files/.  Loading it with Qt.createComponent
// keeps the config root at quickshell/bar (so root:/theme, root:/settings and
// root:/linear work exactly as in the bar) without an import outside the root.
//
// Run it with:  qs -p ~/.config/quickshell/bar/files.qml
// (`edots files` handles the single-instance IPC.)
import Quickshell
import QtQuick

ShellRoot {
    id: root

    property var appWindow: null

    Component.onCompleted: {
        // shellPath() is relative to this config, so the repo checkout and the
        // installed ~/.config/quickshell tree both work without guessing HOME.
        const path = Quickshell.env("EDOTS_FILES_APP")
            || Quickshell.shellPath("../files/FilesApp.qml")
        const component = Qt.createComponent(
            path.startsWith("file://") ? path : "file://" + path)
        if (component.status === Component.Ready) {
            root.appWindow = component.createObject(null)
            if (root.appWindow === null)
                console.error("Edots Files: could not create the window")
        } else {
            console.error("Edots Files: " + component.errorString())
        }
    }
}
