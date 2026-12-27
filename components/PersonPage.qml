import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import "Theme.js" as Theme
import "../icons"
import FrandsenTV.Ui 1.0

// Full-screen person page, layout "A" (person-ideas/A1, A2).
//
//   person.show(p)   p = { id, name, imgPath, role? , character? }  (what CastRow emits)
//   mediaRequested(id)  -> Main.qml sends QueryGetPeopleMedia
//   setMedias(id, catalogs) <- ResponseGetPeopleMedia, one catalog per department:
//       [{ title: "Acting", movies: [...] }, { title: "Directing", movies: [...] }, ...]
//       each list already sorted by vote count (= "Popular") by the core.
//
// Top: round photo, role line, name.
// Chips: All / Movies / TV  |  one chip per department (with count)  |  Sort (with a chevron)
// Below: one poster grid with the result.
// Opens on the department you came from (character -> Acting, "Director" -> Directing, ...).
//
// Remote: Left/Right along the chips, OK picks (Sort opens its menu), Down into the grid,
// Up from the grid's top row back to the chips, OK on a poster opens it,
// Back closes the sort menu, else returns to Details.
Popup {
    id: root

    property var person: ({})

    // Settings > People
    readonly property int photoPx: Math.round(Ui.personPhotoSize)
    readonly property real chipK: Ui.personChipScale
    property var catalogs: []            // [{ title, movies }]
    property bool mediasLoaded: false

    // Filters
    property string typeFilter: "all"    // "all" | "movie" | "tv"
    property string dept: ""             // "Acting" | "Directing" | "Writing" | ...
    property string sortKey: "popular"   // "popular" | "rating" | "newest" | "oldest"

    signal mediaRequested(string personId)   // Main.qml: send QueryGetPeopleMedia
    signal titleRequested(var data)          // OK on a title
    signal backRequested()                   // Back / Esc

    readonly property var sortOptions: [
        { key: "popular", label: "Popular" },
        { key: "rating",  label: "Highest rated" },
        { key: "newest",  label: "Newest first" },
        { key: "oldest",  label: "Oldest first" }
    ]
    readonly property string sortLabel: (sortOptions.find(o => o.key === sortKey) || sortOptions[0]).label


    // ---- helpers ------------------------------------------------------------------

    // Department the person was clicked in on Details
    function entryDept(p) {
        if (!p) return ""
        if (p.character) return "Acting"
        const r = String(p.role || "").toLowerCase()
        if (r.indexOf("direct") >= 0) return "Directing"
        if (r.indexOf("creat") >= 0 || r.indexOf("writ") >= 0 || r.indexOf("screenplay") >= 0) return "Writing"
        return ""
    }
    function deptNoun(d) {
        return ({ Acting: "ACTOR", Directing: "DIRECTOR", Writing: "WRITER" })[d] || String(d).toUpperCase()
    }
    function isTv(m) { return String(m.content_id || "").startsWith("tv:") }
    function moviesOf(d) {
        const c = catalogs.find(x => x.title === d)
        return c ? Array.from(c.movies || []) : []
    }
    // Same average as the details page (0-100), or -1 when there is no score
    function score(m) {
        const r = m.ratings || {}
        const s = []
        if (r.imdb !== undefined)       s.push(r.imdb * 10)
        if (r.tomatoes !== undefined)   s.push(r.tomatoes)
        if (r.metacritic !== undefined) s.push(r.metacritic)
        if (r.letterboxd !== undefined) s.push(r.letterboxd * 10)
        return s.length ? s.reduce((a, b) => a + b, 0) / s.length : -1
    }

    // Departments that have titles, the entry department first
    readonly property var depts: {
        const list = catalogs.filter(c => (c.movies || []).length > 0).map(c => c.title)
        const first = entryDept(person)
        return list.sort((a, b) => (b === first) - (a === first))
    }

    // What the grid shows
    readonly property var shown: {
        let list = moviesOf(dept)
        if (typeFilter === "movie") list = list.filter(m => !isTv(m))
        else if (typeFilter === "tv") list = list.filter(m => isTv(m))
        if (sortKey === "rating") list.sort((a, b) => score(b) - score(a))
        else if (sortKey === "newest") list.sort((a, b) => (b.year || 0) - (a.year || 0))
        else if (sortKey === "oldest") list.sort((a, b) => (a.year || 9999) - (b.year || 9999))
        return list                                         // "popular": the core's order
    }

    function countFor(type) {
        const all = moviesOf(dept)
        if (type === "movie") return all.filter(m => !isTv(m)).length
        if (type === "tv") return all.filter(m => isTv(m)).length
        return all.length
    }

    // ---- open / data --------------------------------------------------------------

    function show(p) {
        person = p || ({})
        catalogs = []
        mediasLoaded = false
        typeFilter = "all"
        sortKey = "popular"
        dept = entryDept(person)
        sortMenu.visible = false
        chipRow.current = 0
        open()
        if (person.id) mediaRequested(String(person.id))
    }

    function saveState() {
        return { person: person, catalogs: catalogs, mediasLoaded: mediasLoaded,
                 typeFilter: typeFilter, dept: dept, sortKey: sortKey,
                 chip: chipRow.current, gridIndex: grid.currentIndex }
    }
    // Back from a title opened here: the page exactly as it was, no new request
    function restore(s) {
        person = s.person; catalogs = s.catalogs; mediasLoaded = s.mediasLoaded
        typeFilter = s.typeFilter; dept = s.dept; sortKey = s.sortKey
        sortMenu.visible = false
        chipRow.current = s.chip
        open()
        Qt.callLater(() => {
            if (grid.count === 0) { chipRow.forceActiveFocus(Qt.TabFocusReason); return }
            grid.currentIndex = Math.min(s.gridIndex, grid.count - 1)
            grid.positionViewAtIndex(grid.currentIndex, GridView.Contain)
            grid.forceActiveFocus(Qt.TabFocusReason)
        })
    }
    // Called from Main.qml when ResponseGetPeopleMedia arrives
    function setMedias(id, list) {
        if (!visible || String(id) !== String(person.id))   // closed, or a late answer for someone else
            return
        catalogs = Array.from(list || []).map(c => ({
            title: c.title,
            movies: Array.from(c.movies || []).filter(m => m && m.content_id)
        }))
        mediasLoaded = true
        if (depts.indexOf(dept) < 0) dept = depts.length ? depts[0] : ""
        Qt.callLater(() => { if (grid.count > 0) grid.forceActiveFocus(Qt.TabFocusReason) })
    }

    // ---- popup ----------------------------------------------------------------------

    parent: Overlay.overlay
    x: 0
    y: 0
    width: parent ? parent.width : 1280
    height: parent ? parent.height : 720
    modal: true
    focus: true
    padding: 0
    closePolicy: Popup.NoAutoClose          // Back is handled below, so Main.qml decides where focus goes

    Overlay.modal: Rectangle { color: Theme.bg }

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120 }
    }

    background: Rectangle { color: Theme.bg }

    contentItem: FocusScope {
        id: page
        focus: true

        // Key_Back from CEC, Esc from FLIRC / air-mice / keyboard
        function back() {
            if (sortMenu.visible) { sortMenu.visible = false; chipRow.forceActiveFocus(Qt.TabFocusReason) }
            else root.backRequested()
        }
        Keys.onBackPressed: back()
        Keys.onEscapePressed: back()

        // soft glow behind the header
        Rectangle {
            x: parent.width * 0.55
            y: -parent.height * 0.3
            width: parent.width * 0.6
            height: width
            radius: width / 2
            opacity: 0.16
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.accent }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // ---- header ---------------------------------------------------------------
        Item {
            id: header
            x: 96
            y: Math.round(parent.height * 0.065)
            width: parent.width - 2 * x
            height: Math.max(root.photoPx, infoCol.implicitHeight)

            Rectangle {
                id: photoBox
                anchors.verticalCenter: parent.verticalCenter
                width: root.photoPx; height: width; radius: width / 2
                color: Theme.surfaceHi
                Text {
                    anchors.centerIn: parent
                    visible: face.status !== Image.Ready
                    text: (root.person.name || "").split(" ").filter(w => w).slice(0, 2)
                        .map(w => w[0]).join("").toUpperCase()
                    color: Theme.textDim
                    font.pixelSize: Math.round(root.photoPx / 3)
                    font.weight: Font.Bold
                }
            }
            Image {
                id: face
                width: root.photoPx; height: width
                source: root.person.imgPath ? Theme.img(root.person.imgPath, root.photoPx > 160 ? "h632" : "w185") : ""
                sourceSize.width: root.photoPx * 2
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }
            Rectangle { id: faceMask; width: root.photoPx; height: width; radius: width / 2; visible: false; layer.enabled: true }
            MultiEffect {
                anchors.fill: photoBox
                source: face
                maskEnabled: true
                maskSource: faceMask
                visible: face.status === Image.Ready
            }

            Column {
                id: infoCol
                anchors.left: photoBox.right
                anchors.leftMargin: 36
                anchors.right: parent.right
                anchors.verticalCenter: photoBox.verticalCenter
                spacing: 4
                Text {
                    // e.g. "DIRECTOR · ACTOR"; before the reply: just the role you came from
                    text: (root.depts.length ? root.depts : [root.entryDept(root.person)].filter(d => d))
                        .map(d => root.deptNoun(d)).join("  ·  ")
                    visible: text.length > 0
                    color: Theme.accent
                    font.pixelSize: Math.round(Ui.personRoleSize)       // Settings > People > Role size
                    font.weight: Font.DemiBold
                    font.letterSpacing: 3
                }
                Text {
                    width: parent.width
                    text: root.person.name || ""
                    color: Theme.textStrong
                    font.pixelSize: Math.round(Ui.personNameSize)       // Settings > People > Name size
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }
            }
        }

        // ---- chips -------------------------------------------------------------------
        // One focusable row: Left/Right walks every chip (separators are skipped).
        FocusScope {
            id: chipRow
            x: 96
            anchors.top: header.bottom
            anchors.topMargin: 52
            width: chipFlow.width
            height: Math.round(46 * root.chipK)

            property int current: 0
            readonly property var chips: {
                const c = []
                for (const t of [{ k: "all", l: "All" }, { k: "movie", l: "Movies" }, { k: "tv", l: "TV" }])
                    c.push({ kind: "type", key: t.k, label: t.l, count: root.countFor(t.k) })
                if (root.depts.length > 1) {
                    c.push({ kind: "sep" })
                    for (const d of root.depts)
                        c.push({ kind: "dept", key: d, label: d, count: root.moviesOf(d).length })
                }
                c.push({ kind: "sep" })
                c.push({ kind: "sort", key: "sort", label: "Sort: " + root.sortLabel })
                return c
            }
            function step(dir) {
                let i = current
                do { i += dir } while (i >= 0 && i < chips.length && chips[i].kind === "sep")
                if (i >= 0 && i < chips.length) current = i
            }
            function activate() {
                const c = chips[current]
                if (!c) return
                if (c.kind === "type") root.typeFilter = c.key
                else if (c.kind === "dept") { root.dept = c.key; root.typeFilter = "all" }
                else if (c.kind === "sort") sortMenu.open()
            }
            Keys.onLeftPressed: step(-1)
            Keys.onRightPressed: step(1)
            Keys.onReturnPressed: activate()
            Keys.onEnterPressed: activate()
            Keys.onDownPressed: if (grid.count > 0) grid.forceActiveFocus(Qt.TabFocusReason)

            Row {
                id: chipFlow
                spacing: 6
                Repeater {
                    id: chipRepeater
                    model: chipRow.chips
                    delegate: Item {
                        id: chip
                        required property var modelData
                        required property int index
                        readonly property bool isSep: modelData.kind === "sep"
                        readonly property bool focused: chipRow.activeFocus && index === chipRow.current
                        readonly property bool selected:
                            (modelData.kind === "type" && modelData.key === root.typeFilter)
                            || (modelData.kind === "dept" && modelData.key === root.dept)
                        width: isSep ? 30 : chipLabel.implicitWidth + Math.round(36 * root.chipK)
                        height: Math.round(46 * root.chipK)

                        // separator
                        Rectangle {
                            visible: chip.isSep
                            anchors.centerIn: parent
                            width: 2; height: Math.round(28 * root.chipK)
                            color: "#2EFFFFFF"
                        }
                        // pill: white when focused, grey for the Sort chip
                        Rectangle {
                            visible: !chip.isSep
                            anchors.fill: parent
                            radius: height / 2
                            color: chip.focused ? Theme.textStrong
                                : chip.modelData.kind === "sort" ? "#1FFFFFFF" : "transparent"
                        }
                        Row {
                            id: chipLabel
                            visible: !chip.isSep
                            anchors.centerIn: parent
                            spacing: 8
                            Text {
                                id: chipText
                                text: chip.modelData.label || ""
                                color: chip.focused ? Theme.bg
                                    : (chip.selected || chip.modelData.kind === "sort") ? Theme.textStrong : Theme.textDim
                                font.pixelSize: Math.round(19 * root.chipK)
                                font.weight: chip.selected ? Font.DemiBold : Font.Normal
                            }
                            Text {
                                visible: chip.modelData.count !== undefined
                                anchors.baseline: chipText.baseline
                                text: chip.modelData.count !== undefined ? chip.modelData.count : ""
                                color: chip.focused ? Theme.bg : Theme.textFaint
                                font.pixelSize: Math.round(16 * root.chipK)
                            }
                            ChevronDownIcon {
                                visible: chip.modelData.kind === "sort"
                                anchors.verticalCenter: chipText.verticalCenter
                                width: Math.round(18 * root.chipK); height: width
                                color: chip.focused ? Theme.bg : Theme.textStrong
                            }
                        }
                        // selected (not focused): accent underline
                        Rectangle {
                            visible: chip.selected && !chip.focused
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: -3
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: chipLabel.implicitWidth
                            height: 3
                            radius: 1.5
                            color: Theme.accent
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !chip.isSep
                            onClicked: { chipRow.current = chip.index; chipRow.activate() }
                        }
                    }
                }
            }
        }

        // ---- grid --------------------------------------------------------------------
        Text {
            visible: grid.count === 0
            x: 96
            anchors.top: chipRow.bottom
            anchors.topMargin: 60
            text: !root.mediasLoaded ? "Loading…"
                : root.depts.length === 0 ? "No titles found."
                : "Nothing here with this filter."
            color: Theme.textDim
            font.pixelSize: 18
        }

        // Each cell holds its poster plus `pad` of room on every side for the ring,
        // so a row scrolled to the top edge never cuts the ring off.
        GridView {
            id: grid
            readonly property int cols: Math.max(1, Math.round(Ui.personColumns))   // Settings > People > Posters per row
            readonly property int ring: 4
            readonly property int pad: ring + 3                 // room for the ring, inside each cell
            readonly property int gap: 20                       // space between posters
            readonly property int posterW: Math.floor((parent.width - 2 * 96 - (cols - 1) * gap) / cols)
            readonly property int posterH: Math.round(posterW * 1.5)
            x: 96 - pad
            anchors.top: chipRow.bottom
            anchors.topMargin: 40 - pad
            anchors.bottom: parent.bottom
            width: cols * cellWidth
            cellWidth: posterW + gap
            cellHeight: pad + posterH + 44 + Math.round(Ui.personCardTitleSize * 2)
            clip: true
            model: root.shown
            keyNavigationEnabled: true
            highlightMoveDuration: 160
            preferredHighlightBegin: 0
            preferredHighlightEnd: cellHeight
            highlightRangeMode: GridView.ApplyRange

            // New filter or sort: back to the first title
            onModelChanged: currentIndex = 0

            Keys.onUpPressed: {
                if (currentIndex < cols) chipRow.forceActiveFocus(Qt.TabFocusReason)
                else moveCurrentIndexUp()
            }
            Keys.onReturnPressed: if (currentItem) root.titleRequested(currentItem.media)
            Keys.onEnterPressed: if (currentItem) root.titleRequested(currentItem.media)

            delegate: Item {
                id: card
                required property var modelData
                required property int index
                readonly property var media: modelData
                readonly property bool focused: GridView.isCurrentItem && grid.activeFocus
                readonly property real sc: root.score(modelData)
                width: grid.cellWidth
                height: grid.cellHeight

                // focus ring (no scaling), in the cell's top-left corner
                Rectangle {
                    x: 0; y: 0
                    width: grid.posterW + 2 * grid.pad
                    height: grid.posterH + 2 * grid.pad
                    radius: 8 + grid.pad
                    color: "transparent"
                    border.color: Theme.textStrong
                    border.width: grid.ring
                    visible: card.focused
                }
                Rectangle {
                    id: posterFrame
                    x: grid.pad; y: grid.pad
                    width: grid.posterW
                    height: grid.posterH
                    radius: 8
                    color: Theme.surface
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: Theme.img(card.modelData.poster, "w342")
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 342
                    }
                    // TV badge
                    Rectangle {
                        visible: root.isTv(card.modelData)
                        x: 8; y: 8
                        width: tvLabel.implicitWidth + 12
                        height: 20
                        radius: 4
                        color: "#A6000000"
                        Text { id: tvLabel; anchors.centerIn: parent; text: "TV"; color: Theme.textStrong; font.pixelSize: 11; font.bold: true }
                    }
                }
                Text {
                    id: cardTitle
                    x: grid.pad
                    anchors.top: posterFrame.bottom
                    anchors.topMargin: 10
                    width: grid.posterW
                    text: card.modelData.title || ""
                    color: card.focused ? Theme.textStrong : Theme.text
                    font.pixelSize: Math.round(Ui.personCardTitleSize)  // Settings > People > Poster title size
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                // year · drawn star + score
                Row {
                    x: grid.pad
                    anchors.top: cardTitle.bottom
                    anchors.topMargin: 2
                    spacing: 6
                    Text {
                        id: yearText
                        visible: card.modelData.year > 0
                        text: card.modelData.year > 0 ? card.modelData.year : ""
                        color: Theme.textDim
                        font.pixelSize: Math.round(Ui.personCardTitleSize * 15 / 17)
                    }
                    Rectangle {
                        visible: yearText.visible && card.sc >= 0
                        anchors.verticalCenter: yearText.verticalCenter
                        width: 3; height: 3; radius: 1.5
                        color: Theme.textDim
                    }
                    StarIcon {
                        visible: card.sc >= 0
                        anchors.verticalCenter: yearText.verticalCenter
                        width: 13; height: 13
                        filled: true
                        fillColor: Theme.accent
                        strokeColor: Theme.accent
                        strokeWidth: 1
                    }
                    Text {
                        visible: card.sc >= 0
                        text: card.sc >= 0 ? (card.sc / 10).toFixed(1) : ""
                        color: Theme.textDim
                        font.pixelSize: Math.round(Ui.personCardTitleSize * 15 / 17)
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: { grid.currentIndex = card.index; root.titleRequested(card.modelData) }
                }
            }
        }

        // ---- sort menu ------------------------------------------------------------------
        // Opens under the Sort chip. Up/Down picks, OK applies, Back closes.
        Rectangle {
            id: sortMenu
            visible: false
            z: 5
            width: 360
            height: sortList.contentHeight + 20
            radius: 16
            color: "#1E2027"
            border.color: "#14FFFFFF"

            function open() {
                const chipItem = chipRepeater.itemAt(chipRow.current)
                const p = chipItem ? chipItem.mapToItem(page, 0, chipItem.height)
                                   : Qt.point(chipRow.x, chipRow.y + chipRow.height)
                x = Math.min(p.x, page.width - width - 40)
                y = p.y + 12
                sortList.currentIndex = Math.max(0, root.sortOptions.findIndex(o => o.key === root.sortKey))
                visible = true
                sortList.forceActiveFocus(Qt.TabFocusReason)
            }

            ListView {
                id: sortList
                anchors.fill: parent
                anchors.margins: 10
                interactive: false
                model: root.sortOptions
                keyNavigationEnabled: true
                Keys.onReturnPressed: pick()
                Keys.onEnterPressed: pick()
                function pick() {
                    root.sortKey = root.sortOptions[currentIndex].key
                    sortMenu.visible = false
                    chipRow.forceActiveFocus(Qt.TabFocusReason)
                }
                delegate: Rectangle {
                    id: opt
                    required property var modelData
                    required property int index
                    readonly property bool focused: ListView.isCurrentItem && sortList.activeFocus
                    width: sortList.width
                    height: 56
                    radius: 12
                    color: focused ? Theme.textStrong : "transparent"
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: opt.modelData.label
                        color: opt.focused ? Theme.bg : Theme.text
                        font.pixelSize: 19
                        font.weight: opt.focused ? Font.DemiBold : Font.Normal
                    }
                    CheckIcon {
                        width: 20; height: 20
                        color: Theme.accent
                        anchors.right: parent.right
                        anchors.rightMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        visible: opt.modelData.key === root.sortKey
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: { sortList.currentIndex = opt.index; sortList.pick() }
                    }
                }
            }
        }
    }
}
