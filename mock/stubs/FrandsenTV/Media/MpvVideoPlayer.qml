import QtQuick

// Stand-in for the mpv player: a black screen that is always "playing"
Rectangle {
    color: "black"
    property real startPosition: 0
    property string source: ""
    property string stremioId: ""
    property real position: 60
    property real duration: 6000
    property bool paused: false
    signal progressSaved(string stremioId, real position, real duration)
    signal subtitlesChecked(bool hasEnglish)
    function setAudioId(id) {}
    function stop() { source = "" }
    function toggleFullscreen() {}
    function addSubtitleTrack(url, lang) {}
    Text { anchors.centerIn: parent; text: "Playing " + parent.stremioId; color: "#7D828B"; font.pixelSize: 32 }
}
