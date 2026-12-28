import QtQuick
import "SearchIds.js" as Ids

// Everything about a search except how it looks: when to ask, which answers to
// trust, and what state the page is in. SearchPage only shows what this says.
//
// The backend is any object with
//   signal searchResultsReceived(int requestId, list results)
//   search(type, text, id)
//
// An answer is used only if it is
//   - newer than the last filter change, clear or close   (> floorId)
//   - newer than the results already on screen            (> shownId)
//   - for a request that was really sent from here        (<= latestId)
// So while you type "batman", the answer for "bat" may fill the screen as long
// as nothing newer has, and it can never replace the answer for "batman".
//
// Changing the filter with the same text uses what is already here: a filter
// that was answered before is not asked again, and one that wasn't starts with
// the matching part of a wider answer while its own is fetched.
Item {
    id: root
    visible: false

    property var backend: null
    property string text: ""
    property string filter: "multi"          // multi | media | movie | tv | person
    property int debounceMs: 300
    property int timeoutMs: 10000

    property var results: []                 // [{ key, kind, type, id, title, year, image, raw }]
    property bool waiting: false             // the latest request has no answer yet
    property bool failed: false              // ...and it has had timeoutMs to give one

    readonly property string query: text.trim()
    readonly property bool busy: waiting || debounce.running
    // idle: nothing typed. results: something to show, perhaps with newer ones on the way.
    readonly property string status: query === "" ? "idle"
        : results.length > 0 ? "results"
        : failed ? "error"
        : busy ? "loading" : "empty"

    // Request numbers are always compared as numbers
    property int latestId: 0
    property int shownId: 0
    property int floorId: 0
    property string sentQuery: ""
    property string shownQuery: ""           // what the results on screen are for
    property var asked: ({})                 // request number -> its text, while it may still be answered

    property var answers: ({})               // filter -> its results, all for answersQuery
    property string answersQuery: ""
    property bool preview: false             // results are part of a wider filter's answer
    // Fetching the rest of a preview: nothing to tell the user about
    readonly property bool silent: preview && query === shownQuery

    // On query, not on text: query is bound to text, and still has its old value in onTextChanged
    onQueryChanged: {
        if (query === "") { reset(); return }
        // A letter typed and removed again: already asked
        if (query === sentQuery && !failed) { debounce.stop(); return }
        failed = false
        debounce.restart()
    }

    function setFilter(f) {
        if (f === filter) return
        filter = f
        floorId = latestId                   // whatever was asked before is for another filter
        const known = answersQuery === query ? answers : {}
        if (query !== "" && known[f]) {
            debounce.stop()
            timeout.stop()
            waiting = false
            failed = false
            sentQuery = query
            show(known[f], query, false)
            return
        }
        const wider = (f === "movie" || f === "tv") && known.media || known.multi || []
        show(wider.filter(r => belongs(r, f)), query, true)
        if (query !== "") send()
    }
    function belongs(r, f) { return f === "multi" || r.kind === f || (r.kind === "media" && r.type === f) }
    function show(list, forQuery, isPreview) {
        shownQuery = forQuery
        preview = isPreview && list.length > 0
        results = list
    }

    function retry() { if (query !== "") send() }

    // Skip the typing delay (Enter)
    function searchNow() { if (debounce.running) send() }

    function close() {
        text = ""
        reset()
        filter = "multi"
    }

    function reset() {
        debounce.stop()
        timeout.stop()
        floorId = latestId                   // late answers are ignored from here
        sentQuery = ""
        asked = {}
        answers = {}
        answersQuery = ""
        show([], "", false)
        waiting = false
        failed = false
    }

    function send() {
        debounce.stop()
        latestId = Ids.next()
        sentQuery = query
        asked[latestId] = query
        failed = false
        waiting = true
        timeout.restart()
        if (backend) backend.search(filter, query, String(latestId))
        else console.warn("Search: no backend set")
    }

    function receive(requestId, list) {
        const id = Number(requestId)
        if (!(id > floorId && id > shownId && id <= latestId)) {
            console.debug("Search: discarding answer", id, "(shown:", shownId, "latest:", latestId, "ignored up to:", floorId + ")")
            return
        }
        shownId = id
        const forQuery = asked[id] || ""
        for (const old of Object.keys(asked)) if (Number(old) <= id) delete asked[old]
        if (id === latestId) {
            timeout.stop()
            waiting = false
            failed = false
        }
        const found = Array.from(list || []).map(normalise).filter(r => r !== null)
        if (forQuery !== answersQuery) {
            answers = {}
            answersQuery = forQuery
        }
        answers[filter] = found
        show(found, forQuery, false)
    }

    // One shape for both kinds, with every id as text. A result without an id
    // can't be opened, so it isn't shown.
    function normalise(r) {
        const str = v => v === undefined || v === null ? "" : String(v)
        if (!r) return null
        const person = r.kind === "person"
        const id = str(person ? r.id : r.tmdbId)
        if ((!person && r.kind !== "media") || id === "") {
            console.warn("Search: skipping a result without a known kind or id")
            return null
        }
        const type = person ? "" : str(r.type)
        return {
            key: r.kind + ":" + type + ":" + id,
            kind: r.kind,
            type: type,
            id: id,
            title: str(person ? r.name : r.title) || (person ? "Unknown name" : "Untitled"),
            year: person || !Number(r.year) ? "" : str(r.year),
            image: str(person ? r.imgPath : r.poster),
            raw: r                           // as the backend sent it
        }
    }

    Timer { id: debounce; interval: root.debounceMs; onTriggered: root.send() }
    Timer {
        id: timeout
        interval: root.timeoutMs
        onTriggered: {
            root.waiting = false
            root.failed = !debounce.running      // already typing something newer: that one decides
        }
    }
    Connections {
        target: root.backend
        function onSearchResultsReceived(requestId, results) { root.receive(requestId, results) }
    }
}
