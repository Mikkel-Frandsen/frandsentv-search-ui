import QtQuick
import "../Theme.js" as Theme

// The results as rows of cards.
//   grouped: one titled row per kind that scrolls sideways, so both kinds are
//            on screen at once (the All filter)
//   else:    one grid, cut into rows of `columns` cards
//
// Left/Right moves along a row, Up/Down to the nearest card in the next row.
// Up from the first row emits exitUp(). The item can hold focus while it is
// empty: when results arrive, the first card gets it.
FocusScope {
    id: root

    property var results: []
    property bool grouped: false
    property real u: 1                       // page scale, see SearchPage
    property int margin: 64                  // left/right page margin

    signal chosen(string kind, string type, string id)
    signal exitUp()
    signal exitDown()                        // Down on the last row

    readonly property int gap: Math.max(14, Math.round(32 * u))
    readonly property int columns: Math.max(2, Math.floor((width - 2 * margin + gap) / (Math.max(130, 236 * u) + gap)))
    readonly property int cardWidth: Math.floor((width - 2 * margin - (columns - 1) * gap) / columns)
    readonly property real textPx: Math.max(14, 23 * u)
    readonly property real titlePx: Math.max(17, 30 * u)

    property var rows: []                    // [{ title, items }]
    readonly property int count: results.length

    property string shownJson: "[]"
    onResultsChanged: {
        // The same results again ("batma" -> "batman"): leave every card alone
        const json = JSON.stringify(results)
        if (json === shownJson) return
        const wasEmpty = shownJson === "[]"
        shownJson = json
        rebuild(activeFocus)                 // keep your place only if you are in it
        if (wasEmpty && results.length > 0) appear.restart()
    }
    // The first results rise into place
    ParallelAnimation {
        id: appear
        NumberAnimation { target: list; property: "opacity"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }
        NumberAnimation { target: rise; property: "y"; from: Math.round(24 * root.u); to: 0; duration: 260; easing.type: Easing.OutCubic }
    }
    onGroupedChanged: rebuild(true)
    onColumnsChanged: rebuild(true)

    function rowsFor(list) {
        if (grouped) {
            return [
                { title: "Movies & TV", items: list.filter(r => r.kind === "media") },
                { title: "People",      items: list.filter(r => r.kind === "person") }
            ].filter(g => g.items.length > 0)
        }
        const out = []
        for (let i = 0; i < list.length; i += columns)
            out.push({ title: "", items: list.slice(i, i + columns) })
        return out
    }

    function rebuild(keepPlace) {
        const hadFocus = activeFocus
        const old = keepPlace ? currentKey() : ""
        rows = rowsFor(results)
        let r = rows.findIndex(x => x.items.some(i => i.key === old))
        const c = r < 0 ? 0 : rows[r].items.findIndex(i => i.key === old)
        r = Math.max(0, r)
        list.wantedX = -1
        if (rows.length > 0) {
            list.currentIndex = r
            list.currentItem.select(c)
            if (r === 0) list.positionViewAtBeginning()
        }
        if (hadFocus) list.forceActiveFocus()
    }
    // Coming up from below (the on-screen keyboard): to the card nearest to x, in the
    // last group, or in a grid in the lowest row that is mostly in view
    function enterFromBelow(x) {
        let r = rows.length - 1
        if (!grouped)
            while (r > 0) {
                const row = list.itemAtIndex(r)
                if (row && row.y + row.height * 0.5 <= list.contentY + list.height) break
                --r
            }
        list.currentIndex = Math.max(0, r)
        if (list.currentItem) list.currentItem.selectNear(x)
        list.wantedX = -1
        list.forceActiveFocus()
    }
    function currentKey() {
        const row = list.currentItem
        const item = row && row.items[row.currentIndex]
        return item ? item.key : ""
    }

    ListView {
        id: list
        transform: Translate { id: rise }
        focus: true
        anchors.fill: parent
        clip: true
        model: root.rows
        spacing: Math.round(18 * root.u)
        bottomMargin: Math.round(40 * root.u)
        cacheBuffer: Math.max(0, height)
        keyNavigationEnabled: false          // moveRow() keeps the column
        highlightMoveDuration: 260
        highlightRangeMode: ListView.ApplyRange
        preferredHighlightBegin: 0
        preferredHighlightEnd: height

        // The view changed height (keyboard, window): bring the whole focused row back in
        onHeightChanged: if (activeFocus) settle.restart()
        Timer {
            id: settle
            interval: 60
            onTriggered: {
                const row = list.currentItem
                if (!row) return
                const from = list.contentY
                list.positionViewAtIndex(list.currentIndex, ListView.Contain)
                const to = list.contentY
                if (to === from) return
                list.contentY = from
                settleMove.to = to
                settleMove.restart()
            }
        }
        NumberAnimation { id: settleMove; target: list; property: "contentY"; duration: 180; easing.type: Easing.OutCubic }

        property real wantedX: -1            // column to aim for over several Up/Down presses

        function moveRow(d) {
            const next = currentIndex + d
            if (next < 0) { root.exitUp(); return }
            if (next >= count) { root.exitDown(); return }
            const x = wantedX >= 0 ? wantedX : currentItem.centerX()
            currentIndex = next
            currentItem.selectNear(x)
            currentItem.forceActiveFocus()
            wantedX = x
        }
        Keys.onUpPressed: moveRow(-1)
        Keys.onDownPressed: moveRow(1)

        delegate: FocusScope {
            id: row
            required property var modelData
            required property int index
            readonly property var items: modelData.items
            readonly property bool people: items[0].kind === "person"
            property alias currentIndex: cards.currentIndex

            width: ListView.view.width
            height: heading.height + cards.pad + cards.height

            function select(i) {
                cards.currentIndex = i
                cards.positionViewAtIndex(i, ListView.Contain)
            }
            function centerX() { return cards.currentItem ? cards.currentItem.x + root.cardWidth / 2 - cards.contentX : 0 }
            function selectNear(x) {
                const step = root.cardWidth + cards.spacing
                const i = Math.round((x + cards.contentX - root.cardWidth / 2) / step)
                cards.currentIndex = Math.max(0, Math.min(items.length - 1, i))
            }

            Text {
                id: heading
                visible: text !== ""
                height: visible ? Math.round(root.titlePx * 1.7) : 0
                x: root.margin
                verticalAlignment: Text.AlignVCenter
                text: row.modelData.title
                color: row.activeFocus ? Theme.textStrong : Theme.textDim
                font.pixelSize: Math.round(root.titlePx)
                font.weight: Font.DemiBold
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }

            ListView {
                id: cards
                readonly property int pad: Theme.focusRing + 2      // room above for the focus ring
                focus: true
                anchors.top: heading.bottom
                anchors.topMargin: pad
                width: parent.width
                height: currentItem ? currentItem.implicitHeight : 0
                orientation: ListView.Horizontal
                spacing: root.gap
                leftMargin: root.margin
                rightMargin: root.margin
                model: row.items
                keyNavigationEnabled: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentWidth > width - 2 * root.margin
                cacheBuffer: Math.max(0, width)
                highlightMoveDuration: 260
                highlightRangeMode: ListView.ApplyRange
                preferredHighlightBegin: root.margin
                preferredHighlightEnd: width - root.margin
                onCurrentIndexChanged: if (activeFocus) list.wantedX = -1

                delegate: Loader {
                    id: slot
                    required property var modelData
                    required property int index
                    width: root.cardWidth
                    z: activeFocus ? 1 : 0
                    sourceComponent: modelData.kind === "person" ? personCard : posterCard
                    onLoaded: item.focus = true

                    function choose() {
                        list.currentIndex = row.index
                        cards.currentIndex = index
                        root.chosen(modelData.kind, modelData.type, modelData.id)
                    }
                    Component {
                        id: posterCard
                        PosterCard { width: root.cardWidth; media: slot.modelData; textPx: root.textPx; onChosen: slot.choose() }
                    }
                    Component {
                        id: personCard
                        PersonCard { width: root.cardWidth; person: slot.modelData; textPx: root.textPx; onChosen: slot.choose() }
                    }
                }
            }
        }
    }
}
