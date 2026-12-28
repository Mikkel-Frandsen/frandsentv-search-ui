import QtQuick
QtObject {
    property bool running: false
    property string title: ""
    property var systemIds: []
    signal finished(string gameId, int seconds)
    signal failed(string message)
    function system(id) { return { name: id } }
    function launch(game) {}
    function stop() {}
}
