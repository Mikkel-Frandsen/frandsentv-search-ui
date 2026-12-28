import QtQuick
import QtQuick.Controls
import "Theme.js" as Theme
import "../icons"

// One card in a row (sketch A): artwork only, no text. The page's hero
// shows the focused card's title and details instead.
//   landscape: false = 2:3 poster, true = 16:9 backdrop (Continue watching)
// Remote: tap OK opens details (clicked), hold OK / Menu opens the quick menu,
// Play/Space plays straight away (playClicked).
FocusScope {
    id: root

    property string title: ""
    property string subtitle: ""
    property string posterPath: ""
    property string backdropPath: ""
    property string content_id: ""
    property var ratings: ({})
    // 0..1 watched fraction; anything <= 0 hides the bar
    property real progress: 0
    property bool landscape: false
    // Your own state (MediaSection passes userState first, then the item's fields)
    property bool favorite: false
    property bool watchlist: false
    property int rating: 0
    // Top 10 rows: 1..10 draws a big outlined number to the left of the poster.
    // The card is then wider than the poster by rankSpace (MediaSection sizes it).
    property int rank: 0
    readonly property int rankSpace: rank > 0 ? Math.round(height * 0.36) : 0

    signal menuRequested()          // hold OK, or the Menu key
    signal clicked()
    signal playClicked(string id)

    // MediaSection sets the real size; these are the defaults
    width: landscape ? 256 : 160
    height: landscape ? 144 : 240

        // Focused card sits above its neighbours while it is scaled up
    z: activeFocus ? 1 : 0
    scale: activeFocus ? Theme.focusScale : 1.0
    transformOrigin: Item.Top        // grow down and sideways, away from the row title
    // Cards left of the focused one fade out, so their edge never peeks into the margin
    property bool passed: false
    opacity: passed ? 0 : activeFocus ? 1.0 : 0.78
    Behavior on scale   { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
    Behavior on opacity { NumberAnimation { duration: Theme.anim } }

    // Wide cards use the backdrop, and fall back to the poster when there is
    // none or it fails to load
    property bool backdropFailed: false
    onBackdropPathChanged: backdropFailed = false
    ListView.onReused: {
        backdropFailed = false
        holdTimer.stop()
    }
    readonly property bool artReady: art.status === Image.Ready
    readonly property string artSource: landscape && !backdropFailed && backdropPath
        ? Theme.img(backdropPath, "w780")
        : Theme.img(posterPath, "w342")

    // Rank number: solid and heavy, its right edge tucked just under the poster.
    // Muted grey normally, white on the focused card.
    Text {
        visible: root.rank > 0
        text: root.rank
        anchors.right: frame.left
        anchors.rightMargin: -Math.round(root.height * 0.05)   // slight overlap, poster draws on top
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -Math.round(root.height * 0.04)  // sit on the baseline of the poster
        font.pixelSize: Math.round(root.height * (root.rank >= 10 ? 0.62 : 0.78))
        font.weight: Font.Black
        font.letterSpacing: root.rank >= 10 ? -Math.round(root.height * 0.05) : 0
        color: root.activeFocus ? Theme.textDim : "#2E3139"   // quiet: the poster stays the star
        // Curves instead of a glyph texture: sharp at this size and while the card scales.
        // (Qt 6.7+. On older Qt use renderType: Text.NativeRendering.)
        renderType: Text.CurveRendering
        antialiasing: true
        Behavior on color { ColorAnimation { duration: Theme.anim } }
    }

    Rectangle {
        id: frame
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.left: parent.left
        anchors.leftMargin: root.rankSpace
        radius: 8
        color: Theme.surface

        Image {
            id: art
            anchors.fill: parent
            source: root.artSource
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize.width: Math.ceil(frame.width * Theme.focusScale)   // sharp when focused
            visible: status === Image.Ready
            onStatusChanged: if (status === Image.Error && root.landscape && !root.backdropFailed)
                root.backdropFailed = true
        }

        // No artwork (yet): show the title so the card is still recognisable
        Text {
            anchors.fill: parent
            anchors.margins: 12
            visible: art.status !== Image.Ready
            text: root.title
            color: Theme.textDim
            font.pixelSize: Math.round(15 * frame.width / (root.landscape ? 256 : 160))
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        // Watch progress along the bottom edge
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 5
            color: "#99000000"
            visible: root.progress > 0
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * Math.min(Math.max(root.progress, 0), 1)
                color: Theme.accent
            }
        }

        // Top-right badges: heart = favorite, check = watchlist
        Row {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 6
            spacing: 4

            Loader {
                active: root.favorite
                sourceComponent: Rectangle {
                    width: 24; height: 24; radius: 12
                    color: "#CC000000"
                    HeartIcon {
                        anchors.centerIn: parent
                        width: 14; height: 14
                        filled: true
                        fillColor: "#e63946"; strokeColor: "#e63946"
                    }
                }
            }
            Loader {
                active: root.watchlist
                sourceComponent: Rectangle {
                    width: 24; height: 24; radius: 12
                    color: "#CC000000"
                    WatchlistIcon {
                        anchors.centerIn: parent
                        width: 14; height: 14
                        checked: true
                        fillColor: Theme.accent
                        markColor: "#CC000000"
                    }
                }
            }
        }

        // Bottom-left: your rating, sitting just above the progress bar
        Loader {
            active: root.rating > 0
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: 6
            anchors.bottomMargin: root.progress > 0 ? 11 : 6
            sourceComponent: Rectangle {
                width: ratingRow.implicitWidth + 12
                height: 22
                radius: 4
                color: "#CC000000"
                Row {
                    id: ratingRow
                    anchors.centerIn: parent
                    spacing: 4
                    StarIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12; height: 12
                        filled: true
                        fillColor: Theme.accent; strokeColor: Theme.accent
                        strokeWidth: 1
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.rating
                        color: Theme.accent
                        font.pixelSize: 12
                        font.bold: true
                    }
                }
            }
        }
    }
    // Focus ring, just outside the artwork
    Rectangle {
        anchors.fill: frame
        anchors.margins: -Theme.focusRing - 1
        radius: frame.radius + Theme.focusRing
        color: "transparent"
        border.color: Theme.textStrong
        border.width: Theme.focusRing
        visible: root.activeFocus
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            root.forceActiveFocus()
            root.clicked()
        }
    }

    // Tap OK = details (on release). Hold OK ~0.5 s = quick menu.
    // Auto-repeat presses/releases while holding are ignored; the timer decides.
    property bool holdHandled: false
    Timer {
        id: holdTimer
        interval: 500
        onTriggered: { root.holdHandled = true; root.menuRequested() }
    }
    Keys.onPressed: event => {
        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return
        event.accepted = true
        if (event.isAutoRepeat) return
        root.holdHandled = false
        holdTimer.restart()
    }
    Keys.onReleased: event => {
        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return
        event.accepted = true
        if (event.isAutoRepeat) return
        // Only a press that started on this card counts. A release left over from
        // closing a popup (timer not running) does nothing.
        if (holdTimer.running) { holdTimer.stop(); root.clicked() }
    }
    // The remote's Menu / context-menu key opens it straight away
    Keys.onMenuPressed: root.menuRequested()
    // The CEC bridge sends Space for the remote's Play/Pause button
    Keys.onSpacePressed:  root.playClicked(root.content_id)
}
