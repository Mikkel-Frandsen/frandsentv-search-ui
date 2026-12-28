import QtQuick
import ".." as Components
import "../Theme.js" as Theme
import "../../icons"

// A movie or show in the results: the home page's MediaCard with title and
// year under it (there is no hero here to show them).
FocusScope {
    id: root

    property var media: ({})
    property real textPx: 16
    signal chosen()

    // MediaCard grows downwards from its top edge; the text moves out of its way
    readonly property int artHeight: Math.round(width * 1.5)
    readonly property int grow: Math.ceil(artHeight * (Theme.focusScale - 1)) + Theme.focusRing

    implicitHeight: artHeight + grow + 8 + Math.ceil(textPx * 2.6)

    Components.MediaCard {
        id: card
        focus: true
        width: root.width
        height: root.artHeight
        // no title: it is already under the card, so a missing poster gets an icon
        posterPath: root.media.image
        content_id: root.media.id
        onClicked: root.chosen()
        // No quick menu here: a slow press on OK chooses too, instead of doing nothing
        onMenuRequested: root.chosen()

        // Fades away when the poster has loaded
        Rectangle {
            anchors.fill: parent
            radius: 8
            color: Theme.surface
            opacity: card.artReady ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 200 } }
            FilmIcon {
                anchors.centerIn: parent
                width: Math.round(root.width * 0.28); height: width
                color: Theme.textFaint
            }
        }
    }

    Column {
        width: parent.width
        y: root.artHeight + 8 + (root.activeFocus ? root.grow : 0)
        Behavior on y { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
        Text {
            width: parent.width
            text: root.media.title
            color: root.activeFocus ? Theme.textStrong : Theme.text
            font.pixelSize: Math.round(root.textPx)
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            text: root.media.type === "tv" ? (root.media.year ? root.media.year + " · TV" : "TV") : root.media.year
            color: Theme.textDim
            font.pixelSize: Math.round(root.textPx * 0.9)
            elide: Text.ElideRight
        }
    }

    Accessible.role: Accessible.Button
    Accessible.name: root.media.title + (root.media.year ? ", " + root.media.year : "")
        + (root.media.type === "tv" ? ", TV show" : root.media.type === "movie" ? ", movie" : "")
    Accessible.focusable: true
    Accessible.focused: root.activeFocus
    Accessible.onPressAction: root.chosen()
}
