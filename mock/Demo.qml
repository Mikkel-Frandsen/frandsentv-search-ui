import QtQuick
import QtQuick.Controls
import "../components/Theme.js" as Theme
import "../pages" as Pages

// Window for trying the search page on its own. The search opens at once;
// after closing it, OK/Enter opens it again.
ApplicationWindow {
    id: root
    required property var backend
    property bool startFullscreen: false
    property string chosen: ""

    visible: true
    width: 1280
    height: 720
    minimumWidth: 360
    minimumHeight: 420
    title: "FrandsenTV search"
    color: Theme.bg
    visibility: startFullscreen ? Window.FullScreen : Window.Windowed

    Shortcut {
        sequence: "F11"
        onActivated: root.visibility = root.visibility === Window.FullScreen ? Window.Windowed : Window.FullScreen
    }

    Item {
        id: home
        anchors.fill: parent
        Keys.onReturnPressed: search.open()
        Keys.onEnterPressed: search.open()
        Text {
            anchors.centerIn: parent
            text: "Search is closed. Press Enter to open it."
            color: Theme.textDim
            font.pixelSize: 20
        }
        MouseArea { anchors.fill: parent; onClicked: search.open() }
    }

    Pages.SearchPage {
        id: search
        anchors.fill: parent
        backend: root.backend
        onClosed: home.forceActiveFocus()
        onResultSelected: (kind, type, id) => {
            root.chosen = "resultSelected(\"" + kind + "\", \"" + type + "\", \"" + id + "\")"
            console.info(root.chosen)
            toast.restart()
        }
    }

    // What the page emitted, so choosing a result is visible in the demo
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        width: toastText.implicitWidth + 40
        height: 44
        radius: 22
        color: Theme.textStrong
        visible: toast.running
        Text { id: toastText; anchors.centerIn: parent; text: root.chosen; color: Theme.bg; font.pixelSize: 16 }
    }
    Timer { id: toast; interval: 2500 }

    Component.onCompleted: search.open()
}
