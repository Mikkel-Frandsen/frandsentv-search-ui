import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components" as Components
import "../components/Theme.js" as Theme
import FrandsenTV.Ui 1.0

// Home / TV Shows / Movies (sketch A): the top ~55% is a hero that shows
// the focused card's backdrop, title and synopsis; the rows sit below it
// and the current row always scrolls up to the same place under the hero.
FocusScope {
    id: root
    property var lastIndex: ({})
    function backStep() {
        if (sectionList.currentIndex > 0) {
            sectionList.currentIndex = 0
            sectionList.positionViewAtIndex(0, ListView.Beginning)
        } else {
            root.exitUp()
        }
    }
    property var catalogs: []
    property string pageTitle: "Entertainment"   // set per tab from Main.qml (not shown any more)

    signal playMovie(string movieId, var item)
    signal showDetails(var item)
    signal exitUp()
    signal addRow()
    signal manageRows()

    property var userState: ({})               // Main binds this in the Loader
    signal menuRequested(var item)

    // ---- Top 10 switch rows ----------------------------------------------
    // Saved CategoryViews (Main.qml binds root.categories), to find a row's service/country
    property var categories: []
    // Main.qml edits the view, saves it with coreClient.saveCategory and reloads the page
    // newView = the row's config with the switch applied (for slot rows: the whole config,
    // with only that slot changed). needsPage = true when that list isn't cached here yet.
    signal rowSwitchPicked(var newView, bool needsPage)

    // Movie of the Night service ids. `countries` = only offered there (missing = everywhere).
    // `brand` = the logo badge's colours (RowSwitches). Logos: set `logo` (for the
    // brand background) and `logoMono` (white, for the grey state) to image URLs or
    // qrc paths and the real logos are drawn; without them the name is drawn.
    readonly property var top10ServiceList: [
        { value: "netflix",   label: "NETFLIX",     brand: { bg: "#E50914", ink: "#FFFFFF" } },
        { value: "prime",     label: "prime video", brand: { bg: "#1399DB", ink: "#FFFFFF" }, logoScale: 1.2 },
        { value: "disney",    label: "Disney+",     brand: { bg: "#1A3DB5", ink: "#FFFFFF" } },
        { value: "hbo",       label: "HBO max",     brand: { bg: "#2333E0", ink: "#FFFFFF" }, logoScale: 1.15 },
        { value: "apple",     label: "tv+",         brand: { bg: "#F2F2F4", ink: "#000000" } },
        { value: "paramount", label: "Paramount+",  brand: { bg: "#0064FF", ink: "#FFFFFF" }, countries: ["us"] }
    ]
    // Logos the core sent (Movie of the Night imageSet), merged in when present:
    // { netflix: { logo: "https://...", logoMono: "https://..." }, ... }
    property var serviceLogos: ({})
    // Stand-in logos shipped in qml/logos (name in brand colours, colour + white).
    // Real logos in serviceLogos win.
    function bundledLogos(v) {
        return { logo: Qt.resolvedUrl("../logos/" + v + ".png"),
                 logoMono: Qt.resolvedUrl("../logos/" + v + "-mono.png") }
    }
    readonly property var top10Services: top10ServiceList.map(o =>
        Object.assign({}, o, bundledLogos(o.value), serviceLogos[o.value] || {}))
    readonly property var top10Countries: [
        { value: "dk", label: "Denmark" },
        { value: "us", label: "USA" }
    ]
    readonly property var top10Types: [
        { value: "tv",    label: "Series" },
        { value: "movie", label: "Movies" }
    ]

    // ---- Top 10 settings (Settings > Top 10) -----------------------------------
    // Country is set once for every Top 10 row; Home shows a series row, a movies
    // row or both (the home config needs a slot of each type for "both").
    readonly property string top10Country: ["dk", "us"][Math.round(Number(Ui.top10Country) || 0)] || "dk"
    readonly property bool homeSeries: Ui.top10HomeSeries === undefined || Number(Ui.top10HomeSeries) > 0.5
    readonly property bool homeMovies: Ui.top10HomeMovies === undefined || Number(Ui.top10HomeMovies) > 0.5
    // "builtin:top10:home", "builtin:top10:home:movies", or a slot row of either
    function isHomeTop10(row) { return isTop10(row.id) && /^builtin:top10:home(:|$)/.test(row.configId || row.id) }
    function typeOf(row) {
        const id = row.configId || row.id
        if (!isHomeTop10(row) && /:tv$/.test(id)) return "tv"           // TV Shows page
        if (!isHomeTop10(row) && /:movies?$/.test(id)) return "movie"   // Movies page
        const v = effectiveView(row)
        return (v && v.mediaType) || "tv"
    }
    // "TOP 10 SERIES" / "TOP 10 MOVIES"
    function top10Label(row) { return "Top 10 " + (typeOf(row) === "movie" ? "movies" : "series") }

    // Settings changed the country: move every Top 10 row on this page to it.
    // Once per row and country, so a save that doesn't stick can't loop reloads.
    property var top10Synced: ({})
    function syncTop10Country() {
        for (const row of catalogs)
            if (isTop10(row.id)) {
                const v = effectiveView(row)
                const key = row.id + "|" + top10Country
                if (v && (v.country || "dk") !== top10Country && !top10Synced[key]) {
                    top10Synced[key] = true
                    applySwitch(row, "country", top10Country)
                }
            }
    }
    onTop10CountryChanged: syncTop10Country()

    function isTop10(id) { return String(id || "").indexOf("builtin:top10:") === 0 }
    function viewFor(id) { return root.categories.find(c => c.id === id) || null }

    // The categories.json entry a row came from. Expanded rows (one config -> several
    // rows on screen) carry configId; plain rows only have id.
    function configOf(row) { return viewFor(row.configId || row.id) }

    // Slot number for an expanded Top 10 row ("builtin:top10:home:1" -> 1), else -1
    function slotIndex(row) {
        if (!row.configId || row.configId === row.id) return -1
        const i = parseInt(String(row.id).split(":").pop())
        return isNaN(i) ? -1 : i
    }

    // What this row actually shows: its config + its slot's service/country/type,
    // under the row's own id (so every slot has its own cache entries)
    function effectiveView(row) {
        const cfg = configOf(row)
        if (!cfg) return null
        const i = slotIndex(row)
        const v = Object.assign({}, cfg, (i >= 0 && cfg.slots) ? cfg.slots[i] : {})
        v.id = row.id
        return v
    }

    // ---- "My lists": Continue watching / Watchlist / Favorites as one row --
    // The page already brings all three; they collapse into one row with a
    // switcher, at the place of the first one. Switching is instant, no request.
    readonly property var myListKinds: [
        { value: "continue_watching", label: "Continue Watching" },
        { value: "watchlist",         label: "Watchlist" },
        { value: "manually_added",    label: "Manually Added" },
        { value: "favorites",         label: "Favorites" }
    ]
    function myListKind(id) {
        const m = /^builtin:(continue_watching|watchlist|favorites|manually_added):/.exec(String(id || ""))
        return m ? m[1] : ""
    }
    property string myListPick: "continue_watching"     // last choice (this session)

    // kind -> row, for the lists this page brought
    readonly property var myLists: {
        const lists = {}
        for (const row of catalogs) {
            const k = myListKind(row.id)
            if (k) lists[k] = row
        }
        return lists
    }

    // The list the My lists row shows now: the last pick, else the first one this page has
    readonly property string myListShownKind: {
        if (myLists[myListPick]) return myListPick
        const first = myListKinds.find(o => myLists[o.value])
        return first ? first.value : ""
    }
    readonly property var myListShown: myLists[myListShownKind] || null

    // The rows actually shown: the three lists become one. The row itself doesn't
    // depend on the pick (its cards and title bind to myListShown), so switching
    // doesn't rebuild the page's ListView and focus stays on the tabs.
    readonly property var shownRows: {
        const out = []
        let placed = false
        for (const row of catalogs) {
            // Home Top 10: only the types ticked in Settings
            if (isHomeTop10(row)) {
                const t = typeOf(row)
                if ((t === "movie" && !homeMovies) || (t !== "movie" && !homeSeries)) continue
            }
            const k = myListKind(row.id)
            if (!k) { out.push(row); continue }
            if (placed) continue
            placed = true
            out.push(Object.assign({}, row, { myList: true }))
        }
        return out
    }

    // Switches for a row: the list picker for "my lists"; for Top 10 service,
    // country, and on Home also the type
    function switchesFor(row) {
        if (row.myList) {                                        // only lists on this page, with their counts
            const opts = myListKinds.filter(o => myLists[o.value])
            if (opts.length < 2) return []                      // one list: a plain title, no tabs
            return [{ key: "list", value: myListShownKind,
                      options: opts.map(o =>
                          Object.assign({ count: (myLists[o.value].catalog || []).length }, o)) }]
        }
        if (!isTop10(row.id)) return []
        // One switch: the service, as logos. Country is in Settings, type follows
        // the page (Home: one row per type ticked in Settings).
        const v = effectiveView(row) || {}
        const country = v.country || "dk"
        return [{ key: "service", value: v.service || "netflix",
                  options: top10Services.filter(o => !o.countries || o.countries.indexOf(country) !== -1) }]
    }

    // After a switch the page reloads and the ListView rebuilds every row.
    // Remember where we were and put focus back on the same switch.
    // Every Top 10 list seen this session, by "id|service|country|type".
    // Switching back to one shows it instantly, with no page reload.
    property var top10Cache: ({})
    // Row id -> list shown instead of the page's, until the next page arrives
    property var top10Shown: ({})
    function top10Key(v) { return [v.id, v.service || "netflix", v.country || "dk", v.mediaType || ""].join("|") }

    // All lists for one Top 10 row at once (coreClient.getTop10 -> top10Received).
    // lists = { "netflix|dk|tv": [media...], ... }. After this every switch is instant.
    // rowId is the row's own (expanded) id, e.g. "builtin:top10:home:1".
    function setTop10Lists(rowId, lists) {
        const cache = Object.assign({}, top10Cache)
        for (const k in lists)
            if (lists[k] && lists[k].length) cache[rowId + "|" + k] = lists[k]
        top10Cache = cache
    }

    // A switch on a Top 10 row: apply it to the row's slot (or the whole config for
    // single rows), then show the cached list or ask for the page
    function applySwitch(row, key, value) {
        const old = configOf(row)
        if (!old) { console.warn("No saved view for row", row.id); return false }
        const cfg = Object.assign({}, old)
        const i = slotIndex(row)
        let target = cfg
        if (i >= 0 && cfg.slots) {
            cfg.slots = cfg.slots.map(s => Object.assign({}, s))
            target = cfg.slots[i]
        }
        target[key] = value

        // New country doesn't have this service (Paramount+ in DK): fall back to Netflix
        const svc = top10Services.find(o => o.value === target.service)
        if (key === "country" && svc && svc.countries && svc.countries.indexOf(value) === -1)
            target.service = "netflix"

        const keyView = Object.assign({}, cfg, target === cfg ? {} : target, { id: row.id })
        const cached = top10Cache[top10Key(keyView)]
        if (cached) {
            const shown = Object.assign({}, top10Shown)
            shown[row.id] = cached
            top10Shown = shown
        }
        rowSwitchPicked(cfg, !cached)          // saves the whole config, with the updated slot
        return !cached
    }

    property var restoreAfterReload: null
    onCatalogsChanged: {
        // Fresh page: it already reflects the saved choices, so drop the stand-ins
        // and remember each Top 10 list it brought
        top10Shown = ({})
        const cache = Object.assign({}, top10Cache)
        for (const row of catalogs)
            if (isTop10(row.id) && row.catalog && row.catalog.length) {
                const v = effectiveView(row)
                if (v) cache[top10Key(v)] = row.catalog
            }
        top10Cache = cache
        if (restoreAfterReload) restoreTimer.restart()
        Qt.callLater(syncTop10Country)       // a row still on the old country catches up
    }
    Timer {
        id: restoreTimer
        interval: 30                       // let the ListView create its delegates first
        onTriggered: {
            const r = root.restoreAfterReload
            root.restoreAfterReload = null
            if (!r || sectionList.count === 0) return
            sectionList.currentIndex = Math.min(r.row, sectionList.count - 1)
            sectionList.positionViewAtIndex(sectionList.currentIndex, ListView.Beginning)
            const row = sectionList.currentItem
            if (row && row.hasSwitches) row.focusSwitches(r.sw)
        }
    }

    // rows whose title says "continue watching" get 16:9 cards
    function isLandscapeRow(title) { return /continue|fortsæt/i.test(title || "") }

    // ---- hero state ------------------------------------------------------
    readonly property var focusedData: sectionList.currentItem ? sectionList.currentItem.currentData : null
    readonly property string focusedRowTitle: sectionList.currentItem ? sectionList.currentItem.title : ""
    property var heroItem: null
    property string heroRowTitle: ""

    // Wait until scrolling settles, so holding Right doesn't load every backdrop
    Timer {
        id: heroDelay
        interval: 220
        onTriggered: {
            if (!root.focusedData) return
            root.heroItem = root.focusedData
            root.heroRowTitle = root.focusedRowTitle
            backdrop.show(Theme.img(Theme.backdropOf(root.heroItem), "w1280"),
                          Theme.img(root.heroItem.poster, "w780"))
        }
    }
    onFocusedDataChanged: if (focusedData) heroDelay.restart()

    function heroMeta(it) {
        if (!it) return ""
        const parts = []
        if (it.season > 0 && it.episode > 0) {
            const ep = "S" + it.season + ":E" + it.episode
            parts.push(it.progress > 0
                ? ep + " · " + Math.max(1, Math.round((it.remaining || 0) / 60)) + " min left"
                : "Up next " + ep)
        } else if (it.year > 0) {
            parts.push(it.year)
        }
        // genres may arrive as a JS array, a QVariantList or a "Drama,Thriller" string
        const g = !it.genres ? "" : (typeof it.genres === "string" ? it.genres.split(",") : Array.from(it.genres))
                  .map(x => String(x).trim()).filter(x => x).slice(0, 2).join(", ")
        if (g) parts.push(g)
        const r = it.ratings || {}
        if (r.imdb !== undefined) parts.push("IMDb " + Number(r.imdb).toFixed(1))
        return parts.join("  ·  ")
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
    }

    // ---- backdrop (two images that cross-fade) ---------------------------
    Item {
        id: backdrop
        anchors.top: parent.top
        anchors.right: parent.right
        width: parent.width * 0.72
        height: parent.height * 0.72

        // Two layers: the visible one, and the one loading the next picture.
        // The new picture fades in only once it has loaded, so there is never a
        // black gap; if the backdrop fails to load (404, no network) the poster is
        // tried instead, and if that fails too the old picture fades out.
        property bool useA: true
        property var pending: null          // the layer that is loading, or null
        property string fallback: ""        // poster to try if the backdrop fails

        function show(src, posterSrc) {
            if (!src) { src = posterSrc; posterSrc = "" }
            fallback = posterSrc || ""
            const next = useA ? imgB : imgA
            pending = next
            if (!src) { useA = !useA; next.source = ""; pending = null; return }   // nothing to show
            if (next.source.toString() === src && next.status === Image.Ready) { settle(next); return }
            next.source = src
            if (next.status === Image.Ready) settle(next)      // already in Qt's cache
        }
        function settle(img) {
            if (img !== pending) return     // an older load finishing late: ignore it
            pending = null
            useA = (img === imgA)
        }
        function onLayerStatus(img) {
            if (img !== pending) return
            if (img.status === Image.Ready) settle(img)
            else if (img.status === Image.Error) {
                if (fallback) { const f = fallback; fallback = ""; img.source = f }
                else { pending = null; useA = (img === imgA) }       // fade the old one out
            }
        }

        Image {
            id: imgA
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            horizontalAlignment: Image.AlignRight
            verticalAlignment: Image.AlignTop
            asynchronous: true
            sourceSize.width: Math.ceil(backdrop.width)
            opacity: backdrop.useA && status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 350 } }
            onStatusChanged: backdrop.onLayerStatus(imgA)
        }
        Image {
            id: imgB
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            horizontalAlignment: Image.AlignRight
            verticalAlignment: Image.AlignTop
            asynchronous: true
            sourceSize.width: Math.ceil(backdrop.width)
            opacity: !backdrop.useA && status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 350 } }
            onStatusChanged: backdrop.onLayerStatus(imgB)
        }

        // Scrims: fade into the page from the left and from the bottom
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0;  color: Theme.bg }
                GradientStop { position: 0.3;  color: "#D90F1014" }
                GradientStop { position: 0.7;  color: "#000F1014" }
            }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.55; color: "#000F1014" }
                GradientStop { position: 1.0;  color: Theme.bg }
            }
        }
    }

    // ---- hero text -------------------------------------------------------
    ColumnLayout {
        id: hero
        anchors.left: parent.left
        anchors.leftMargin: 64
        anchors.bottom: sectionList.top
        anchors.bottomMargin: 16
        anchors.top: parent.top
        anchors.topMargin: Math.round(84 * Ui.navScale) + Math.round(Ui.heroGap)   // just under the top bar; Settings > Hero > Space above
        width: Math.min(Theme.fs(560), root.width * 0.45)
        spacing: 12
        opacity: root.heroItem ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }

        Text {
            text: root.heroRowTitle.toUpperCase()
            color: Theme.accent
            font.pixelSize: Math.round(Ui.heroLabelSize)     // Settings > Hero > Row title size
            font.weight: Font.DemiBold
            font.letterSpacing: 1.6
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
        Text {
            text: root.heroItem ? root.heroItem.title : ""
            color: Theme.textStrong
            font.pixelSize: Math.round(Ui.titleSize)          // Settings > Title size
            font.weight: Font.Bold
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            Layout.fillHeight: true          // takes the room that's left, never more
            Layout.minimumHeight: 0
            elide: Text.ElideRight
            lineHeight: 1.05
            Layout.fillWidth: true
        }
        Text {
            text: root.heroMeta(root.heroItem)
            color: Theme.textDim
            font.pixelSize: Math.round(Ui.heroMetaSize)      // Settings > Hero > Metadata size
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
        Text {
            visible: Number(Ui.heroShowDesc) > 0.5                // Settings > Hero > Show description
            text: root.heroItem ? (root.heroItem.description || "") : ""
            color: Theme.text
            font.pixelSize: Math.round(Ui.descSize)           // Settings > Description size
            lineHeight: 1.35
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        Text {
            color: Theme.textFaint
            font.pixelSize: Theme.fs(14)
            Layout.topMargin: 2
        }
    }

    // Empty page: point at where rows are added now
    Text {
        visible: sectionList.count === 0
        anchors.left: parent.left
        anchors.leftMargin: 64
        anchors.top: parent.top
        anchors.topMargin: Math.round(root.height * 0.50)
        text: "No rows here yet. Go up to the top bar and right to “Edit rows”."
        color: Theme.textDim
        font.pixelSize: Theme.fs(18)
    }

    // ---- rows ------------------------------------------------------------
    ListView {
        id: sectionList
        anchors.left: parent.left
        anchors.leftMargin: 64 - Theme.edgeFor(Ui.cardScale)   // the card rows bring their own edge
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: Math.round(root.height * 0.50)
        anchors.bottom: parent.bottom
        clip: true
        spacing: 0                            // each row already has its own padding

        focus: true
        keyNavigationEnabled: true
        highlightMoveDuration: 220
        // The current row always sits at the top of this area
        highlightRangeMode: ListView.ApplyRange
        preferredHighlightBegin: 0
        preferredHighlightEnd: 0
        // Without this the list stops scrolling when its end reaches the bottom,
        // so the last rows can't move up to the top and the row above peeks in.
        // The extra space below lets every row reach the top.
        bottomMargin: Math.max(0, height - (currentItem ? currentItem.height : 0))

        model: root.shownRows

        Keys.onUpPressed: event => {
            if (currentIndex <= 0) root.exitUp()
            else event.accepted = false            // let ListView move up a row
        }
        Keys.onBackPressed: root.backStep()
        Keys.onEscapePressed: root.backStep()

        // "Add row" / "Manage rows" moved to "Edit rows" in the top bar, so the
        // list simply ends at the last row. Down on an empty page goes nowhere.

        delegate: Components.MediaSection {
            width: ListView.view.width
            height: implicitHeight
            focus: ListView.isCurrentItem
            readonly property var shown: modelData.myList ? (root.myListShown || modelData) : modelData
            title: shown.title
            model: root.top10Shown[modelData.id] || shown.catalog
            ranked: root.isTop10(modelData.id)
            switches: root.switchesFor(modelData)
            switchLabel: modelData.myList ? "" : root.top10Label(modelData)
            // Continue watching keeps its 16:9 cards when picked in the list switcher
            landscape: !ranked && (modelData.myList ? root.myListShownKind === "continue_watching"
                                                    : root.isLandscapeRow(modelData.title))

            onSwitchPicked: (key, value) => {
                if (key === "list") {                         // my lists: instant, no reload
                    root.myListPick = value                   // the cards swap via the bindings above
                    restoreIndex(0)
                    return
                }
                root.lastIndex[modelData.id] = 0             // a new list starts at #1
                const reload = { row: index, sw: currentSwitch }
                if (root.applySwitch(modelData, key, value))
                    root.restoreAfterReload = reload         // page reload rebuilds the rows
            }

            // Keyed by row id: several Top 10 rows share the title "Top 10"
            Component.onCompleted: restoreIndex(root.lastIndex[modelData.id] ?? 0)
            onCurrentIndexChanged: root.lastIndex[modelData.id] = currentIndex

            onPlayMovie: (movieId, item) => root.playMovie(movieId, item)
            onShowDetails: item => root.showDetails(item)
            userState: root.userState
            onMenuRequested: item => root.menuRequested(item)
        }
    }
    // The row below the current one peeks in as a preview: fade it out towards
    // the bottom edge instead of cutting it off hard
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.round(root.height * 0.06)   // stays below the current row's cards
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#000F1014" }
            GradientStop { position: 1.0; color: Theme.bg }
        }
    }
}
