import QtQuick
import "Theme.js" as Theme

// "More like this" on the details page (final sketches 03 and 05).
//
// - 16:9 backdrop cards, the same size as the episode cards, title and
//   "year · genre" under each. Poster (cropped) when a title has no backdrop.
// - Focus is a white ring, no scaling, nothing extra on focus.
// - Fixed focus column like the episode row (StrictlyEnforceRange).
// - showHeading: movies show a small "More like this" heading (same style as
//   "Cast & crew"); on shows the pinned tab is the heading, so it is off there.
// - Left/Right moves, OK emits showDetails. Up/Down are left to the parent.
FocusScope {
    id: row

    property var model: []
    property bool showHeading: true
    property real cardScale: 1.0                // pass Ui.episodeScale: same size as episodes
    property int edge: Theme.focusRing + 2      // room around a card for its ring
    readonly property int cardW: Math.round(256 * cardScale)
    readonly property int cardH: Math.round(144 * cardScale)
    readonly property int textH: Math.round(46 * cardScale)    // title + "year · genre"
    property alias currentIndex: list.currentIndex
    readonly property int count: list.count

    signal showDetails(var item)

    // Back to a title: the card that was opened
    function restoreIndex(i) {
        if (list.count === 0) return
        list.currentIndex = Math.max(0, Math.min(i, list.count - 1))
        list.positionViewAtIndex(list.currentIndex, ListView.Beginning)
    }

    // genres may arrive as a JS array, a QVariantList or a "Drama,Thriller" string
    function firstGenre(g) {
        if (!g) return ""
        const list = typeof g === "string" ? g.split(",") : Array.from(g)
        const first = list.map(x => String(x).trim()).find(x => x)
        return first || ""
    }
    function subtitle(m) {
        return [m.year > 0 ? m.year : null, firstGenre(m.genres) || null]
            .filter(x => x).join("  ·  ")
    }

    implicitHeight: (showHeading ? heading.height + 12 : 0) + list.height
    implicitWidth: 5 * cardW

    Text {
        id: heading
        visible: row.showHeading
        x: row.edge
        text: "More like this"
        color: Theme.textStrong
        font.pixelSize: 22
        font.weight: Font.DemiBold
    }

    ListView {
        id: list
        focus: true                             // the cards get the keys
        y: row.showHeading ? heading.height + 12 : 0
        width: row.width
        height: row.edge + row.cardH + row.textH
        orientation: ListView.Horizontal
        spacing: 20
        model: row.model
        keyNavigationEnabled: true
        highlightRangeMode: ListView.StrictlyEnforceRange   // fixed focus column, like the episodes
        preferredHighlightBegin: row.edge
        preferredHighlightEnd: row.edge + row.cardW
        highlightMoveDuration: 180

        Keys.onReturnPressed: if (currentItem) row.showDetails(currentItem.modelData)
        Keys.onEnterPressed:  if (currentItem) row.showDetails(currentItem.modelData)

        delegate: Item {
            id: card
            required property var modelData
            required property int index
            readonly property bool focused: ListView.isCurrentItem && list.activeFocus
            width: row.cardW
            height: list.height

            Rectangle {
                id: frame
                y: row.edge
                width: row.cardW
                height: row.cardH
                radius: 8
                color: Theme.surface

                Image {
                    id: art
                    anchors.fill: parent
                    source: Theme.img(Theme.backdropOf(card.modelData), "w780")
                        || Theme.img(card.modelData.poster, "w342")
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: Math.ceil(row.cardW * Theme.focusScale)
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                }
                // No artwork: the title on the empty card
                Text {
                    anchors.fill: parent
                    anchors.margins: 12
                    visible: art.status !== Image.Ready
                    text: card.modelData.title || ""
                    color: Theme.textDim
                    font.pixelSize: Math.round(15 * row.cardScale)
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
            }

            // Focus ring (no scaling)
            Rectangle {
                x: frame.x - Theme.focusRing - 1
                y: frame.y - Theme.focusRing - 1
                width: frame.width + 2 * (Theme.focusRing + 1)
                height: frame.height + 2 * (Theme.focusRing + 1)
                radius: frame.radius + Theme.focusRing
                color: "transparent"
                border.color: Theme.textStrong
                border.width: Theme.focusRing
                visible: card.focused
            }

            Column {
                anchors.top: frame.bottom
                anchors.topMargin: 10
                width: parent.width
                spacing: 2
                Text {
                    width: parent.width
                    text: card.modelData.title || ""
                    color: card.focused ? Theme.textStrong : Theme.text
                    font.pixelSize: Math.round(15 * row.cardScale)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    text: row.subtitle(card.modelData)
                    color: Theme.textDim
                    font.pixelSize: Math.round(13 * row.cardScale)
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: { list.currentIndex = card.index; row.showDetails(card.modelData) }
            }
        }
    }
}
