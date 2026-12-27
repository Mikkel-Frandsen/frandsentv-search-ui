

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Theme.js" as Theme

// Popup for creating or editing a category row (CategoryView).
// Remote friendly: Up/Down moves between fields, Left/Right changes a value,
// Enter toggles / activates, Back/Escape cancels.
Popup {
    id: root

    signal saved(var category)
    signal deleteRequested(string id)

    // "" while creating a new row, otherwise the id of the row being edited
    property string editingId: ""
    property bool confirmDelete: false

    // Which pages the row shows on (Protocol::Page values, same as Main.qml tabs)
    readonly property var pageOptions: [
        { value: 0, label: "Home" },
        { value: 1, label: "TV Shows" },
        { value: 2, label: "Movies" }
    ]
    property var pages: []               // selected page numbers while editing
    property var originalPages: ({})     // the edited row's {page: order} map, to keep its order

    // Saved rows (set from Main.qml) so a newly added page can go to the end
    property var categories: []

    // "pages" is sent as {"<page>": order}. Accepts an old [page, ...] array too.
    function pageMap(cat) {
        const p = cat.pages
        if (!p) return {}
        if (Array.isArray(p)) { const m = {}; p.forEach(x => m[String(x)] = 0); return m }
        return p
    }
    function nextOrder(page) {
        let max = -1
        for (const c of categories) {
            if (c.id === editingId) continue
            const v = pageMap(c)[String(page)]
            if (v !== undefined) max = Math.max(max, Number(v))
        }
        return max + 1
    }
    function buildPages() {
        const m = {}
        for (const p of pages) {
            const key = String(p)
            m[key] = originalPages[key] !== undefined ? Number(originalPages[key]) : nextOrder(p)
        }
        return m
    }
    function togglePage(p) {
        const copy = pages.slice()
        const i = copy.indexOf(p)
        if (i === -1) copy.push(p); else copy.splice(i, 1)
        copy.sort()
        pages = copy
    }

    // Field values (names match the CategoryView struct)
    property string mediaType: "movie"
    property bool matchAllGenres: false
    property string sortBy: "popularity.desc"
    property int minReleaseYear: 1900
    property int maxReleaseYear: new Date().getFullYear()
    property int minVoteCount: 0
    property bool enabled_: true
    property var genres: []          // selected genre names
    property var excludeGenres: []   // genre names the row must NOT have
    property var watchProviders: []  // TMDB provider ids; [] = any (no provider filter)
    property string watchRegion: "DK"
    property string rowTitle: ""

    // Daily/filler TV that floods "popular". New TV rows exclude these by default.
    readonly property var defaultTvExcludes: ["News", "Reality", "Soap", "Talk"]

    // Streaming services for the "On" filter (subscription only).
    // Ids are TMDB's; check/add with:
    //   curl -H "Authorization: Bearer $TMDB" \
    //     "https://api.themoviedb.org/3/watch/providers/tv?watch_region=DK" | jq '.results[] | {provider_id, provider_name}'
    // (TV 2 Play, DR TV etc. can be added the same way.)
    readonly property var providerList: [
        { value: 8,    label: "Netflix" },
        { value: 1899, label: "HBO Max" },
        { value: 337,  label: "Disney+" },
        { value: 119,  label: "Prime Video" },
        { value: 350,  label: "Apple TV+" },
        { value: 76,   label: "Viaplay" },
        { value: 1773, label: "SkyShowtime" }
    ]
    function toggleProvider(id) { watchProviders = toggleIn(watchProviders, id) }

    // TMDB genre names. TODO: keep in sync with libs/domain/Genres.h
    readonly property var movieGenres: ["Action", "Adventure", "Animation", "Comedy", "Crime",
        "Documentary", "Drama", "Family", "Fantasy", "History", "Horror", "Music", "Mystery",
        "Romance", "Science Fiction", "TV Movie", "Thriller", "War", "Western"]
    readonly property var tvGenres: ["Action & Adventure", "Animation", "Comedy", "Crime",
        "Documentary", "Drama", "Family", "Kids", "Mystery", "News", "Reality",
        "Sci-Fi & Fantasy", "Soap", "Talk", "War & Politics", "Western"]
    readonly property var availableGenres: mediaType === "tv" ? tvGenres : movieGenres
    readonly property var genreOptions: availableGenres.map(g => ({ value: g, label: g }))

    // Drop selected genres that don't exist for the new media type
    onMediaTypeChanged: {
        const list = mediaType === "tv" ? tvGenres : movieGenres
        genres = genres.filter(g => list.indexOf(g) !== -1)
        excludeGenres = excludeGenres.filter(g => list.indexOf(g) !== -1)
        // A new row switched to TV gets the filler genres excluded
        if (editingId === "" && mediaType === "tv" && excludeGenres.length === 0)
            excludeGenres = defaultTvExcludes.filter(g => genres.indexOf(g) === -1)
    }

    // A genre is either wanted, excluded or neither; picking one side clears the other
    function toggleIn(list, name) {
        const i = list.indexOf(name)
        const copy = list.slice()
        if (i === -1) copy.push(name); else copy.splice(i, 1)
        return copy
    }
    function toggleGenre(name) {
        genres = toggleIn(genres, name)
        excludeGenres = excludeGenres.filter(g => g !== name || genres.indexOf(name) === -1)
    }
    function toggleExclude(name) {
        excludeGenres = toggleIn(excludeGenres, name)
        genres = genres.filter(g => g !== name || excludeGenres.indexOf(name) === -1)
    }

    // ---- Language / country: fixed lists, picked with Left/Right ----------
    // Edit these to the ones you want. "" = any. Codes are what TMDB expects:
    // ISO 639-1 for the original language, ISO 3166-1 for the origin country.
    readonly property var languageList: [
        { value: "",   label: "Any language" },
        { value: "da", label: "Danish" },
        { value: "en", label: "English" },
        { value: "sv", label: "Swedish" },
        { value: "no", label: "Norwegian" },
        { value: "de", label: "German" },
        { value: "fr", label: "French" },
        { value: "es", label: "Spanish" },
        { value: "ko", label: "Korean" },
        { value: "ja", label: "Japanese" }
    ]
    readonly property var countryList: [
        { value: "",   label: "Any country" },
        { value: "DK", label: "Denmark" },
        { value: "US", label: "United States" },
        { value: "GB", label: "United Kingdom" },
        { value: "AU", label: "Australia" },
        { value: "SE", label: "Sweden" },
        { value: "NO", label: "Norway" },
        { value: "DE", label: "Germany" },
        { value: "FR", label: "France" },
        { value: "ES", label: "Spain" },
        { value: "KR", label: "South Korea" },
        { value: "JP", label: "Japan" }
    ]
    property string originalLanguage: ""
    property string originCountry: ""

    // The list, plus a saved value that isn't in it (so editing an old row keeps it)
    function withCurrent(list, value) {
        if (!value || list.some(o => o.value === value)) return list
        return list.concat([{ value: value, label: value }])
    }
    // Next/previous entry, wrapping around
    function stepOption(list, value, delta) {
        const i = Math.max(0, list.findIndex(o => o.value === value))
        return list[(i + delta + list.length) % list.length].value
    }
    function labelOf(list, value) {
        const o = list.find(x => x.value === value)
        return o ? o.label : value
    }

    readonly property var sortOptions: [
        { value: "trending.week",              label: "Trending this week" },
        { value: "trending.day",               label: "Trending today" },
        { value: "popularity.desc",            label: "Most popular" },
        { value: "vote_average.desc",          label: "Highest rated" },
        { value: "primary_release_date.desc",  label: "Newest" },
        { value: "primary_release_date.asc",   label: "Oldest" },
        { value: "revenue.desc",               label: "Highest revenue" },
        { value: "title.asc",                  label: "Title A-Z" }
    ]

    // Open with defaults. mediaType and pages are preselected from the current tab.
    function openNew(defaultMediaType, currentPage) {
        editingId = ""
        confirmDelete = false
        pages = currentPage === undefined ? [0] : [currentPage]
        originalPages = ({})
        rowTitle = ""
        genres = []
        excludeGenres = []
        watchProviders = []
        watchRegion = "DK"
        originalLanguage = ""
        originCountry = ""
        mediaType = defaultMediaType || "movie"
        excludeGenres = mediaType === "tv" ? defaultTvExcludes.slice() : []
        matchAllGenres = false
        sortBy = "popularity.desc"
        minReleaseYear = 1900
        maxReleaseYear = new Date().getFullYear()
        minVoteCount = 0
        enabled_ = true
        flick.contentY = 0
        open()
        titleRow.forceActiveFocus()
    }

    // Open prefilled with an existing row (a CategoryView as JSON)
    function openEdit(cat) {
        openNew(cat.mediaType, 0)
        editingId = cat.id
        originalPages = pageMap(cat)
        pages = Object.keys(originalPages).map(Number).sort()
        rowTitle = cat.title || ""
        genres = (cat.genres || []).slice()
        excludeGenres = (cat.excludeGenres || []).slice()
        watchProviders = (cat.watchProviders || []).slice()
        watchRegion = cat.watchRegion || "DK"
        originalLanguage = cat.originalLanguage || ""
        originCountry = (cat.originCountry || "").toUpperCase()
        matchAllGenres = !!cat.matchAllGenres
        sortBy = cat.sortBy || "popularity.desc"
        if (cat.minReleaseYear > 0) minReleaseYear = cat.minReleaseYear
        if (cat.maxReleaseYear > 0) maxReleaseYear = cat.maxReleaseYear
        minVoteCount = cat.minVoteCount || 0
        enabled_ = cat.enabled !== false
    }

    function buildCategory() {
        return {
            id: editingId !== "" ? editingId
                : "cat_" + Date.now().toString(36) + "_" + Math.floor(Math.random() * 1e6).toString(36),
            pages: buildPages(),
            title: rowTitle.trim() || "New row",
            mediaType: mediaType,
            genres: genres.slice(),
            matchAllGenres: matchAllGenres,
            excludeGenres: excludeGenres.slice(),
            watchProviders: watchProviders.slice(),
            watchRegion: watchRegion,
            originalLanguage: originalLanguage,
            originCountry: originCountry,
            sortBy: sortBy,
            minReleaseYear: Math.min(minReleaseYear, maxReleaseYear),
            maxReleaseYear: Math.max(minReleaseYear, maxReleaseYear),
            minVoteCount: minVoteCount,
            enabled: enabled_
        }
    }

    function save() {
        root.saved(buildCategory())
        close()
    }

    // Focus order for Up/Down
    readonly property var rows: [titleRow, pagesRow, mediaTypeRow, genresRow, matchRow, excludeRow,
        providersRow, languageRow, countryRow, sortRow, minYearRow, maxYearRow, voteRow,
        enabledRow, buttonsRow]
    function moveFocus(delta) {
        for (let i = 0; i < rows.length; ++i) {
            if (rows[i].activeFocus) {
                const next = Math.max(0, Math.min(rows.length - 1, i + delta))
                rows[next].forceActiveFocus()
                Qt.callLater(root.ensureFocusedVisible)
                return
            }
        }
        rows[0].forceActiveFocus()
    }

    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape
    // Full screen, like the details page and Manage rows
    parent: Overlay.overlay
    x: 0
    y: 0
    width: parent ? parent.width : 1280
    height: parent ? parent.height : 720
    topPadding: 36
    bottomPadding: 28
    leftPadding: Math.max(64, (width - 1000) / 2)
    rightPadding: leftPadding

    Overlay.modal: Rectangle { color: Theme.bg }
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 } }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120 } }

    background: Rectangle { color: Theme.bg }

    // ---- Reusable row types -------------------------------------------------

    // A labelled row that highlights when it (or its control) has focus
    component FieldRow: FocusScope {
        id: fieldRow
        property string label: ""
        default property alias content: slot.data
        Layout.fillWidth: true
        implicitHeight: 42

        // The focused field gets a lighter band; its control shows the white cursor
        Rectangle {
            anchors.fill: parent
            radius: 10
            color: fieldRow.activeFocus ? "#262A33" : "transparent"
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        Text {
            id: labelText
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            width: 170
            text: fieldRow.label
            color: fieldRow.activeFocus ? Theme.textStrong : Theme.textDim
            font.pixelSize: 17
            font.weight: fieldRow.activeFocus ? Font.DemiBold : Font.Normal
        }
        Item {
            id: slot
            anchors.left: labelText.right
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.top: parent.top
            anchors.bottom: parent.bottom
        }
        MouseArea {
            anchors.fill: parent
            z: -1
            onClicked: fieldRow.forceActiveFocus()
        }
    }

    // Value that changes with Left/Right (or the arrows with a mouse)
    component StepperValue: Item {
        id: stepper
        property string text: ""
        signal decrease()
        signal increase()
        anchors.fill: parent
        focus: true
        Keys.onLeftPressed: stepper.decrease()
        Keys.onRightPressed: stepper.increase()

        RowLayout {
            anchors.fill: parent
            spacing: 8
            Text {
                text: "‹"; font.pixelSize: 26; color: stepper.activeFocus ? Theme.textStrong : Theme.textFaint
                MouseArea { anchors.fill: parent; onClicked: { stepper.forceActiveFocus(); stepper.decrease() } }
            }
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: stepper.text
                color: stepper.activeFocus ? Theme.textStrong : Theme.text
                font.pixelSize: 17
            }
            Text {
                text: "›"; font.pixelSize: 26; color: stepper.activeFocus ? Theme.textStrong : Theme.textFaint
                MouseArea { anchors.fill: parent; onClicked: { stepper.forceActiveFocus(); stepper.increase() } }
            }
        }
    }

    // On/off value: Enter, Space, Left or Right flips it
    component ToggleValue: Item {
        id: toggle
        property bool checked: false
        property string onText: "On"
        property string offText: "Off"
        signal toggled()
        anchors.fill: parent
        focus: true
        Keys.onReturnPressed: toggle.toggled()
        Keys.onEnterPressed: toggle.toggled()
        Keys.onSpacePressed: toggle.toggled()
        Keys.onLeftPressed: toggle.toggled()
        Keys.onRightPressed: toggle.toggled()

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(110, toggleText.implicitWidth + 32); height: 32; radius: 16
            color: toggle.activeFocus ? Theme.textStrong : toggle.checked ? "#1E3B30" : Theme.surfaceHi
            Text {
                id: toggleText
                anchors.centerIn: parent
                text: toggle.checked ? toggle.onText : toggle.offText
                color: toggle.activeFocus ? Theme.bg : toggle.checked ? "#5FD3A3" : Theme.text
                font.pixelSize: 15; font.weight: Font.DemiBold
            }
            MouseArea { anchors.fill: parent; onClicked: { toggle.forceActiveFocus(); toggle.toggled() } }
        }
    }

    // Scroll wheel of numbers (1900 1901 1902 ...). Left/Right steps; holding the
    // key down speeds up the longer it is held. Mouse wheel / drag also work.
    component NumberWheel: Item {
        id: wheel
        property int from: 1900
        property int to: 2030
        property int value: from            // bind this; the wheel never writes it
        property int holdCount: 0
        signal valueRequested(int newValue)
        function request(v) { valueRequested(Math.max(from, Math.min(to, v))) }
        anchors.fill: parent
        focus: true

        function stepFor(count) {
            if (count < 5)  return 1      // first ~half second: one at a time
            if (count < 15) return 2
            if (count < 30) return 5
            return 10
        }
        function move(dir, event) {
            holdCount = event.isAutoRepeat ? holdCount + 1 : 0
            request(value + dir * stepFor(holdCount))
        }
        Keys.onLeftPressed: event => move(-1, event)
        Keys.onRightPressed: event => move(1, event)
        Keys.onReleased: event => { if (!event.isAutoRepeat) holdCount = 0 }

        ListView {
            id: wheelList
            anchors.fill: parent
            orientation: ListView.Horizontal
            clip: true
            interactive: true
            model: wheel.to - wheel.from + 1
            currentIndex: wheel.value - wheel.from
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: width / 2 - 35
            preferredHighlightEnd: width / 2 + 35
            highlightMoveDuration: wheel.holdCount > 4 ? 40 : 120
            snapMode: ListView.SnapToItem
            onMovementEnded: wheel.request(wheel.from + currentIndex)
            Component.onCompleted: positionViewAtIndex(currentIndex, ListView.Center)

            highlight: Rectangle {
                width: 70; height: wheelList.height - 8
                y: 4; radius: height / 2
                color: wheel.activeFocus ? Theme.textStrong : Theme.surfaceHi
            }

            delegate: Item {
                required property int index
                readonly property int distance: Math.abs(index - wheelList.currentIndex)
                width: 70
                height: wheelList.height
                Text {
                    anchors.centerIn: parent
                    text: wheel.from + index
                    font.pixelSize: distance === 0 ? 18 : 15
                    font.bold: distance === 0
                    color: distance === 0 && wheel.activeFocus ? Theme.bg : Theme.text
                    opacity: distance === 0 ? 1 : Math.max(0.15, 0.7 - distance * 0.15)
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: { wheel.forceActiveFocus(); wheel.request(wheel.from + index) }
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                onWheel: wheelEvent => {
                    const d = (wheelEvent.angleDelta.y || wheelEvent.angleDelta.x) > 0 ? -1 : 1
                    wheel.request(wheel.value + d)
                }
            }
        }
    }

    // Genre chips. Collapsed it shows the selection as text; when focused it opens
    // up into two rows showing every genre at once.
    // Left/Right move, Up/Down jump between the chip rows (and leave the field from
    // the top/bottom row), Enter selects/unselects.
    component ChipPicker: Item {
        id: picker
        property var options: []          // [{ value, label }]
        property var selected: []         // selected values
        property string emptyText: "Any"
        property string mark: "✓ "
        property color selectedColor: Theme.accent
        signal toggle(var value)
        property int current: 0
        readonly property bool expanded: picker.activeFocus
        readonly property int chipCount: chipRepeater.count
        anchors.fill: parent
        focus: true
        implicitHeight: expanded ? flow.implicitHeight + 12 : 42

        function chipAt(i) { return chipRepeater.itemAt(i) }
        // Nearest chip on the row above (dir -1) or below (dir 1); -1 if none
        function verticalNeighbour(dir) {
            const cur = chipAt(current)
            if (!cur) return -1
            const cx = cur.x + cur.width / 2
            let best = -1, bestDist = 1e9, rowY = -1
            for (let i = 0; i < chipCount; ++i) {
                const c = chipAt(i)
                if (dir > 0 ? c.y <= cur.y : c.y >= cur.y) continue
                if (rowY === -1 || (dir > 0 ? c.y < rowY : c.y > rowY)) { rowY = c.y; bestDist = 1e9 }
                if (c.y !== rowY) continue
                const d = Math.abs(c.x + c.width / 2 - cx)
                if (d < bestDist) { bestDist = d; best = i }
            }
            return best
        }
        function toggleCurrent() { if (options[current]) picker.toggle(options[current].value) }
        function labels() {
            return selected.map(v => { const o = options.find(x => x.value === v); return o ? o.label : v })
        }

        onActiveFocusChanged: if (activeFocus) current = Math.min(current, chipCount - 1)
        Keys.onLeftPressed: current = Math.max(0, current - 1)
        Keys.onRightPressed: current = Math.min(chipCount - 1, current + 1)
        Keys.onUpPressed: event => {
            const n = verticalNeighbour(-1)
            if (n >= 0) current = n; else event.accepted = false   // leave the field
        }
        Keys.onDownPressed: event => {
            const n = verticalNeighbour(1)
            if (n >= 0) current = n; else event.accepted = false
        }
        Keys.onReturnPressed: toggleCurrent()
        Keys.onEnterPressed: toggleCurrent()
        Keys.onSpacePressed: toggleCurrent()

        // Collapsed view: the current selection as text
        Text {
            visible: !picker.expanded
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            text: picker.selected.length ? picker.labels().join(", ") : picker.emptyText
            color: picker.selected.length ? Theme.text : Theme.textFaint
            font.pixelSize: 16
            MouseArea { anchors.fill: parent; onClicked: picker.forceActiveFocus() }
        }

        // Expanded view: every genre as a chip
        Flow {
            id: flow
            visible: picker.expanded
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Repeater {
                id: chipRepeater
                model: picker.options

                delegate: Rectangle {
                    id: chip
                    required property int index
                    required property var modelData
                    readonly property bool selected: picker.selected.indexOf(modelData.value) !== -1
                    readonly property bool isCurrent: picker.current === index
                    width: chipText.implicitWidth + 22
                    height: 32
                    radius: 16
                    // cursor = white, selected = accent, otherwise quiet
                    color: isCurrent ? Theme.textStrong : selected ? picker.selectedColor : Theme.surfaceHi
                    Text {
                        id: chipText
                        anchors.centerIn: parent
                        text: (chip.selected ? picker.mark : "") + chip.modelData.label
                        color: chip.isCurrent || chip.selected ? Theme.bg : Theme.text
                        font.pixelSize: 14
                        font.weight: chip.selected || chip.isCurrent ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            picker.forceActiveFocus()
                            picker.current = chip.index
                            picker.toggle(chip.modelData.value)
                        }
                    }
                }
            }
        }
    }

    // Pick any number of pages: Left/Right move, Enter toggles
    component PagePicker: Item {
        id: pagePicker
        property int current: 0
        anchors.fill: parent
        focus: true
        Keys.onLeftPressed: current = Math.max(0, current - 1)
        Keys.onRightPressed: current = Math.min(root.pageOptions.length - 1, current + 1)
        Keys.onReturnPressed: root.togglePage(root.pageOptions[current].value)
        Keys.onEnterPressed: root.togglePage(root.pageOptions[current].value)
        Keys.onSpacePressed: root.togglePage(root.pageOptions[current].value)

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Repeater {
                model: root.pageOptions
                delegate: Rectangle {
                    id: pageChip
                    required property int index
                    required property var modelData
                    readonly property bool selected: root.pages.indexOf(modelData.value) !== -1
                    readonly property bool isCurrent: pagePicker.activeFocus && pagePicker.current === index
                    width: pageText.implicitWidth + 30
                    height: 32
                    radius: 16
                    color: isCurrent ? Theme.textStrong : selected ? Theme.accent : Theme.surfaceHi
                    Text {
                        id: pageText
                        anchors.centerIn: parent
                        text: (pageChip.selected ? "✓ " : "") + pageChip.modelData.label
                        color: pageChip.isCurrent || pageChip.selected ? Theme.bg : Theme.text
                        font.pixelSize: 15
                        font.weight: pageChip.selected || pageChip.isCurrent ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            pagePicker.forceActiveFocus()
                            pagePicker.current = pageChip.index
                            root.togglePage(pageChip.modelData.value)
                        }
                    }
                }
            }
        }
        Text {
            visible: root.pages.length === 0
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "Not shown on any page"
            color: "#FF8A8F"
            font.pixelSize: 14
        }
    }

    // Row name: Enter opens the on-screen keyboard. Typing on a real keyboard
    // opens it too, with that first character already in.
    component NameValue: Item {
        id: nameValue
        anchors.fill: parent
        focus: true
        function edit(extra) { keyboard.openWith(root.rowTitle + (extra || ""), "Row name") }
        Keys.onReturnPressed: edit()
        Keys.onEnterPressed: edit()
        Keys.onPressed: event => {
            if (event.text.length === 1 && event.text > " ") { edit(event.text); event.accepted = true }
        }
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 4
            anchors.bottomMargin: 4
            radius: 8
            color: "#14161B"
            border.color: nameValue.activeFocus ? Theme.textStrong : "#2E323B"
            border.width: nameValue.activeFocus ? 2 : 1
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.right: hint.left
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: root.rowTitle.length ? root.rowTitle : "New row"
                color: root.rowTitle.length ? Theme.textStrong : Theme.textFaint
                font.pixelSize: 16
            }
            Text {
                id: hint
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                visible: nameValue.activeFocus
                text: "Enter to type"
                color: Theme.textFaint
                font.pixelSize: 13
            }
        }
        MouseArea { anchors.fill: parent; onClicked: { nameValue.forceActiveFocus(); nameValue.edit() } }
    }

    OnScreenKeyboard {
        id: keyboard
        placeholder: "New row"
        onAccepted: text => root.rowTitle = text
        onClosed: titleRow.forceActiveFocus()
    }

    component TextValue: TextField {
        anchors.fill: parent
        anchors.topMargin: 4
        anchors.bottomMargin: 4
        focus: true
        font.pixelSize: 16
        color: Theme.textStrong
        placeholderTextColor: Theme.textFaint
        selectionColor: Theme.accent
        selectedTextColor: Theme.bg
        leftPadding: 12
        background: Rectangle {
            radius: 8
            color: "#14161B"
            border.color: parent.activeFocus ? Theme.textStrong : "#2E323B"
            border.width: parent.activeFocus ? 2 : 1
        }
    }

    component DialogButton: Rectangle {
        id: btn
        property string text: ""
        signal activated()
        property bool primary: false
        property bool danger: false
        implicitWidth: 140; implicitHeight: 48; radius: height / 2
        color: btn.activeFocus ? Theme.textStrong : btn.danger ? "#4A1F22" : Theme.surfaceHi
        scale: btn.activeFocus ? 1.06 : 1.0
        Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
        Keys.onReturnPressed: btn.activated()
        Keys.onEnterPressed: btn.activated()
        Keys.onSpacePressed: btn.activated()
        Text {
            anchors.centerIn: parent
            text: btn.text
            color: btn.activeFocus ? Theme.bg : btn.danger ? "#FF8A8F" : Theme.text
            font.pixelSize: 17; font.weight: btn.primary || btn.activeFocus ? Font.DemiBold : Font.Normal
        }
        MouseArea { anchors.fill: parent; onClicked: btn.activated() }
    }

    // ---- Content -------------------------------------------------------------

    // Scrolls so the focused field is always on screen (the open genre list
    // can make the form taller than a 720p screen)
    function ensureVisible(item) {
        if (!item) return
        const y = item.mapToItem(form, 0, 0).y
        if (y < flick.contentY + 8) flick.contentY = Math.max(0, y - 8)
        else if (y + item.height > flick.contentY + flick.height - 8)
            flick.contentY = Math.min(flick.contentHeight - flick.height, y + item.height - flick.height + 8)
    }
    function ensureFocusedVisible() {
        for (let i = 0; i < rows.length; ++i)
            if (rows[i].activeFocus) { ensureVisible(rows[i]); return }
    }

    contentItem: Flickable {
        id: flick
        clip: true
        contentWidth: width
        contentHeight: form.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        Behavior on contentY { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        ColumnLayout {
            id: form
            width: flick.width
            spacing: 2
            // Field changed focus or height (genres opening): keep it in view
            onImplicitHeightChanged: Qt.callLater(root.ensureFocusedVisible)

            Keys.onUpPressed: root.moveFocus(-1)
            Keys.onDownPressed: root.moveFocus(1)
            Keys.onBackPressed: root.close()

            Text {
                text: root.editingId !== "" ? "Edit row" : "New row"
                color: Theme.textStrong
                font.pixelSize: 36
                font.weight: Font.Bold
                Layout.bottomMargin: 10
            }

            FieldRow {
                id: titleRow
                label: "Name"
                NameValue {}
            }

            FieldRow {
                id: pagesRow
                label: "Show on"
                PagePicker {}
            }

            FieldRow {
                id: mediaTypeRow
                label: "Type"
                StepperValue {
                    text: root.mediaType === "tv" ? "TV Shows" : "Movies"
                    onDecrease: root.mediaType = root.mediaType === "tv" ? "movie" : "tv"
                    onIncrease: root.mediaType = root.mediaType === "tv" ? "movie" : "tv"
                }
            }

            FieldRow {
                id: genresRow
                label: root.genres.length ? "Genres (" + root.genres.length + ")" : "Genres"
                implicitHeight: genrePicker.implicitHeight
                ChipPicker {
                    id: genrePicker
                    options: root.genreOptions
                    selected: root.genres
                    emptyText: "Any genre"
                    onToggle: v => root.toggleGenre(v)
                }
            }

            FieldRow {
                id: matchRow
                label: "Genre match"
                ToggleValue {
                    checked: root.matchAllGenres
                    onText: "All (AND)"
                    offText: "Any (OR)"
                    onToggled: root.matchAllGenres = !root.matchAllGenres
                }
            }

            FieldRow {
                id: excludeRow
                label: root.excludeGenres.length ? "Exclude (" + root.excludeGenres.length + ")" : "Exclude"
                implicitHeight: excludePicker.implicitHeight
                ChipPicker {
                    id: excludePicker
                    options: root.genreOptions
                    selected: root.excludeGenres
                    emptyText: "Nothing excluded"
                    mark: "✕ "
                    selectedColor: "#FF8A8F"
                    onToggle: v => root.toggleExclude(v)
                }
            }

            FieldRow {
                id: providersRow
                // TMDB's trending list can't be filtered by service
                label: root.sortBy.startsWith("trending") ? "On (n/a)"
                    : root.watchProviders.length ? "On (" + root.watchProviders.length + ")" : "On"
                implicitHeight: providerPicker.implicitHeight
                ChipPicker {
                    id: providerPicker
                    options: root.providerList
                    selected: root.watchProviders
                    emptyText: "Any service"
                    onToggle: v => root.toggleProvider(v)
                }
            }

            FieldRow {
                id: languageRow
                label: "Language"
                StepperValue {
                    readonly property var opts: root.withCurrent(root.languageList, root.originalLanguage)
                    text: root.labelOf(opts, root.originalLanguage)
                    onDecrease: root.originalLanguage = root.stepOption(opts, root.originalLanguage, -1)
                    onIncrease: root.originalLanguage = root.stepOption(opts, root.originalLanguage, 1)
                }
            }

            FieldRow {
                id: countryRow
                label: "Country"
                StepperValue {
                    readonly property var opts: root.withCurrent(root.countryList, root.originCountry)
                    text: root.labelOf(opts, root.originCountry)
                    onDecrease: root.originCountry = root.stepOption(opts, root.originCountry, -1)
                    onIncrease: root.originCountry = root.stepOption(opts, root.originCountry, 1)
                }
            }

            FieldRow {
                id: sortRow
                label: "Sort by"
                StepperValue {
                    readonly property int idx: Math.max(0, root.sortOptions.findIndex(o => o.value === root.sortBy))
                    text: root.sortOptions[idx].label
                    onDecrease: root.sortBy = root.sortOptions[(idx - 1 + root.sortOptions.length) % root.sortOptions.length].value
                    onIncrease: root.sortBy = root.sortOptions[(idx + 1) % root.sortOptions.length].value
                }
            }

            FieldRow {
                id: minYearRow
                label: "From year"
                NumberWheel {
                    from: 1900
                    to: new Date().getFullYear() + 2
                    value: root.minReleaseYear
                    onValueRequested: v => root.minReleaseYear = Math.min(v, root.maxReleaseYear)
                }
            }

            FieldRow {
                id: maxYearRow
                label: "To year"
                NumberWheel {
                    from: 1900
                    to: new Date().getFullYear() + 2
                    value: root.maxReleaseYear
                    onValueRequested: v => root.maxReleaseYear = Math.max(v, root.minReleaseYear)
                }
            }

            FieldRow {
                id: voteRow
                label: "Min. votes"
                StepperValue {
                    text: root.minVoteCount
                    onDecrease: root.minVoteCount = Math.max(0, root.minVoteCount - 50)
                    onIncrease: root.minVoteCount = root.minVoteCount + 50
                }
            }

            FieldRow {
                id: enabledRow
                label: "Show row"
                ToggleValue {
                    checked: root.enabled_
                    onText: "Yes"
                    offText: "No"
                    onToggled: root.enabled_ = !root.enabled_
                }
            }

            FocusScope {
                id: buttonsRow
                Layout.fillWidth: true
                Layout.topMargin: 14
                implicitHeight: 52
                onActiveFocusChanged: if (!activeFocus) root.confirmDelete = false

                // Delete needs two presses so a row can't be removed by accident
                DialogButton {
                    id: deleteButton
                    visible: root.editingId !== ""
                    anchors.left: parent.left
                    implicitWidth: 200
                    text: root.confirmDelete ? "Press again to delete" : "Delete row"
                    danger: root.confirmDelete
                    KeyNavigation.right: cancelButton
                    onActivated: {
                        if (!root.confirmDelete) { root.confirmDelete = true; return }
                        root.deleteRequested(root.editingId)
                        root.close()
                    }
                }

                RowLayout {
                    anchors.right: parent.right
                    spacing: 12

                    DialogButton {
                        id: cancelButton
                        text: "Cancel"
                        KeyNavigation.left: deleteButton.visible ? deleteButton : null
                        KeyNavigation.right: saveButton
                        onActivated: root.close()
                    }
                    DialogButton {
                        id: saveButton
                        text: "Save"
                        primary: true
                        focus: true
                        KeyNavigation.left: cancelButton
                        onActivated: root.save()
                    }
                }
            }
        }
    }
}

