import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import FrandsenTV.Media 1.0
import FrandsenTV.Games 1.0    // Games library, from the core

import "components" as Components
import "views" as Views
import "pages" as Pages


ApplicationWindow {
    Component.onCompleted: homePage.forceActiveFocus()
    id: root
    visible: true
    width: 1280
    height: 720
    color: "#0F1014"

    // Start fullscreen like a TV app; F11 toggles it while developing
    visibility: Window.FullScreen
    Shortcut {
        sequence: "F11"
        onActivated: root.visibility = (root.visibility === Window.FullScreen) ? Window.Windowed : Window.FullScreen
    }

    property var movies: []
    // Games library, from the core
    property var games: []
    property bool gamesScanning: false

    GameLauncher {
        id: gameLauncher
        onFinished: (gameId, seconds) => coreClient.gamePlayed(gameId, seconds)
    }
    // Controller = remote in every menu; off while a game has the pad
    GamepadNav {
        active: !gameLauncher.running
        onQuitRequested: gameLauncher.stop()
    }
    property int currentPage: 0
    property bool connectedToCore: false
    property bool isPlayingVideo: false
    property var pageFetchedAt: ({})          // page -> Date.now() of the last answer
    readonly property int pageMaxAgeMs: 5 * 60 * 1000


    property var pendingEvents: []

    function queueEvent(e) {
        e.page = root.currentPage
        pendingEvents.push(e)
    }
    function flushEvents() {
        if (pendingEvents.length === 0) return
        coreClient.logEvents(pendingEvents)
        pendingEvents = []
    }
    Timer {
        interval: 5000
        repeat: true
        running: true
        onTriggered: root.flushEvents()
    }
    // Focus back to what is showing under a popup, the player or the loading screen
    function focusPage() {
        if (searchPage.visible) searchPage.forceActiveFocus()
        else if (pageLoader.item) pageLoader.item.forceActiveFocus()
        else navBar.forceActiveFocus()
    }
    function pageItem(i) { return [homePage, tvPage, moviesPage][i] || null }

    function requestPage(page, force) {
        const age = Date.now() - (root.pageFetchedAt[page] || 0)
        if (force || age > root.pageMaxAgeMs) coreClient.getPage(page)
    }

    // Play flow:  play -> loading -> streamReady (matches) -> player
    //             play -> loading -> Back -> page; a late streamReady is discarded
    property string pendingStreamId: ""
    // Seasons (with episodes) per show, kept from every show-details answer,
    // so the player can find the next episode after the details page is closed
    property var showSeasons: ({})
    // The movie/show that requestPlay was last asked for (reused by "Next episode")
    property var playingItem: null

    // Copies the user switched away from, per episode id. Sent with every play.
    property var badStreams: ({})
    property real retryPosition: -1     // resume point after a switch, -1 = core's pos

    // "tv:283319:1:3" -> "tv:283319:1:4", or after a season's last episode the
    // first episode of the next season. "" for movies, the series finale, an
    // episode that hasn't aired yet, or a show whose seasons haven't arrived.
    function nextEpisodeId(id) {
        const p = String(id).split(":")
        if (p[0] !== "tv" || p.length !== 4) return ""
        const seasons = root.showSeasons["tv:" + p[1]]
        if (!seasons) return ""
        const s = Number(p[2]), e = Number(p[3])
        const today = new Date().toISOString().slice(0, 10)
        const aired = ep => !ep.airDate || ep.airDate <= today
        const byNumber = (a, b) => a.number - b.number

        // Same season
        const cur = seasons.find(x => x.number === s)
        const curEps = (cur && cur.episodes) || []
        const later = curEps.filter(x => x.number > e).sort(byNumber)
        if (later.length) return aired(later[0]) ? later[0].id : ""
        if (cur && curEps.length === 0 && e < cur.episodeCount)   // episodes not loaded
            return ["tv", p[1], s, e + 1].join(":")

        // Next season (Specials, season 0, don't run on into season 1)
        if (s === 0) return ""
        const next = seasons.filter(x => x.number > s).sort(byNumber)[0]
        if (!next) return ""
        const nextEps = (next.episodes || []).slice().sort(byNumber)
        if (nextEps.length) return aired(nextEps[0]) ? nextEps[0].id : ""
        return next.episodeCount > 0 ? ["tv", p[1], next.number, 1].join(":") : ""
    }

    // "Next episode" in the player: stop this one, then the normal play flow
    // (loading screen -> streamReady -> player) for the next one
    function playNext() {
        const id = root.nextEpisodeId(playerView.currentId)
        if (!id) return
        const title = playerView.title || (root.playingItem ? root.playingItem.title : "")
        playerView.stopPlayback()
        root.isPlayingVideo = false
        root.requestPlay(id, title, root.playingItem)
    }
    function switchStream() {
        const id = playerView.currentId, key = playerView.streamKey
        if (!id || !key) {
            return
        }
        const copy = Object.assign({}, root.badStreams)
        copy[id] = (copy[id] || []).concat([key])
        root.badStreams = copy
        const title = playerView.title || (root.playingItem ? root.playingItem.title : "")
        playerView.stopPlayback()
        root.retryPosition = Math.max(0, playerView.lastPosition - 5)
        root.isPlayingVideo = false
        root.requestPlay(id, title, root.playingItem)
    }
    property string pendingTitle: ""
    property string pendingSubtitle: ""

    // "tv:283319:1:3" -> "S1-E3: Episode name" (just "S1-E3" if the name isn't known). Movies -> ""
    function episodeLine(id) {
        const p = String(id).split(":")
        if (p[0] !== "tv" || p.length !== 4) return ""
        const s = Number(p[2]), e = Number(p[3])
        let name = ""
        const season = (root.showSeasons["tv:" + p[1]] || []).find(x => x.number === s)
        const ep = season && (season.episodes || []).find(x => x.number === e)
        if (ep && ep.title) name = ep.title
        return "S" + s + "-E" + e + (name ? ": " + name : "")
    }

    function requestPlay(id, title, item) {
        if (!id) return
        root.playingItem = item || null
        // Started from a home-page card: fetch the seasons so "Next episode" can work
        const parts = String(id).split(":")
        if (parts[0] === "tv" && parts.length === 4 && !root.showSeasons["tv:" + parts[1]])
            coreClient.getShowDetails("tv:" + parts[1])
        root.pendingTitle = title || ""
        root.pendingSubtitle = root.episodeLine(id)
        details.close()
        root.pendingStreamId = id

        loadingOverlay.start(title, item)
        root.flushEvents()
        coreClient.play(id, root.badStreams[id] || [])

    }
        property var userState: ({})

    function setUserState(item, changes) {
        const id = item.content_id
        const cur = root.userState[id] || { favorite: !!item.favorite,
                                             watchlist: !!item.watchlist,
                                             rating: item.rating || 0 }
        const next = Object.assign({}, root.userState)
        next[id] = Object.assign({}, cur, changes)
        root.userState = next
    }
    function setFavorite(item, on) {
        coreClient.favorite(item.content_id, on)
        setUserState(item, { favorite: on })
    }
    function setWatchlist(item, on) {
        coreClient.watchlist(item.content_id, on)
        setUserState(item, { watchlist: on })
    }
    function setRating(item, rating) {
        coreClient.rate(item.content_id, rating)
        setUserState(item, { rating: rating })
    }

    // While a video plays, the player owns the remote: close every popup and
    // move focus there. (The page below is also disabled, see the ColumnLayout.)
    onIsPlayingVideoChanged: if (isPlayingVideo) {
        details.close()
        personPage.close()                 // NEW
        quickMenu.close()
        roomPanel.close()
        categoryEditor.close()
        categoryManager.close()
        playerView.takeFocus()
    }

    // Catalogs cached per page index: { 0: [...], 2: [...] }
    property var catalogsByPage: ({})
    readonly property var currentCatalogs: catalogsByPage[currentPage] || []
    property var lastPageJson: ({})

    // Saved CategoryViews, as sent by the core (used by "Manage rows")
    property var categories: []

    // "Add row" opens the category editor; the TV Shows tab preselects "tv",
    // and the new row is put on the current tab
    // page: which page "Show on" starts with (defaults to the current tab)
    function addCategoryRow(page) {
        const p = (page === undefined || page < 0) ? root.currentPage : page
        categoryEditor.openNew(p === 1 ? "tv" : "movie", p)
    }

    // After any change: refresh the saved list and the page that is showing
    function refreshCategories() {
        coreClient.getCategories()
        coreClient.getPage(root.currentPage)
    }

    property bool returnToManager: false   // reopen "Manage rows" after editing from it
    Components.ManualAddButton {
        id: manualAddButton
        width: 0; height: 0
        visible: !root.isPlayingVideo

        onAddRequested: (categoryId, stremioId) => {
            console.log("Manual add", stremioId, "->", categoryId)
            coreClient.addMediaManually(categoryId, stremioId)
            coreClient.getPage(root.currentPage)   // show it right away
        }
    }
    Components.CategoryEditor {
        id: categoryEditor
        categories: root.categories
        onSaved: category => {
            console.log("Saving category:", JSON.stringify(category))
            coreClient.saveCategory(category)
            root.refreshCategories()
        }
        onDeleteRequested: id => {
            coreClient.deleteCategory(id)
            root.refreshCategories()
        }
        onClosed: {
            if (root.returnToManager) { root.returnToManager = false; categoryManager.openManager(categoryManager.selectedPage) }
            else if (pageLoader.item) pageLoader.item.forceActiveFocus()
        }
    }

    Components.CategoryManager {
        id: categoryManager
        categories: root.categories
        onToggleRequested: category => {
            coreClient.saveCategory(category)
            root.refreshCategories()
        }
        onEditRequested: category => {
            root.returnToManager = true
            categoryEditor.openEdit(category)
        }
        onDeleteRequested: id => {
            coreClient.deleteCategory(id)
            root.refreshCategories()
        }
        onNewRequested: {
            root.returnToManager = true
            root.addCategoryRow(categoryManager.selectedPage)   // the page filtered on in Manage rows
        }
        onReorderRequested: (page, ids) => {
            console.log("Reordering page", page, ids)
            coreClient.reorderCategories(page, ids)
            root.refreshCategories()
        }
        onClosed: if (!categoryEditor.opened && !root.returnToManager && pageLoader.item)
            pageLoader.item.forceActiveFocus()
    }

    // PlayerView Component (overlaid on top of UI when active)
    Views.PlayerView {
        id: playerView
        nextEpisodeId: root.nextEpisodeId(playerView.currentId)
        onPlayNextRequested: root.playNext()
        onSwitchStreamRequested: root.switchStream()
        anchors.fill: parent
        visible: root.isPlayingVideo
        z: root.isPlayingVideo ? 100 : -1
        onClosed: {
            root.isPlayingVideo = false
            // Progress changed: refetch this page now, the others when you open them
            root.pageFetchedAt = ({})
            if (root.currentPage <= 2) root.requestPage(root.currentPage, true)
            if (youtubeView.visible) youtubeView.resume()
            else root.focusPage()
        }
    }

    // DR TV website as an app (no ads to block; uses its own sign-in storage)


    // Full-screen YouTube (TV interface, ads stripped). Kept alive when closed so it reopens instantly.
    Views.YouTubeView {
        id: youtubeView
        anchors.fill: parent
        z: 50
        onClosed: pageLoader.item ? pageLoader.item.forceActiveFocus() : navBar.forceActiveFocus()
        onPlayInMpv: (url, id) => {
            playerView.title = ""
            playerView.subtitle = ""
            root.isPlayingVideo = true
            playerView.open(url, id)
        }
    }
    Views.WordleView {
        id: wordleView
        anchors.fill: parent
        z: 50
        onClosed: pageLoader.item ? pageLoader.item.forceActiveFocus() : navBar.forceActiveFocus()

    }
    Views.JetPunkView {
        id: jetpunkView
        anchors.fill: parent
        z: 50
        onClosed: pageLoader.item ? pageLoader.item.forceActiveFocus() : navBar.forceActiveFocus()

    }

    // Search: opened from the top bar, over the page. Details, the person page, the loading
    // screen and the player open on top of it, and Back from them lands on the same result.
    Pages.SearchPage {
        id: searchPage
        anchors.fill: parent
        z: 50
        enabled: visible && !root.isPlayingVideo && !loadingOverlay.visible
        backend: coreClient
        onClosed: navBar.focusSearch()
        onResultSelected: (kind, type, id) => {
            if (kind === "person")
                personPage.show(Object.assign({}, chosen, { id: id }))
            else
                details.show(Object.assign({}, chosen, { content_id: (type || "movie") + ":" + id }))
        }
    }

    Components.MovieDetails {
        id: details
        onPlayClicked: id => root.requestPlay(id, details.item.title, details.item)
        // The popup asks for what each title needs (from a page or from "More like this")
        onDataRequested: (id, wantSeasons, wantSimilar, wantPeople) => {
            if (wantSeasons) coreClient.getShowDetails(id)
            if (wantSimilar) coreClient.getSimilarRecommendation(id)
            if (wantPeople) coreClient.getPeople(id)
        }
        onClosed: {
            if (root.isPlayingVideo) playerView.takeFocus()
            // Back to a person opened from search: closing hands the focus to the results below it
            else if (personPage.visible) personPage.contentItem.forceActiveFocus()
        }
        userState: root.userState
        onFavoriteToggled: (id, on) => root.setFavorite(details.item, on)
        onWatchlistToggled: (id, on) => root.setWatchlist(details.item, on)
        onRated: (id, rating) => root.setRating(details.item, rating)
        // NEW: OK on someone in the cast & crew row
        onPersonRequested: p => personPage.show(p)
        onPersonReturnRequested: s => personPage.restore(s)
    }

        Components.PersonPage {
            id: personPage
            property var pendingTitle: null
            property var pendingState: null
            onMediaRequested: id => coreClient.getPeopleMedia(id)
            onTitleRequested: data => { pendingTitle = data; pendingState = saveState(); close() }
            onBackRequested: { pendingTitle = null; close() }
            onClosed: {
                if (root.isPlayingVideo) return
                if (pendingTitle) {
                    const d = pendingTitle, st = pendingState
                    pendingTitle = null; pendingState = null
                    details.openFromPerson(d, st)
                } else if (details.visible) details.focusCast()
                else root.focusPage()
            }
        }
    Components.QuickMenu {
        id: quickMenu
        onPlay: item => root.requestPlay(item.resume_id || item.content_id, item.title, item)
        onDetails: item => details.show(item)
        onFavoriteToggled: (id, on) => root.setFavorite(quickMenu.item, on)
        onWatchlistToggled: (id, on) => root.setWatchlist(quickMenu.item, on)
        onRated: (id, rating) => root.setRating(quickMenu.item, rating)
        // Same guard as details: if a video started from the menu, don't hand focus to the card
        onClosed: if (root.isPlayingVideo) playerView.takeFocus()
    }
    // Gear in the top bar: per-page settings (saved, applied live)
    Components.SettingsScreen {
        id: settingsPanel
        manager: coreClient
        property int rowsPage: -2          // page to open after closing, -2 = none (-1 is "All rows")

        onOpened: coreClient.loadApiKeys()
        onRowsRequested: page => {
            coreClient.getCategories()
            rowsPage = page                // opened in onClosed
        }
        onClosed: {
            if (rowsPage === -2) { navBar.forceActiveFocus(); return }
            const page = rowsPage
            rowsPage = -2
            Qt.callLater(() => categoryManager.openManager(page))
        }
    }
    // Bulb in the top bar: lights and air purifier. "roomControl" is C++, see room/README.md.
    Components.RoomPanel {
        id: roomPanel
        control: typeof roomControl !== "undefined" ? roomControl : null
        onClosed: root.isPlayingVideo ? playerView.takeFocus() : navBar.focusRoom()
    }
    Components.LoadingOverlay {
        id: loadingOverlay
        onCancelled: {
            root.pendingStreamId = ""          // whatever arrives now gets discarded
            root.retryPosition = -1
            root.focusPage()
        }
    }

    Connections {
        target: coreClient
        function onGamesReceived(games) {
            root.games = games
            root.gamesScanning = false
        }

        function onStreamReady(streamUrl, id, pos, key) {
            // "No streams": the core answers with an empty URL and (today) no id
            // either. Treat it as the answer for whatever we're waiting on; an
            // empty answer with someone else's id is still discarded below.
            if (!streamUrl && root.pendingStreamId && (!id || id === root.pendingStreamId)) {
                console.log("No streams for", root.pendingStreamId)
                root.pendingStreamId = ""
                root.retryPosition = -1
                loadingOverlay.fail()       // Back closes it; onCancelled puts focus back on the page
                return
            }
            if (!root.pendingStreamId || id !== root.pendingStreamId) {
                console.log("Discarding stream for", id, "(waiting for:", root.pendingStreamId || "nothing", ")")
                return
            }
            root.pendingStreamId = ""
            loadingOverlay.finish()
            root.isPlayingVideo = true   // show first, so the GL context exists
            playerView.title = root.pendingTitle
            playerView.subtitle = root.pendingSubtitle
            const startAt = root.retryPosition >= 0 ? root.retryPosition : pos
            root.retryPosition = -1
            playerView.open(streamUrl, id, startAt, 0, key)   // or aid instead of 0
            //playerView.open("file:///home/LHF/CLionProjects/FrandsenTV/Big_Buck_Bunny_1080_10s_1MB.mp4")
            //playerView.open("av://lavfi:testsrc2=size=1280x720:rate=30")
        }


        function onPeopleReceived(id, people) {
            details.setPeople(id, people)
        }
        // NEW: the person page's titles (ResponseGetPeopleMedia)
        function onPersonMediaReceived(id, catalog) {
            console.log("personMediaReceived")
            console.log(id)
            console.log(catalog)

            personPage.setMedias(id, catalog)
        }

        function onPageReceived(catalogs, page) {
            root.pageFetchedAt[page] = Date.now()
            const rows = []
            for (let i = 0; i < catalogs.length; ++i) {
                const id = catalogs[i].id || ""
                const empty = !catalogs[i].movies || catalogs[i].movies.length === 0
                if (empty && id.indexOf("builtin:top10:") !== 0) continue
                rows.push({
                    id: id,
                    title: catalogs[i].title,
                    configId: catalogs[i].configId || id,
                    rowKey:   catalogs[i].rowKey   || id,
                    rowType:  catalogs[i].rowType  || "",
                    catalog:  catalogs[i].movies || []
                })
            }
            const json = JSON.stringify(rows)
            if (json === root.lastPageJson[page]) return        // same rows: keep every delegate
            root.lastPageJson[page] = json
            const p = root.pageItem(page)
            if (p) {
                p.catalogs = rows
            }
        }

        function onCategoriesReceived(categories) {
            root.categories = categories
        }

        // Seasons + episodes for the show open in the details popup
        // Seasons + episodes for a show: kept for "Next episode", and shown in
        // the details popup if it is open on that show
        function onShowDetailsReceived(showId, seasons) {
            const copy = Object.assign({}, root.showSeasons)
            copy[showId] = seasons
            root.showSeasons = copy          // new object, so the player's binding updates
            details.setShow(showId, seasons)
        }
        function onSimilarRecommendationReceived(id, showInfo) {
            console.log("similar for", id, "open:", details.item.content_id, "count:", showInfo.length,
                "first:", JSON.stringify(showInfo[0]))
            details.setSimilar(id, showInfo)
        }

        function onStatusChanged(online) {
            root.connectedToCore = online
            if (!online) return
            coreClient.getCategories()
            coreClient.getGames()
            coreClient.getPage(root.currentPage)
            // the others a little later, so the first page isn't held up behind them
            Qt.callLater(() => [0, 1, 2].forEach(p => { if (p !== root.currentPage) coreClient.getPage(p) }))
        }
    }

    // UI Layout hidden during video playback
    // The nav bar floats over the page, so the page's backdrop runs behind it (sketch A)
    Item {
        anchors.fill: parent
        visible: !root.isPlayingVideo
        // Disabled while loading or playing: disabled items cannot take focus or keys, so the
        // details popup handing focus back to its card cannot steal the remote
        enabled: !root.isPlayingVideo && !loadingOverlay.visible

        Components.NavigationBar {
            id: navBar
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            z: 1
            currentPage: root.currentPage
            connectedToCore: root.connectedToCore
            onPageSelected: page => {
                root.flushEvents()
                root.currentPage = page
                if (page <= 2) root.requestPage(page, false)
            }
            onExitDown: if (pageLoader.item) pageLoader.item.forceActiveFocus()
            onEditRowsRequested: {
                coreClient.getCategories()
                categoryManager.openManager(root.currentPage <= 2 ? root.currentPage : -1)
            }
            onManualAddRequested: manualAddButton.openPopup()
            onSettingsRequested: settingsPanel.openPanel()
            onSearchRequested: searchPage.open()
            showRoom: roomPanel.control !== null
            onRoomRequested: roomPanel.open()


        }

        function onExitUp() { navBar.forceActiveFocus() }

        StackLayout {
            id: pages
            anchors.fill: parent
            currentIndex: root.currentPage

            Pages.EntertainmentPage {
                id: homePage
                pageTitle: "Home"
                userState: root.userState
                categories: root.categories
            }
            Pages.EntertainmentPage {
                id: tvPage
                pageTitle: "TV Shows"
                userState: root.userState
                categories: root.categories

            }
            Pages.EntertainmentPage {
                id: moviesPage
                pageTitle: "Movies"
                userState: root.userState
                categories: root.categories

            }
            // Apps/Games: created the first time they're opened, then kept.
            // (StackLayout sizes its children, so the Loaders sit inside a plain Item.)
            Item {
                Loader {
                    id: appsLoader
                    anchors.fill: parent
                    anchors.topMargin: navBar.height
                    active: root.currentPage === 3 || item !== null
                    source: "pages/AppsPage.qml"
                }
            }
            Item {
                Loader {
                    id: gamesLoader
                    anchors.fill: parent
                    anchors.topMargin: navBar.height
                    active: root.currentPage === 4 || item !== null
                    source: "pages/GamesPage.qml"
                    onLoaded: {
                        item.launcher = gameLauncher
                        item.games = Qt.binding(() => root.games)
                        item.scanning = Qt.binding(() => root.gamesScanning)
                        if (item && item.hasOwnProperty("userState"))
                            item.userState = Qt.binding(() => root.userState)
                        if (item && item.hasOwnProperty("categories"))
                            item.categories = Qt.binding(() => root.categories)
                    }
                }
            }
        }

        // The rest of Main.qml keeps calling pageLoader.item; this makes it mean
        // "the page that's showing now"
        QtObject {
            id: pageLoader
            readonly property var item:
                [homePage, tvPage, moviesPage, appsLoader.item, gamesLoader.item][root.currentPage] || null
        }

        // Focus the new page when the tab changes (this used to happen in onLoaded)
        Connections {
            target: root
            function onCurrentPageChanged() {
                if (!navBar.activeFocus && pageLoader.item) pageLoader.item.forceActiveFocus()

            }
        }

        // Your old Connections, once for each of the 5 pages
        Instantiator {
            model: 5
            delegate: Connections {
                target: [homePage, tvPage, moviesPage, appsLoader.item, gamesLoader.item][index] || null
                ignoreUnknownSignals: true
                function onExitUp() { navBar.forceActiveFocus() }
                function onPlayMovie(movieId) {
                    console.log("Playing movie:", movieId)
                    root.requestPlay(movieId)
                }
                function onRescanRequested() {
                    root.gamesScanning = true
                    coreClient.rescanGames()
                }
                function onFavoriteToggled(gameId, favorite) {
                    coreClient.setGameFavorite(gameId, favorite)
                }
                function onShowDetails(item) {
                    if (root.isPlayingVideo || loadingOverlay.opened) return
                    details.show(item)

                }
                function onRowEvent(e) {
                    root.queueEvent(e)
                }
                function onMenuRequested(item) {
                    if (root.isPlayingVideo || loadingOverlay.opened) return     // key leaked: ignore
                    quickMenu.openFor(item, root.userState[item.content_id])
                }
                function onOpenApp(appId) {
                    if (appId === "youtube") youtubeView.open()
                    else if (appId === "wordle") wordleView.open()
                    else if (appId === "jetpunk") jetpunkView.open()
                }
                function onAddRow() { root.addCategoryRow() }
                function onManageRows() {
                    coreClient.getCategories()
                    categoryManager.openManager(root.currentPage <= 2 ? root.currentPage : -1)
                }
                function onRowSwitchPicked(newView, needsPage) {
                    root.categories = root.categories.map(c => c.id === newView.id ? newView : c)
                    coreClient.saveCategory(newView)
                    if (needsPage)
                        coreClient.getPage(root.currentPage)
                }
            }
        }
    }
}
