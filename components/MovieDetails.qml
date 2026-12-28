import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Theme.js" as Theme
import "../icons"
import FrandsenTV.Ui 1.0

// Full-screen details page (sketch "Details"). Open with details.show(modelData).
// For TV shows, Main.qml asks the core for the seasons and calls
// details.setShow(showId, seasons) when ResponseGetShowDetails arrives.
//
// Layout: backdrop on the right fading into the page, info + buttons on the
// left, and for shows a row of season tabs with episode cards along the bottom.
// Remote, top to bottom: buttons -> cast & crew -> season tabs -> episodes.
//   Shows: "More like this" is a tab pinned after the seasons; picking it swaps the
//   episode cards for the similar titles. Movies: "More like this" sits under the cast row.
//   Left/Right moves inside a row, Up/Down between rows, OK plays, Back/Esc closes.
Popup {
    id: root

    property var item: ({})
    readonly property var ratings: item.ratings || ({})

    // TV only
    property var seasons: []                 // [{ number, name, episodeCount, episodes: [...] }]
    property int seasonIndex: 0
    property bool seasonsLoaded: false
    readonly property bool isShow: (item.content_id || "").startsWith("tv:")
    readonly property var currentSeason: seasons[seasonIndex] || ({})
    readonly property var episodes: currentSeason.episodes || []

    // The episode under focus (its synopsis replaces the show's while browsing episodes)
    readonly property var focusedEp: episodeList.activeFocus && episodeList.currentItem ? episodeList.currentItem.ep : null

    // "More like this": straight from TMDB via the core, same shape as a catalog row
    property var similar: []
    property bool similarLoaded: false
    // CHANGED: shows: the pinned "More like this" tab is the selected tab (replaces similarPeek)
    property bool similarTab: false

    // Titles opened from "More like this", so Back returns to them
    // (each entry is a snapshot, so going back needs no new requests)
    property var history: []

    signal playClicked(string id)
    // Ask the core for what this title still needs (Main.qml forwards to coreClient)
    signal dataRequested(string id, bool wantSeasons, bool wantSimilar, bool wantPeople)
    // NEW: OK on someone in the cast & crew row (Main.qml opens the person page)
    signal personRequested(var person)
    // Back from a title opened on the person page: Main.qml reopens that page as it was
    signal personReturnRequested(var state)
    property var userState: ({})
    readonly property var userEntry: userState[item.content_id] || item
    readonly property bool fav: !!userEntry.favorite
    readonly property bool wl: !!userEntry.watchlist
    readonly property int rating: userEntry.rating || 0

    signal favoriteToggled(string id, bool on)
    signal watchlistToggled(string id, bool on)
    signal rated(string id, int rating)
    // Opened from a page: a fresh start, no history
    function show(data) {
        history = []
        load(data, null)
        open()
    }

    function load(data, snap) {
        detailsPicker.visible = false
        item = (snap ? snap.item : data) || ({})
        seasons       = snap ? snap.seasons : []
        seasonIndex   = snap ? snap.seasonIndex : 0
        seasonsLoaded = snap ? snap.seasonsLoaded : false
        similar       = snap ? snap.similar : []
        similarLoaded = snap ? snap.similarLoaded : false
        people        = snap ? (snap.people || []) : []
        peopleLoaded  = snap ? !!snap.peopleLoaded : false
        similarTab    = snap ? !!snap.similarTab : false      // NEW
        const idx = snap ? snap.similarIndex : 0
        Qt.callLater(() => similarRow.restoreIndex(idx))

        const wantSeasons = isShow && !seasonsLoaded
        const wantSimilar = !similarLoaded
        const wantPeople  = !peopleLoaded
        if (item.content_id && (wantSeasons || wantSimilar || wantPeople))
            dataRequested(item.content_id, wantSeasons, wantSimilar, wantPeople)
    }

    function snapshot() {
        return { item: item, seasons: seasons, seasonIndex: seasonIndex, seasonsLoaded: seasonsLoaded,
            similar: similar, similarLoaded: similarLoaded, similarIndex: similarRow.currentIndex,
            people: people, peopleLoaded: peopleLoaded, similarTab: similarTab }   // CHANGED: + similarTab
    }

    // OK on a "More like this" card: open its details in place
    function openSimilar(data) {
        if (!data || !data.content_id) return
        const h = history.slice(-19)          // keep at most 20 steps back
        h.push(snapshot())
        history = h
        load(data, null)
        playButton.forceActiveFocus(Qt.TabFocusReason)
    }

    // OK on a title in the person page: like openSimilar, but Back reopens the person
    function openFromPerson(data, personState) {
        if (!data || !data.content_id) return
        // From search the person page has no details page under it: Back then closes this one
        const h = visible ? history.slice(-19) : []
        const snap = visible ? snapshot() : { onlyPerson: true }
        snap.personState = personState
        h.push(snap)
        history = h
        load(data, null)
        open()
        playButton.forceActiveFocus(Qt.TabFocusReason)
    }

    // Back: the previous title if we came from "More like this", else close
    function goBack() {
        if (history.length === 0) { close(); return }
        const h = history.slice()
        const snap = h.pop()
        history = h
        if (snap.onlyPerson) { close(); personReturnRequested(snap.personState); return }
        load(null, snap)
        if (snap.personState) { personReturnRequested(snap.personState); return }
        // Land on the card that was opened, so Back + Right walks the row
        // (shows: only if "More like this" was the open tab)
        if (similar.length > 0)
            Qt.callLater(() => focusSimilar() || playButton.forceActiveFocus(Qt.TabFocusReason))
        else playButton.forceActiveFocus(Qt.TabFocusReason)
    }

    // Called from Main.qml when the similar titles arrive
    function setSimilar(id, list) {
        if (!visible || id !== item.content_id)         // closed, or a late answer for another title
            return
        const seen = {}
        seen[id] = true                                 // never recommend the title itself
        similar = Array.from(list || []).filter(m => {
            if (!m || !m.content_id || seen[m.content_id]) return false
            seen[m.content_id] = true
            return true
        })
        similarLoaded = true
        if (similar.length === 0) similarTab = false     // NEW: no tab to stay on
        // A refreshed list (after Back): stay on the same card
        const idx = similarRow.currentIndex
        Qt.callLater(() => similarRow.restoreIndex(idx))
    }
    property var people: []
    property bool peopleLoaded: false

    function setPeople(id, list) {
        if (!visible || id !== item.content_id)     // closed, or a late answer for another title
            return
        people = Array.from(list || [])
        peopleLoaded = true
    }

    // Back from the player (or a cancelled load) to the title that was played.
    // id/position/duration come from PlayerView; leave id empty for "nothing played".
    // The core's copy of the progress is newer than ours, so ask again for what shows it.
    function returnAfterPlay(id, position, duration) {
        if (id) {
            const it = Object.assign({}, item)
            const frac = duration > 0 ? Math.min(1, position / duration) : 0
            const watched = frac >= 0.95
            const p = id.split(":")                      // tv, tmdb, S, E
            if (p[0] === "tv" && p.length === 4) {
                const s = Number(p[2]), e = Number(p[3]) + (watched ? 1 : 0)
                it.season = s
                it.episode = e
                it.resume_id = ["tv", p[1], s, e].join(":")
                it.progress = watched ? 0 : frac
            } else {
                it.progress = watched ? 0 : frac
            }
            it.remaining = watched ? 0 : Math.max(0, duration - position)
            item = it
            // Titles further back may list this one in their row: refetch those rows on Back
            history = history.map(h => Object.assign({}, h, { similarLoaded: false }))
        }
        open()
        if (id && isShow) {
            seasonsLoaded = false                        // keep showing the old ones until the reply
            dataRequested(item.content_id, true, false, false)  // fresh episode bars
        }
        playButton.forceActiveFocus(Qt.TabFocusReason)
    }

    // CHANGED: shows only reach the row through its tab
    function focusSimilar() {
        if (similar.length === 0 || (isShow && !similarTab)) return false
        similarRow.forceActiveFocus(Qt.TabFocusReason)
        return true
    }

    // Called from Main.qml when ResponseGetShowDetails arrives
    function setShow(showId, newSeasons) {
        if (!visible || showId !== item.content_id)     // closed, or a late answer for another show
            return
        // Put "Specials" (season 0) last instead of first
        const list = (newSeasons || []).slice()
        list.sort((a, b) => (a.number === 0) - (b.number === 0) || a.number - b.number)
        seasons = list
        seasonsLoaded = true
        // Start on the season the user is watching, if any
        const resumeAt = list.findIndex(s => s.number === item.season)
        seasonIndex = item.season > 0 && resumeAt >= 0 ? resumeAt : 0
    }

    // Keep the season row's highlight in step (clicks, setShow, remote)
    onSeasonIndexChanged: if (seasonList.currentIndex !== seasonIndex) seasonList.currentIndex = seasonIndex

    function playEpisode(ep) {
        if (!ep) return
        root.playClicked(ep.id)      // "tv:283319:1:3"
        root.close()
    }

    // Episode to put the cursor on when a season opens: the one being watched, else the first
    function startEpisodeIndex() {
        if (root.currentSeason.number === root.item.season && root.item.episode > 0) {
            const i = root.episodes.findIndex(e => e.number === root.item.episode)
            if (i >= 0) return i
        }
        return 0
    }

    // Focus helpers for the remote (top to bottom: buttons, cast, seasons, episodes)
    // NEW: the cast & crew row
    function focusCast() {
        if (castRow.visible) { castRow.forceActiveFocus(Qt.TabFocusReason); return true }
        return false
    }
    function focusEpisodes() {
        if (episodeList.visible && episodeList.count > 0) { episodeList.forceActiveFocus(Qt.TabFocusReason); return true }
        return false
    }
    // CHANGED: the tab row = season tabs + the pinned "More like this" tab; lands on the selected one
    function focusSeasons() {
        if (!isShow) return false
        if (similarTab && similarTabItem.visible) { similarTabItem.forceActiveFocus(Qt.TabFocusReason); return true }
        if (seasonList.visible && seasonList.count > 0) { seasonList.forceActiveFocus(Qt.TabFocusReason); return true }
        if (similarTabItem.visible) { similarTabItem.forceActiveFocus(Qt.TabFocusReason); return true }
        return false
    }

    readonly property var avgRating: {
        const r = ratings
        const scores = []
        if (r.imdb !== undefined)       scores.push(r.imdb * 10)
        if (r.tomatoes !== undefined)   scores.push(r.tomatoes)
        if (r.metacritic !== undefined) scores.push(r.metacritic)
        if (r.letterboxd !== undefined) scores.push(r.letterboxd * 10)
        return scores.length ? scores.reduce((a, b) => a + b, 0) / scores.length : undefined
    }

    // genres may arrive as a JS array, a QVariantList or a "Drama,Thriller" string
    function genreText(g) {
        if (!g) return ""
        const list = typeof g === "string" ? g.split(",") : Array.from(g)
        return list.map(x => String(x).trim()).filter(x => x).join(", ")
    }

    function scoreColor(v) {
        return v >= 70 ? "#66cc33" : v >= 50 ? "#ffcc33" : "#ff4d4d"
    }

    // A pill button that shows focus from the remote (the default style only
    // draws focus for Tab-key focus). OK sends Return, which Button ignores.
    component PillButton: Button {
        id: pill
        property bool primary: false
        property bool playIcon: false            // drawn play triangle before the text
        font.pixelSize: 18
        font.weight: primary ? Font.DemiBold : Font.Normal
        scale: activeFocus ? 1.06 : 1.0
        Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
        background: Rectangle {
            implicitWidth: 120
            implicitHeight: 52
            radius: height / 2
            color: pill.activeFocus ? Theme.textStrong : "#33FFFFFF"
        }
        contentItem: Item {
            implicitWidth: pillRow.implicitWidth + 24
            implicitHeight: pillRow.implicitHeight
            Row {
                id: pillRow
                anchors.centerIn: parent
                spacing: 8
                PlayPauseIcon {
                    visible: pill.playIcon
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20; height: 20
                    paused: true                  // = the play triangle
                    color: pill.activeFocus ? Theme.bg : Theme.text
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: pill.text
                    font: pill.font
                    color: pill.activeFocus ? Theme.bg : Theme.text
                }
            }
        }
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
    }
    // Round icon button for the favorite / watchlist / rate row.
    // Shows iconComponent if one is set (e.g. HeartIcon), otherwise the text glyph.
    // `on` tints it in the accent colour; the hint under it shows only while focused.
    component IconButton: Button {
        id: ib
        property string glyph: ""
        property string hint: ""
        property bool on: false
        property Component iconComponent: null
        implicitWidth: 52
        implicitHeight: 52
        scale: activeFocus ? 1.08 : 1.0
        Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
        background: Rectangle {
            radius: width / 2
            color: ib.activeFocus ? Theme.textStrong : "#33FFFFFF"
            border.width: ib.on && !ib.activeFocus ? 2 : 0
            border.color: Theme.accent
        }
        contentItem: Item {
            // Custom icon
            Loader {
                anchors.centerIn: parent
                active: !!ib.iconComponent
                sourceComponent: ib.iconComponent
            }
            // Text glyph, when there is no custom icon
            Text {
                anchors.fill: parent
                visible: !ib.iconComponent
                text: ib.glyph
                font.pixelSize: 22
                color: ib.activeFocus ? Theme.bg : (ib.on ? Theme.accent : Theme.text)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
        // Label under the circle, e.g. "Favorite" / "In watchlist"
        Text {
            anchors.top: parent.bottom
            anchors.topMargin: 6
            anchors.horizontalCenter: parent.horizontalCenter
            visible: ib.activeFocus
            text: ib.hint
            color: Theme.textDim
            font.pixelSize: 13
        }
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
    }

    parent: Overlay.overlay
    x: 0
    y: 0
    width: parent ? parent.width : 1280
    height: parent ? parent.height : 720
    modal: true
    focus: true
    padding: 0
    closePolicy: Popup.CloseOnEscape

    // Always start on Play, even if the last show was left with an episode focused
    onOpened: playButton.forceActiveFocus(Qt.TabFocusReason)

    Overlay.modal: Rectangle { color: Theme.bg }

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120 }
    }

    background: Rectangle { color: Theme.bg }

    contentItem: Item {
        // Key_Back from CEC, Esc from FLIRC / air-mice / keyboard
        Keys.onBackPressed: root.goBack()
        Keys.onEscapePressed: root.goBack()

        // The page itself: everything is laid out to fit the screen, so it never scrolls
        Item {
            id: scroller
            width: parent.width
            height: parent.height
            y: 0                                  // movies now always fit: nothing slides
            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            // ---- backdrop -------------------------------------------------------
            Item {
                id: backdrop
                anchors.top: parent.top
                anchors.right: parent.right
                width: parent.width * 0.72
                height: parent.height * (root.isShow ? 0.66 : 0.85)

                Image {
                    anchors.fill: parent
                    source: Theme.img(Theme.backdropOf(root.item), "w1280") || Theme.img(root.item.poster, "w780")
                    fillMode: Image.PreserveAspectCrop
                    horizontalAlignment: Image.AlignRight
                    verticalAlignment: Image.AlignTop
                    asynchronous: true
                    sourceSize.width: Math.ceil(backdrop.width)
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 300 } }
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.bg }
                        GradientStop { position: 0.3; color: "#CC0F1014" }
                        GradientStop { position: 0.7; color: "#000F1014" }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.5; color: "#000F1014" }
                        GradientStop { position: 1.0; color: Theme.bg }
                    }
                }
            }

            // ---- info + buttons -------------------------------------------------
            ColumnLayout {
                id: info
                anchors.left: parent.left
                anchors.leftMargin: 64
                anchors.top: parent.top
                anchors.topMargin: Math.round(parent.height * 0.08)
                width: Math.min(600, parent.width * 0.46)
                spacing: 12

                // Same layout for movies and shows: title, info, description, buttons, cast row,
                // then the bottom block (season tabs + cards / "More like this" + cards) pinned
                // to the bottom. The description gets as many lines as fit above the cast row
                // (at most 3 for shows, 6 for movies), so nothing is ever pushed off screen.
                readonly property real bottomTop: root.isShow ? showBlock.y
                    : similarBlock.visible ? similarBlock.y : parent.height - 24
                readonly property real fixedPart: {
                    let h = titleText.height + metaText.height + buttonRow.height + buttonRow.Layout.topMargin
                    let n = 4                                   // title, meta, description, buttons
                    if (ratingsFlow.visible) { h += ratingsFlow.height; n++ }
                    if (epLine.visible) { h += epLine.height; n++ }
                    if (detailsPicker.visible) { h += detailsPicker.height + detailsPicker.Layout.topMargin; n++ }
                    return h + (n - 1) * spacing
                }
                readonly property real descRoom: bottomTop - 28
                    - (castRow.visible ? castRow.height + 28 : 0) - y - fixedPart
                readonly property real descLine: Math.ceil(descMetrics.height * 1.35)

                FontMetrics { id: descMetrics; font.pixelSize: Math.round(Ui.detailsDescSize) }

                Text {
                    id: titleText
                    Layout.fillWidth: true
                    text: root.item.title || ""
                    color: Theme.textStrong
                    font.pixelSize: Math.round(Ui.detailsTitleSize)     // Settings > Details > Title size
                    font.weight: Font.Bold
                    wrapMode: Text.WordWrap
                    maximumLineCount: root.isShow ? 1 : 2
                    elide: Text.ElideRight
                    lineHeight: 1.05
                }

                Text {
                    id: metaText
                    Layout.fillWidth: true
                    text: [root.item.year > 0 ? root.item.year : null,
                        root.genreText(root.item.genres),
                            root.isShow && root.seasons.length
                            ? root.seasons.filter(s => s.number > 0).length + " seasons" : null]
                        .filter(x => x).join("  ·  ")
                    color: Theme.textDim
                    font.pixelSize: Math.round(Ui.detailsMetaSize)      // Settings > Details > Metadata size
                    elide: Text.ElideRight
                }

                // Ratings: small chips, the score in its brand/score colour
                Flow {
                    id: ratingsFlow
                    Layout.fillWidth: true
                    spacing: 8
                    visible: ratingRepeater.count > 0

                    Repeater {
                        id: ratingRepeater
                        model: [
                            { label: "Average",    value: root.avgRating,          text: Math.round(root.avgRating ?? 0),            color: root.scoreColor(root.avgRating ?? 0) },
                            { label: "IMDb",       value: root.ratings.imdb,       text: (root.ratings.imdb ?? 0).toFixed(1),        color: "#f5c518" },
                            { label: "Tomatoes",   value: root.ratings.tomatoes,   text: (root.ratings.tomatoes ?? 0) + "%",         color: root.scoreColor(root.ratings.tomatoes ?? 0) },
                            { label: "Metacritic", value: root.ratings.metacritic, text: root.ratings.metacritic ?? 0,               color: root.scoreColor(root.ratings.metacritic ?? 0) },
                            { label: "Letterboxd", value: root.ratings.letterboxd, text: (root.ratings.letterboxd ?? 0).toFixed(1),  color: "#40bcf4" },
                            { label: "You",        value: root.rating > 0 ? root.rating : undefined, text: String(root.rating), color: Theme.accent, star: true }
                        ].filter(r => r.value !== undefined)

                        delegate: Rectangle {
                            required property var modelData
                            width: chip.implicitWidth + 20
                            height: 34
                            radius: 6
                            color: "#1FFFFFFF"

                            Row {
                                id: chip
                                anchors.centerIn: parent
                                spacing: 6
                                Text { text: modelData.label; color: Theme.textDim; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                                StarIcon {
                                    visible: !!modelData.star
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 14; height: 14
                                    filled: true
                                    fillColor: Theme.accent
                                    strokeColor: Theme.accent
                                    strokeWidth: 1
                                }
                                Text { text: modelData.text; color: modelData.color; font.pixelSize: 15; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                            }
                        }
                    }
                }

                // While browsing episodes: which one, then its synopsis below
                Text {
                    id: epLine
                    Layout.fillWidth: true
                    visible: !!root.focusedEp
                    text: root.focusedEp
                        ? "Episode " + root.focusedEp.number + "  ·  " + (root.focusedEp.title || "")
                        : ""
                    color: Theme.accent
                    font.pixelSize: Math.round(Ui.detailsDescSize * 15 / 17)   // follows Description size
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: root.focusedEp
                        ? (root.focusedEp.overview || "No description for this episode.")
                        : (root.item.description || "No description available.")
                    color: Theme.text
                    font.pixelSize: Math.round(Ui.detailsDescSize)      // Settings > Details > Description size
                    lineHeight: 1.35
                    wrapMode: Text.WordWrap
                    // as many lines as fit (see descRoom), at least 1
                    maximumLineCount: Math.max(1, Math.min(root.isShow ? 3 : 6,
                                                           Math.floor(info.descRoom / info.descLine)))
                    elide: Text.ElideRight
                }
                Row {
                    id: buttonRow
                    Layout.topMargin: 8
                    spacing: 12

                    PillButton {
                        id: playButton
                        primary: true
                        readonly property bool canResume: root.isShow && !!root.item.resume_id && root.item.season > 0
                        playIcon: true
                        text: !root.isShow ? (root.item.progress > 0 ? "Resume" : "Play")
                            : canResume ? "Resume S" + root.item.season + " E" + root.item.episode
                                : "Play S" + (root.currentSeason.number ?? 1) + " E1"
                        readonly property bool hasSomething: !root.isShow || canResume || root.episodes.length > 0
                        opacity: hasSomething ? 1 : 0.5
                        focus: true
                        KeyNavigation.right: favButton                       // CHANGED (was closeButton)
                        Keys.onDownPressed: root.focusCast() || root.focusSeasons() || root.focusEpisodes() || root.focusSimilar()   // CHANGED: cast first
                        onClicked: {
                            if (!root.isShow) { root.playClicked(root.item.resume_id || root.item.content_id); root.close() }
                            else if (playButton.canResume) { root.playClicked(root.item.resume_id); root.close() }
                            else if (playButton.hasSomething) root.playEpisode(root.episodes[0])
                        }
                    }

                                        IconButton {
                        id: favButton
                        anchors.verticalCenter: playButton.verticalCenter
                        hint: root.fav ? "Favorite" : "Add to favorites"
                        on: root.fav
                        // Wrapped in Component so the bindings stay live
                        iconComponent: Component {
                            HeartIcon {
                                width: 24
                                height: 24
                                filled: root.fav
                                fillColor: "#e63946"
                                strokeColor: "#6c757d"
                            }
                        }
                        KeyNavigation.left: playButton
                        KeyNavigation.right: wlButton
                        Keys.onDownPressed: root.focusCast() || root.focusSeasons() || root.focusEpisodes() || root.focusSimilar()   // CHANGED: cast first
                        onClicked: root.favoriteToggled(root.item.content_id, !root.fav)
                    }

                    // Watchlist: bookmark with a plus / a check
                    IconButton {
                        id: wlButton
                        anchors.verticalCenter: playButton.verticalCenter
                        hint: root.wl ? "In watchlist" : "Add to watchlist"
                        on: root.wl
                        iconComponent: Component {
                            WatchlistIcon {
                                width: 24
                                height: 24
                                checked: root.wl
                                fillColor: Theme.accent
                                strokeColor: wlButton.activeFocus ? Theme.bg : Theme.text
                                markColor: Theme.bg
                            }
                        }
                        KeyNavigation.left: favButton
                        KeyNavigation.right: rateButton
                        Keys.onDownPressed: root.focusCast() || root.focusSeasons() || root.focusEpisodes() || root.focusSimilar()   // CHANGED: cast first
                        onClicked: root.watchlistToggled(root.item.content_id, !root.wl)
                    }

                    // Rate: outline star, or filled star + your number once rated
                    IconButton {
                        id: rateButton
                        anchors.verticalCenter: playButton.verticalCenter
                        hint: root.rating > 0 ? "Your rating" : "Rate"
                        on: root.rating > 0
                        iconComponent: Component {
                            Row {
                                spacing: 2
                                StarIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: root.rating > 0 ? 16 : 24
                                    height: width
                                    filled: root.rating > 0
                                    fillColor: Theme.accent
                                    strokeColor: rateButton.activeFocus ? Theme.bg : (root.rating > 0 ? Theme.accent : Theme.text)
                                    strokeWidth: 1.5
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: root.rating > 0
                                    text: root.rating
                                    font.pixelSize: 16
                                    font.bold: true
                                    color: rateButton.activeFocus ? Theme.bg : Theme.accent
                                }
                            }
                        }
                        KeyNavigation.left: wlButton
                        KeyNavigation.right: closeButton
                        Keys.onDownPressed: root.focusCast() || root.focusSeasons() || root.focusEpisodes() || root.focusSimilar()   // CHANGED: cast first
                        onClicked: {
                            detailsPicker.visible = true
                            detailsPicker.start(root.rating)
                        }
                    }
                    PillButton {
                        id: closeButton
                        text: "Back"
                        KeyNavigation.left: rateButton                       // CHANGED (was playButton)
                        Keys.onDownPressed: root.focusCast() || root.focusSeasons() || root.focusEpisodes() || root.focusSimilar()   // CHANGED: cast first
                        onClicked: root.goBack()
                    }
                }

                // NEW: the picker opens under the buttons when you press Rate.
                // Left/Right picks, OK saves, Back/Up cancels. Focus goes back to Rate either way.
                RatingPicker {
                    id: detailsPicker
                    Layout.topMargin: 22          // leaves room for the focused button's hint text
                    visible: false
                    onAccepted: v => {
                        visible = false
                        root.rated(root.item.content_id, v)
                        rateButton.forceActiveFocus(Qt.TabFocusReason)
                    }
                    onCanceled: {
                        visible = false
                        rateButton.forceActiveFocus(Qt.TabFocusReason)
                    }
                }
            }

            // ---- NEW: cast & crew -----------------------------------------------
            // Director (or creator) first, then the cast. Sits under the buttons, outside
            // `info` because the row (5 × 150 px cells) is wider than the info column.
            // Remote: Down from the buttons, Up back to Play, Down on to seasons /
            // episodes / "More like this", OK asks Main.qml for the person page.
            CastRow {
                id: castRow
                anchors.left: parent.left
                anchors.leftMargin: 64
                // Under the buttons, movies and shows alike
                y: info.y + info.height + 28
                people: root.people
                Keys.onUpPressed: playButton.forceActiveFocus(Qt.TabFocusReason)
                Keys.onDownPressed: root.focusSeasons() || root.focusEpisodes() || root.focusSimilar()
                onPersonClicked: p => root.personRequested(p)
            }

            // ---- TV: season tabs + episode cards along the bottom ---------------
            ColumnLayout {
                id: showBlock
                visible: root.isShow
                anchors.left: parent.left
                anchors.leftMargin: 64 - episodeList.edge   // the episode row brings its own edge
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 24                  // CHANGED: no "More like this" peek under it any more
                spacing: 6

                Text {
                    visible: !root.similarTab && (root.seasons.length === 0 || root.episodes.length === 0)   // CHANGED
                    Layout.leftMargin: 16
                    text: root.seasons.length === 0
                        ? (root.seasonsLoaded ? "No seasons found." : "Loading seasons…")
                        : "No episodes for this season yet."
                    color: Theme.textDim
                    font.pixelSize: 16
                }

                // Season tabs (Left/Right picks, Down/OK to episodes, Up to the cast row / buttons)
                // CHANGED: + the pinned "More like this" tab after a divider (final sketch 03, 40–41)
                Item {
                    id: tabsRow
                    Layout.fillWidth: true
                    Layout.leftMargin: episodeList.edge
                    Layout.rightMargin: 64
                    Layout.preferredHeight: Math.round(Ui.seasonTitleSize * 44 / 18)   // Settings > Details > Seasons title size
                    visible: seasonList.count > 0 || similarTabItem.visible

                    ListView {
                        id: seasonList
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        // CHANGED: leaves room for the pinned tab; with many seasons only
                        // this list scrolls (and fades at the cut edge)
                        width: tabsRow.width - (similarTabItem.visible ? similarTabItem.width + 2 * 18 + 1 : 0)
                        visible: count > 0
                        orientation: ListView.Horizontal
                        spacing: 6
                        clip: true
                        model: root.seasons
                        keyNavigationEnabled: true
                        onCurrentIndexChanged: {
                            if (currentIndex >= 0 && currentIndex !== root.seasonIndex)
                                root.seasonIndex = currentIndex
                            positionViewAtIndex(currentIndex, ListView.Contain)
                        }

                        // NEW: leaving the season tabs for the pinned tab, and coming back to them
                        onActiveFocusChanged: if (activeFocus) root.similarTab = false
                        Keys.onRightPressed: event => {
                            if (currentIndex === count - 1 && similarTabItem.visible) {
                                root.similarTab = true
                                similarTabItem.forceActiveFocus(Qt.TabFocusReason)
                            } else event.accepted = false            // the ListView moves
                        }
                        Keys.onUpPressed:     root.focusCast() || playButton.forceActiveFocus(Qt.TabFocusReason)   // CHANGED: cast first
                        Keys.onDownPressed:   root.focusEpisodes() || root.focusSimilar()
                        Keys.onReturnPressed: root.focusEpisodes()
                        Keys.onEnterPressed:  root.focusEpisodes()

                        delegate: Item {
                            id: seasonTab
                            required property var modelData
                            required property int index
                            readonly property bool selected: index === root.seasonIndex && !root.similarTab   // CHANGED
                            readonly property bool focused: selected && seasonList.activeFocus
                            width: seasonLabel.implicitWidth + Math.round(Ui.seasonTitleSize * 28 / 18)
                            height: seasonList.height

                            Rectangle {
                                anchors.fill: parent
                                anchors.bottomMargin: 4
                                radius: height / 2
                                color: seasonTab.focused ? Theme.textStrong : "transparent"
                            }
                            Text {
                                id: seasonLabel
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -2
                                text: seasonTab.modelData.number === 0 ? "Specials" : "Season " + seasonTab.modelData.number
                                color: seasonTab.focused ? Theme.bg : seasonTab.selected ? Theme.textStrong : Theme.textDim
                                font.pixelSize: Math.round(Ui.seasonTitleSize)
                                font.weight: seasonTab.selected ? Font.DemiBold : Font.Normal
                            }
                            // Selected season, when the tabs don't have focus: accent underline
                            Rectangle {
                                visible: seasonTab.selected && !seasonTab.focused
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: seasonLabel.implicitWidth
                                height: 3
                                radius: 1.5
                                color: Theme.accent
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.seasonIndex = seasonTab.index
                            }
                        }
                    }

                    // NEW: fades where the season list is cut off (many seasons)
                    Rectangle {
                        visible: seasonList.visible && !seasonList.atXEnd
                        anchors.right: seasonList.right
                        anchors.top: seasonList.top
                        anchors.bottom: seasonList.bottom
                        width: 48
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "#000F1014" }
                            GradientStop { position: 1.0; color: Theme.bg }
                        }
                    }
                    Rectangle {
                        visible: seasonList.visible && !seasonList.atXBeginning
                        anchors.left: seasonList.left
                        anchors.top: seasonList.top
                        anchors.bottom: seasonList.bottom
                        width: 48
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Theme.bg }
                            GradientStop { position: 1.0; color: "#000F1014" }
                        }
                    }

                    // NEW: divider between the seasons and the pinned tab
                    Rectangle {
                        id: tabDivider
                        visible: seasonList.visible && similarTabItem.visible
                        // right after the last season tab (or the cut edge, with many seasons)
                        x: seasonList.x + Math.min(seasonList.contentWidth, seasonList.width) + 18
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -2
                        width: 1
                        height: Math.round(parent.height * 0.5)
                        color: "#33FFFFFF"
                    }

                    // NEW: the pinned "More like this" tab. Looks like a season tab.
                    // Left back to the last season, Down/OK into the cards, Up to the cast row.
                    Item {
                        id: similarTabItem
                        readonly property bool selected: root.similarTab
                        readonly property bool focused: activeFocus
                        visible: root.similar.length > 0
                        x: seasonList.visible ? tabDivider.x + tabDivider.width + 18 : 0
                        width: similarTabLabel.implicitWidth + Math.round(Ui.seasonTitleSize * 28 / 18)
                        height: parent.height

                        onActiveFocusChanged: if (activeFocus) root.similarTab = true
                        Keys.onLeftPressed: if (seasonList.count > 0) {
                            seasonList.currentIndex = seasonList.count - 1
                            seasonList.forceActiveFocus(Qt.TabFocusReason)
                        }
                        Keys.onUpPressed:     root.focusCast() || playButton.forceActiveFocus(Qt.TabFocusReason)
                        Keys.onDownPressed:   root.focusSimilar()
                        Keys.onReturnPressed: root.focusSimilar()
                        Keys.onEnterPressed:  root.focusSimilar()

                        Rectangle {
                            anchors.fill: parent
                            anchors.bottomMargin: 4
                            radius: height / 2
                            color: similarTabItem.focused ? Theme.textStrong : "transparent"
                        }
                        Text {
                            id: similarTabLabel
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: -2
                            text: "More like this"
                            color: similarTabItem.focused ? Theme.bg : similarTabItem.selected ? Theme.textStrong : Theme.textDim
                            font.pixelSize: Math.round(Ui.seasonTitleSize)
                            font.weight: similarTabItem.selected ? Font.DemiBold : Font.Normal
                        }
                        Rectangle {
                            visible: similarTabItem.selected && !similarTabItem.focused
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: similarTabLabel.implicitWidth
                            height: 3
                            radius: 1.5
                            color: Theme.accent
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { root.similarTab = true; similarTabItem.forceActiveFocus(Qt.TabFocusReason) }
                        }
                    }
                }

                // Episodes of the selected season (Left/Right, OK plays, Up to the tabs).
                // The box clips, so the focused card's scale + ring have room above it.
                // CHANGED: with the "More like this" tab selected, the same box holds those cards.
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: episodeList.cardH * Theme.focusScale + 2 * episodeList.edge + episodeList.textH
                    visible: root.similarTab || episodeList.count > 0
                    clip: true

                    // NEW: where similarRow sits on shows (see "More like this" below)
                    Item {
                        id: similarSlotShow
                        anchors.fill: parent
                        visible: root.similarTab
                    }

                    ListView {
                        id: episodeList
                        visible: !root.similarTab                          // NEW
                        // Settings > Details > Seasons size
                        readonly property real k: Ui.episodeScale
                        readonly property int cardW: Math.round(256 * k)
                        readonly property int cardH: Math.round(144 * k)
                        readonly property int textH: Math.round(46 * k)          // title + runtime under each card
                        readonly property int edge: Math.max(16, Math.ceil(cardW * (Theme.focusScale - 1) / 2) + Theme.focusRing + 2)

                        anchors.fill: parent
                        anchors.topMargin: edge
                        orientation: ListView.Horizontal
                        spacing: 20
                        model: root.episodes
                        keyNavigationEnabled: true
                        highlightRangeMode: ListView.StrictlyEnforceRange   // same fixed focus column as the home rows
                        preferredHighlightBegin: edge
                        preferredHighlightEnd: edge + cardW
                        highlightMoveDuration: 180

                        // New season: put the cursor on the episode being watched (else episode 1).
                        // Later, because the ListView resets currentIndex to 0 after a model change.
                        onModelChanged: Qt.callLater(() => {
                            currentIndex = root.startEpisodeIndex()
                            positionViewAtIndex(currentIndex, ListView.Beginning)
                        })

                        Keys.onUpPressed: root.focusSeasons() || root.focusCast() || playButton.forceActiveFocus(Qt.TabFocusReason)   // CHANGED: cast before buttons
                        // CHANGED: no Down; "More like this" is a tab now, not a row under the episodes
                        Keys.onReturnPressed: if (currentItem) root.playEpisode(currentItem.ep)
                        Keys.onEnterPressed:  if (currentItem) root.playEpisode(currentItem.ep)

                        delegate: Item {
                            id: epCard
                            required property var modelData
                            required property int index
                            readonly property var ep: modelData
                            readonly property bool focused: ListView.isCurrentItem && episodeList.activeFocus
                            readonly property bool watched: (ep.progress || 0) >= 0.95
                            readonly property bool isNext: root.isShow && root.currentSeason.number === root.item.season
                                && ep.number === root.item.episode
                            width: episodeList.cardW
                            height: episodeList.cardH + episodeList.textH
                            z: focused ? 1 : 0

                            Item {
                                id: thumb
                                width: episodeList.cardW
                                height: episodeList.cardH
                                scale: epCard.focused ? Theme.focusScale : 1.0
                                transformOrigin: Item.Center
                                Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }

                                Rectangle {
                                    id: thumbFrame
                                    anchors.fill: parent
                                    radius: 8
                                    color: Theme.surface
                                    clip: true
                                    opacity: epCard.watched && !epCard.focused ? 0.6 : 1

                                    Image {
                                        anchors.fill: parent
                                        source: Theme.img(epCard.ep.still, "w300")
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }

                                    // This episode's own progress: hidden when unstarted or watched
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: 4
                                        color: "#99000000"
                                        visible: (epCard.ep.progress || 0) > 0 && !epCard.watched
                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: parent.width * Math.min(epCard.ep.progress || 0, 1)
                                            color: Theme.accent
                                        }
                                    }
                                }

                                // "Up next" tag on the episode the Resume button would play
                                Rectangle {
                                    visible: epCard.isNext
                                    x: 8; y: 8
                                    width: nextLabel.implicitWidth + 14
                                    height: 22
                                    radius: 5
                                    color: Theme.accent
                                    Text {
                                        id: nextLabel
                                        anchors.centerIn: parent
                                        text: "UP NEXT"
                                        color: Theme.bg
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }

                                // Watched check
                                Rectangle {
                                    visible: epCard.watched
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: 8
                                    width: 24; height: 24; radius: 12
                                    color: "#A6000000"
                                    CheckIcon {
                                        anchors.centerIn: parent
                                        width: 16; height: 16
                                        color: Theme.textStrong
                                    }
                                }

                                // Focus ring
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -Theme.focusRing - 1
                                    radius: thumbFrame.radius + Theme.focusRing
                                    color: "transparent"
                                    border.color: Theme.textStrong
                                    border.width: Theme.focusRing
                                    visible: epCard.focused
                                }
                            }

                            Column {
                                anchors.top: thumb.bottom
                                anchors.topMargin: epCard.focused ? 14 : 8
                                width: parent.width
                                spacing: 2
                                Text {
                                    width: parent.width
                                    text: epCard.ep.number + ".  " + (epCard.ep.title || "")
                                    color: epCard.focused ? Theme.textStrong : Theme.text
                                    font.pixelSize: Math.round(15 * episodeList.k)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: [epCard.ep.runtime > 0 ? epCard.ep.runtime + " min" : null, epCard.ep.airDate || null]
                                        .filter(x => x).join("  ·  ")
                                    color: Theme.textDim
                                    font.pixelSize: Math.round(13 * episodeList.k)
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: { episodeList.currentIndex = epCard.index; root.playEpisode(epCard.ep) }
                            }
                        }
                    }
                }
            }

            // ---- "More like this" -----------------------------------------------
            // CHANGED (final sketches 03 and 05): 16:9 backdrop cards, same size as the episodes.
            // Movies: in place under the cast row, with its own small heading.
            // Shows: inside the episode box while the pinned tab is selected (no heading;
            // the tab is the heading). One row, moved between the two places by `parent`.
            // Remote: Up back to the tab (shows) or the cast row (movies), OK opens that title.
            Item {
                id: similarBlock
                visible: !root.isShow && root.similar.length > 0
                x: 64 - similarRow.edge                   // the row brings its own edge
                width: parent.width - x
                height: similarRow.implicitHeight
                // Pinned to the bottom, with its cards at exactly the height of the cards on a
                // show (and the heading about where the season tabs are)
                readonly property real showCardTop: parent.height - 24
                    - (episodeList.cardH * Theme.focusScale + 2 * episodeList.edge + episodeList.textH)
                    + episodeList.edge
                readonly property real headPart: similarRow.implicitHeight
                    - (similarRow.edge + similarRow.cardH + similarRow.textH)
                y: showCardTop - similarRow.edge - headPart
            }

            SimilarRow {
                id: similarRow
                parent: root.isShow ? similarSlotShow : similarBlock
                anchors.fill: parent
                showHeading: !root.isShow
                cardScale: Ui.episodeScale                // same size as the episode cards
                edge: root.isShow ? episodeList.edge : Theme.focusRing + 2   // shows: line up with the episodes
                model: root.similar
                onShowDetails: data => root.openSimilar(data)
                Keys.onUpPressed: root.isShow
                    ? similarTabItem.forceActiveFocus(Qt.TabFocusReason)
                    : (root.focusCast() || playButton.forceActiveFocus(Qt.TabFocusReason))
            }
        }   // scroller
    }
}
