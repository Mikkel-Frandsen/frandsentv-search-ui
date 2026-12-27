import QtQuick
import QtWebEngine

// Full-screen JetPunk (jetpunk.com) quiz site.
// It's a normal desktop site, so it gets a normal browser and a zoom that
// keeps the text readable on a TV.
//   Back key -> leave JetPunk
//   Home key -> leave JetPunk
FocusScope {
    id: root

    signal closed()

    // Load the page the first time the view opens, not at startup
    property bool started: false

    // 1.0 = normal size. Raise it if the text is too small from the couch.
    property real zoom: 1.5

    function open() {
        if (!started) {
            web.url = "https://www.jetpunk.com/"
            started = true
        }
        visible = true
        web.forceActiveFocus()
    }

    function close() {
        visible = false
        closed()
    }

    visible: false

    // Own profile, so a JetPunk login and quiz history survive restarts
    WebEngineProfile {
        id: jpProfile
        storageName: "jetpunk"
        persistentCookiesPolicy: WebEngineProfile.ForcePersistentCookies
    }

    WebEngineView {
        id: web
        anchors.fill: parent
        focus: true
        profile: jpProfile
        backgroundColor: "white"
        zoomFactor: root.zoom

        // Chromium can reset the zoom after a page load; put it back
        onLoadingChanged: loadRequest => {
            if (loadRequest.status === WebEngineView.LoadSucceededStatus)
                zoomFactor = root.zoom
        }
        onFullScreenRequested: request => request.accept()
    }

    // Esc is left to the page (quizzes use the keyboard); only Back and Home leave
    Shortcut {
        sequences: ["Back"]
        enabled: root.visible
        onActivated: root.close()
    }

    Shortcut {
        sequences: ["Home Page"]
        enabled: root.visible
        onActivated: root.close()
    }
}