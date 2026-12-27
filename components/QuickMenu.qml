
import QtQuick
import QtQuick.Controls
import "Theme.js" as Theme
import "../icons"

// Quick menu for a card (option C): hold OK, or press Menu, on any card.
// Play / favorite / watchlist / rate / details without opening the title.
// Main.qml owns one instance and calls openFor(item, state).
//   item:  the card's data (content_id, title, year, genres, resume_id, ...)
//   state: Main.userState[content_id] if there is one, so it shows the latest values
Popup {
    id: root

    property var item: ({})
    property bool fav: false
    property bool wl: false
    property int rating: 0
    property bool picking: false          // the Rate row shows the 1-10 picker

    signal play(var item)
    signal favoriteToggled(string id, bool on)
    signal watchlistToggled(string id, bool on)
    signal rated(string id, int rating)
    signal details(var item)

    function openFor(data, state) {
        item = data || ({})
        const s = state || item
        fav = !!s.favorite
        wl = !!s.watchlist
        rating = s.rating || 0
        picking = false
        list.currentIndex = 0
        open()
    }

    // The rows are fixed; labels and icons follow the state, so toggling
    // doesn't rebuild the list or move the focus
    function label(key) {
        switch (key) {
        case "play":    return root.item.resume_id ? "Resume" : "Play"
        case "fav":     return root.fav ? "Remove from favorites" : "Add to favorites"
        case "wl":      return root.wl ? "Remove from watchlist" : "Add to watchlist"
        case "rate":    return root.rating > 0 ? "Change rating" : "Rate"
        case "details": return "Details"
        }
        return ""
    }
    // Text icons for the rows that don't have a drawn icon
    function glyph(key) {
        switch (key) {
        case "play":    return "▶"
        case "details": return "≡"
        }
        return ""
    }
    function isOn(key) {
        return (key === "fav" && root.fav) || (key === "wl" && root.wl) || (key === "rate" && root.rating > 0)
    }

    function activate(key) {
        const id = root.item.content_id
        switch (key) {
        case "play":
            root.close()
            root.play(root.item)
            break
        case "fav":
            root.fav = !root.fav
            root.favoriteToggled(id, root.fav)
            break
        case "wl":
            root.wl = !root.wl
            root.watchlistToggled(id, root.wl)
            break
        case "rate":
            root.picking = true
            if (list.currentItem) list.currentItem.startPicker()
            break
        case "details":
            root.close()
            root.details(root.item)
            break
        }
    }

    parent: Overlay.overlay
    anchors.centerIn: parent
    width: 480
    modal: true
    focus: true
    padding: 24
    closePolicy: Popup.CloseOnEscape

    Overlay.modal: Rectangle { color: "#8C07080A" }
    background: Rectangle { color: "#16181D"; radius: 18; border.color: "#2C2F37"; border.width: 1 }

    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 140 } }
    exit:  Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 } }

    onOpened: list.forceActiveFocus(Qt.TabFocusReason)

    contentItem: Column {
        spacing: 4

        Text {
            width: parent.width
            text: root.item.title || ""
            color: Theme.textStrong
            font.pixelSize: 24
            font.weight: Font.Bold
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            text: [root.item.year > 0 ? root.item.year : null, root.item.genres ? String(root.item.genres) : null]
                  .filter(x => x).join("  ·  ")
            color: Theme.textFaint
            font.pixelSize: 15
            elide: Text.ElideRight
            bottomPadding: 12
        }

        ListView {
            id: list
            width: parent.width
            height: contentHeight
            interactive: false
            keyNavigationEnabled: true
            spacing: 4
            model: ["play", "fav", "wl", "rate", "details"]

            Keys.onReturnPressed: if (currentItem) root.activate(currentItem.key)
            Keys.onEnterPressed:  if (currentItem) root.activate(currentItem.key)
            Keys.onBackPressed:   root.close()

            delegate: Rectangle {
                id: row
                required property string modelData
                required property int index
                readonly property string key: modelData
                readonly property bool current: ListView.isCurrentItem && list.activeFocus
                readonly property bool showPicker: key === "rate" && root.picking
                // Outline / text colour: dark on the white highlight, else normal
                readonly property color inkColor: current ? Theme.bg : Theme.text

                function startPicker() { picker.start(root.rating) }

                width: list.width
                height: showPicker ? 64 : 52
                radius: 10
                color: current ? Theme.textStrong : "transparent"

                Row {
                    visible: !row.showPicker
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14

                    // Icon slot: drawn icon for fav / wl / rate, text for play / details
                    Item {
                        width: 24
                        height: 24
                        anchors.verticalCenter: parent.verticalCenter

                        HeartIcon {
                            visible: row.key === "fav"
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            filled: root.fav
                            fillColor: "#e63946"
                            strokeColor: row.inkColor
                        }
                        WatchlistIcon {
                            visible: row.key === "wl"
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            checked: root.wl
                            fillColor: Theme.accent
                            strokeColor: row.inkColor
                            markColor: Theme.bg
                        }
                        StarIcon {
                            visible: row.key === "rate"
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            filled: root.rating > 0
                            fillColor: Theme.accent
                            strokeColor: row.inkColor
                            strokeWidth: 1.5
                        }
                        Text {
                            visible: row.key === "play" || row.key === "details"
                            anchors.centerIn: parent
                            text: root.glyph(row.key)
                            font.pixelSize: 20
                            color: row.inkColor
                        }
                    }
                    Text {
                        text: root.label(row.key)
                        font.pixelSize: 19
                        color: row.inkColor
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                // Star + number on the right of the Rate row
                Row {
                    visible: row.key === "rate" && root.rating > 0 && !row.showPicker
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    StarIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14
                        height: 14
                        filled: true
                        fillColor: row.current ? "#555555" : Theme.accent
                        strokeColor: row.current ? "#555555" : Theme.accent
                        strokeWidth: 1
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.rating
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        color: row.current ? "#555555" : Theme.accent
                    }
                }

                RatingPicker {
                    id: picker
                    visible: row.showPicker
                    size: 34
                    anchors.centerIn: parent
                    onAccepted: v => {
                        root.rating = v
                        root.picking = false
                        root.rated(root.item.content_id, v)
                        list.forceActiveFocus(Qt.TabFocusReason)
                    }
                    onCanceled: {
                        root.picking = false
                        list.forceActiveFocus(Qt.TabFocusReason)
                    }
                }
            }
        }
    }
}

