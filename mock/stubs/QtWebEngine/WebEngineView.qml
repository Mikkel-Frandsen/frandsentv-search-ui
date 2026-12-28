import QtQuick
// Stand-in: an empty page, so the demo doesn't need Qt WebEngine
Rectangle {
    enum LoadStatus { LoadStartedStatus, LoadStoppedStatus, LoadSucceededStatus, LoadFailedStatus }
    property url url
    property var profile
    property real zoomFactor: 1
    property color backgroundColor: "white"
    property bool activeFocusOnPress: true
    property bool loading: false
    property int loadProgress: 100
    property WebEngineSettings settings: WebEngineSettings {}
    property var userScripts: ({ insert: () => {} })
    signal fullScreenRequested(var request)
    signal javaScriptConsoleMessage(int level, string message, int lineNumber, string sourceID)
    signal newWindowRequested(var request)
    signal windowCloseRequested()
    function runJavaScript(code, world, done) {}
    color: backgroundColor
}
