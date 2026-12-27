import QtQuick
import "../Theme.js" as Theme

// Settings > Rows: a shortcut into the row manager you already have ("Edit rows" in the top bar).
// OK on a card emits rowsRequested(page): 0 Home, 1 TV Shows, 2 Movies, -1 every row.
FocusScope {
    id: pane
    signal exitUp()
    signal rowsRequested(int page)

    property int current: 0
    readonly property var cards: [
        { page: 0,  name: "Home",      sub: "Rows on the Home page" },
        { page: 1,  name: "TV Shows",  sub: "Rows on the TV Shows page" },
        { page: 2,  name: "Movies",    sub: "Rows on the Movies page" },
        { page: -1, name: "All rows",  sub: "Every row, on every page" }
    ]

    Keys.onLeftPressed: current = Math.max(0, current - 1)
    Keys.onRightPressed: current = Math.min(cards.length - 1, current + 1)
    Keys.onUpPressed: exitUp()
    Keys.onReturnPressed: rowsRequested(cards[current].page)
    Keys.onEnterPressed: rowsRequested(cards[current].page)

    Row {
        spacing: 40
        Repeater {
            model: pane.cards
            Rectangle {
                required property var modelData
                required property int index
                readonly property bool sel: pane.activeFocus && pane.current === index
                width: 400; height: 225; radius: 14
                color: Theme.surface
                border.color: sel ? Theme.textStrong : "#2A2F36"
                border.width: sel ? 4 : 2
                // three little rows of cards, like the page
                Column {
                    x: 28; y: 30; spacing: 14
                    Repeater {
                        model: 3
                        Row {
                            spacing: 8
                            Repeater { model: 5; Rectangle { width: 48; height: 28; radius: 4; color: "#2A2D35" } }
                        }
                    }
                }
                Text { x: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 22
                       text: parent.modelData.name; color: Theme.textStrong; font.pixelSize: 28; font.weight: Font.Bold }
                Text { x: 28; anchors.top: parent.bottom; anchors.topMargin: 16
                       text: parent.modelData.sub; color: Theme.textDim; font.pixelSize: 18 }
                MouseArea { anchors.fill: parent; onClicked: { pane.current = parent.index; pane.rowsRequested(parent.modelData.page) } }
            }
        }
    }
    Text {
        y: 300
        text: "Add, hide, rename and reorder rows. Same as \u201CEdit rows\u201D in the top bar."
        color: Theme.textFaint; font.pixelSize: 20
    }
}
