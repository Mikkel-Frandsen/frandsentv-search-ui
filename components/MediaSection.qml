import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Theme.js" as Theme
import FrandsenTV.Ui 1.0

// FocusScope so that when the page gives this row focus, the inner card
// list gets it too (otherwise Left/Right never reach the ListView).
FocusScope {
    id: root
    implicitHeight: layout.implicitHeight

    property string title: ""
    property var model
    property bool landscape: false          // 16:9 cards (Continue watching)

    // Switch rows (Top 10): when switches is set, the title becomes RowSwitches.
    // Up from the cards goes to the title, Down from the title back to the cards.
    property var switches: []
    property string switchLabel: "TOP 10"
    readonly property bool hasSwitches: switches && switches.length > 0
    readonly property int currentSwitch: 0          // kept for the page's focus restore: the title is one stop now
    signal switchPicked(string key, string value)
        // Logging: the cards that were on screen while this row had focus for 1 s
    signal cardsSeen(var items, int first)

    // How many whole cards fit from the focused column to the right edge
    readonly property int visibleCards: Math.max(1, Math.floor(
        (listView.width - root.edge + listView.spacing) / (root.cardWidth + root.rankSpace + listView.spacing)))

    function reportSeen() {
        if (!root.activeFocus || !root.model || listView.count === 0) return
        const first = Math.max(0, listView.currentIndex)
        const last  = Math.min(listView.count - 1, first + root.visibleCards - 1)
        const items = []
        for (let i = first; i <= last; ++i) items.push(root.model[i])
        root.cardsSeen(items, first)
    }

    Timer {
        id: seenTimer
        interval: 1000                    // passing through a row doesn't count
        onTriggered: root.reportSeen()
    }
    function focusSwitches(i) { switchBar.focusSwitch(i) }

    // Top 10: big rank numbers next to the posters
    property bool ranked: false
    property string emptyText: "Nothing to show here right now"

    // Card size (Settings > Row size). "More like this" sets its own.
    property real cardScale: Ui.cardScale
    property real titleSize: Ui.rowTitleSize    // px

    // Keep 16:9 and 2:3, scaled by cardScale
    readonly property int cardWidth: Math.round((landscape ? 256 : 160) * cardScale)
    readonly property int cardHeight: Math.round((landscape ? 144 : 240) * cardScale)
    readonly property int rankSpace: ranked ? Math.round(cardHeight * 0.36) : 0   // same formula as MediaCard
    readonly property int edge: Theme.edgeFor(cardScale)   // room left/right for the focused card's scale + ring
    // The focused card grows downwards (MediaCard scales from its top edge), so
    // the row title can sit close to the cards: above them only the ring needs
    // room, below them the full growth + ring
    readonly property int padTop: Theme.focusRing + 1
    readonly property int padBottom: Math.ceil(cardHeight * (Theme.focusScale - 1)) + Theme.focusRing + 1

    property alias currentIndex: listView.currentIndex
    // The item under focus, for the page's hero
    readonly property var currentData: (model && listView.currentIndex >= 0) ? model[listView.currentIndex] : null

    function restoreIndex(i) {
        listView.currentIndex = Math.max(0, Math.min(i, listView.count - 1))
        listView.positionViewAtIndex(listView.currentIndex, ListView.Beginning)
    }
    signal playMovie(string movie, var item)   // item: the card's data, for the loading screen
    signal showDetails(var item)

    property var userState: ({})               // from Main via EntertainmentPage
    signal menuRequested(var item)

    // "S2:E5 • 23 min left" for a show in progress, "Up next S2:E6" for a fresh
    // next episode, otherwise the normal "year • genres"
    function subtitleFor(item) {
        if (item.season > 0 && item.episode > 0) {
            const ep = "S" + item.season + ":E" + item.episode
            if (!(item.progress > 0)) return "Up next " + ep
            const mins = Math.max(1, Math.round((item.remaining || 0) / 60))
            return ep + " • " + mins + " min left"
        }
        return item.year + " • " + item.genres
    }

    ColumnLayout {
        id: layout
        anchors.fill: parent
        spacing: 4

        Text {
            visible: !root.hasSwitches
            text: root.title
            leftPadding: root.edge
            color: root.activeFocus ? Theme.textStrong : Theme.textDim
            font.pixelSize: Math.round(root.titleSize)
            font.weight: Font.DemiBold
            Layout.fillWidth: true
        }

        // Switch rows: the title is RowSwitches (quiet tabs), with the
        // key hint at the right while it has focus
        Item {
            visible: root.hasSwitches
            z: 2                                    // the focused badge (scaled up) draws over the cards
            Layout.fillWidth: true
            Layout.preferredHeight: switchBar.implicitHeight
            Layout.leftMargin: root.edge

            RowSwitches {
                id: switchBar
                label: root.switchLabel
                switches: root.switches
                fontSize: root.titleSize
                rowActive: root.activeFocus
                onPicked: (key, value) => root.switchPicked(key, value)
                onExitDown: listView.forceActiveFocus()
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: root.edge + 40
                anchors.verticalCenter: parent.verticalCenter
                text: switchBar.hint
                color: Theme.textFaint
                font.pixelSize: Math.round(root.titleSize * 0.55)
                // Only where it fits: a long row of tabs (Top 10 services) leaves no room
                opacity: text && x > switchBar.implicitWidth + 40 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }
            }
        }

        // A horizontal ListView ignores topMargin, so the clipping happens one level
        // up: this box leaves room above and below for the focused card's scale + ring
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root.cardHeight + root.padTop + root.padBottom
            clip: true

        ListView {
            id: listView
            focus: true                         // the card list receives the keys
            anchors.fill: parent
            anchors.topMargin: root.padTop
            anchors.bottomMargin: root.padBottom

            orientation: ListView.Horizontal
            keyNavigationEnabled: true          // Left/Right move currentIndex
            spacing: Math.round(Ui.cardGap)     // Settings > Home & rows > Card spacing
            reuseItems: true                    // recycle cards instead of destroying/creating them
            cacheBuffer: 3 * (root.cardWidth + root.rankSpace + spacing)   // ~3 cards built ahead off-screen
            model: root.model

            // The focused card stays in a fixed column on the left and the row
            // slides under it, so the eye never has to hunt for focus
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: root.edge
            preferredHighlightEnd: root.edge + root.cardWidth + root.rankSpace
            highlightMoveDuration: 180

            // Switch rows: Up goes to the title first. Other rows let Up through to the page.
            Keys.onUpPressed: event => {
                if (root.hasSwitches) switchBar.forceActiveFocus()
                else event.accepted = false
            }

            delegate: MediaCard {
                width: root.cardWidth + root.rankSpace
                height: root.cardHeight
                landscape: root.landscape
                rank: root.ranked ? index + 1 : 0
                passed: index < listView.currentIndex
                progress: modelData.progress || 0     // 0 = no bar
                title: modelData.title
                subtitle: root.subtitleFor(modelData)
                posterPath: modelData.poster || ""
                backdropPath: Theme.backdropOf(modelData)
                content_id: modelData.content_id
                ratings: modelData.ratings || ({})   // {} if an item has none

                // Latest state wins: what you just toggled, else what the page loaded
                readonly property var st: root.userState[modelData.content_id] || modelData
                favorite: !!st.favorite
                watchlist: !!st.watchlist
                rating: st.rating || st.my_rating || 0
                onMenuRequested: root.menuRequested(modelData)

                onClicked: root.showDetails(modelData)

                // resume_id points at the episode in progress (or the next one) for TV
                onPlayClicked: root.playMovie(modelData.resume_id || modelData.content_id, modelData)
            }
        }

        // A Top 10 list that couldn't load (no cache, API down) still keeps its slot
        Text {
            visible: listView.count === 0
            anchors.left: parent.left
            anchors.leftMargin: root.edge
            anchors.verticalCenter: parent.verticalCenter
            text: root.emptyText
            color: Theme.textFaint
            font.pixelSize: Math.round(root.titleSize * 0.8)
        }
        }
    }

    // Leaving the row always resets it to the cards, so coming back lands on a card
        onActiveFocusChanged: {
        if (activeFocus) seenTimer.restart()
        else { seenTimer.stop(); listView.focus = true }
    }
    // Moving along the row brings new cards in: report again after 1 s of rest
    Connections {
        target: listView
        function onCurrentIndexChanged() { if (root.activeFocus) seenTimer.restart() }
    }
}
