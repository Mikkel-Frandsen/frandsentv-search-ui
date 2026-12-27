import QtQuick
import QtQuick.Controls
import FrandsenTV.Media 1.0
import FrandsenTV.Ui 1.0
import "../components"

Item {
    id: playerView
    signal closed()

    function open(path, id, pos, aid, key) {
        console.log("path", path, "id", id, "pos", pos, "aid", aid, "key", key)
        currentId = id || ""
        streamKey = key || ""
        segments = ({})
        videoPlayer.startPosition = pos
        videoPlayer.setAudioId(aid || 0)   // before source, which starts playback
        videoPlayer.source = path
        videoPlayer.stremioId = id
        controls.hide()
        controls.forceActiveFocus()
    }
    function takeFocus() { controls.forceActiveFocus() }
    function stopPlayback() {
        lastId = videoPlayer.stremioId
        lastPosition = videoPlayer.position
        lastDuration = videoPlayer.duration
        videoPlayer.stop()
    }
    function close() { stopPlayback(); closed() }

    property string currentId: ""
    property string streamKey: ""
    signal switchStreamRequested()
    property string lastId: ""
    property real lastPosition: 0
    property real lastDuration: 0
    property string nextEpisodeId: ""
    signal playNextRequested()
    property string title: ""
    property string subtitle: ""
    property var segments: ({})

    focus: true
    onVisibleChanged: if (visible) controls.forceActiveFocus()
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_F) { videoPlayer.toggleFullscreen(); event.accepted = true }
    }

    // Settings > Player > Subtitles. Needs MpvObject::setMpvProperty (see INSTALL.md);
    // without it this does nothing, so the file works before and after that change.
    readonly property string subLook: Math.round(Ui.subSize) + "|" + Math.round(Ui.subMarginY) + "|" + Number(Ui.subBox)
    onSubLookChanged: applySubtitleLook()
    function applySubtitleLook() {
        if (typeof videoPlayer.setMpvProperty !== "function") return
        videoPlayer.setMpvProperty("sub-font-size", String(Math.round(Ui.subSize)))
        videoPlayer.setMpvProperty("sub-margin-y", String(Math.round(Ui.subMarginY)))
        const boxed = Number(Ui.subBox) > 0.5
        videoPlayer.setMpvProperty("sub-back-color", boxed ? "#C0000000" : "#00000000")
        videoPlayer.setMpvProperty("sub-border-style", boxed ? "opaque-box" : "outline-and-shadow")
    }

    MpvVideoPlayer {
        id: videoPlayer
        anchors.fill: parent
        focus: false
        Component.onCompleted: playerView.applySubtitleLook()
        onProgressSaved: (stremioId, position, duration) => coreClient.saveProgress(stremioId, position, duration)
        onSubtitlesChecked: (hasEnglish) => { if (!hasEnglish) coreClient.getSubtitles(playerView.currentId, "en") }
    }
    Connections {
        target: coreClient
        function onSubtitlesReceived(url, lang) { if (url !== "") videoPlayer.addSubtitleTrack(url, lang) }
        function onSkipSegmentsReceived(id, segs) {
            if (id === playerView.currentId) playerView.segments = segs
        }
    }

    PlayerControls {
        id: controls
        anchors.fill: parent
        focus: true
        player: videoPlayer
        hasNext: playerView.nextEpisodeId !== ""
        segments: playerView.segments
        title: playerView.title
        subtitle: playerView.subtitle
        onPlayNextRequested: playerView.playNextRequested()
        onCloseRequested: playerView.close()
        canSwitchStream: playerView.streamKey !== ""
        onSwitchStreamRequested: playerView.switchStreamRequested()
    }
}
