import QtQuick

// Stand-in for coreClient: one page of rows, and an answer for everything
// Main.qml asks. Searches go to the mock backend.
QtObject {
    id: core
    property var backend: null
    property var titles: [["movie:438631", "Dune"], ["tv:1396", "Breaking Bad"], ["movie:603", "The Matrix"], ["movie:27205", "Inception"]]
        .map(t => ({ content_id: t[0], title: t[1], rowType: "", year: 2010, description: "A description from the stand-in core." }))

    signal searchResultsReceived(int requestId, var results)
    signal gamesReceived(var games)
    signal streamReady(string streamUrl, string id, real pos, string key)
    signal peopleReceived(string id, var people)
    signal personMediaReceived(string id, var catalog)
    signal pageReceived(var catalogs, int page)
    signal categoriesReceived(var categories)
    signal showDetailsReceived(string showId, var seasons)
    signal similarRecommendationReceived(string id, var showInfo)
    signal statusChanged(bool online)
    signal subtitlesReceived(string url, string lang)
    signal skipSegmentsReceived(string id, var segs)
    signal apiKeysChanged()

    function search(type, text, id) { backend.search(type, text, id) }
    property Connections answers: Connections {
        target: core.backend
        function onSearchResultsReceived(requestId, results) { core.searchResultsReceived(requestId, results) }
    }

    function later(answer) { Qt.callLater(answer) }
    function getPage(page) { later(() => pageReceived([{ id: "row", configId: "row", title: "Trending", movies: titles }], page)) }
    function getCategories() { later(() => categoriesReceived([])) }
    function getGames() { later(() => gamesReceived([])) }
    function getShowDetails(id) {
        later(() => showDetailsReceived(id, [{ number: 1, name: "Season 1", episodeCount: 3,
            episodes: [1, 2, 3].map(n => ({ id: id + ":1:" + n, number: n, title: "Episode " + n })) }]))
    }
    function getSimilarRecommendation(id) { later(() => similarRecommendationReceived(id, titles)) }
    function getPeople(id) { later(() => peopleReceived(id, [{ id: "31", name: "Tom Hanks", character: "Himself" }, { id: "525", name: "Christopher Nolan", role: "Director" }])) }
    function getPeopleMedia(id) { later(() => personMediaReceived(id, [{ title: "Acting", movies: titles }])) }
    // The stream takes a moment, so the loading screen can be cancelled
    function play(id, bad) { playing = id; stream.restart() }
    property string playing: ""
    property Timer stream: Timer { interval: 1500; onTriggered: core.streamReady("stand-in", core.playing, 0, "") }

    function logEvents() {}
    function saveProgress() {}
    function getSubtitles() {}
    function gamePlayed() {}
    function favorite() {}
    function watchlist() {}
    function rate() {}
    function addMediaManually() {}
    function saveCategory() {}
    function deleteCategory() {}
    function reorderCategories() {}
    function rescanGames() {}
    function setGameFavorite() {}
    function loadApiKeys() {}

    Component.onCompleted: later(() => statusChanged(true))
}
