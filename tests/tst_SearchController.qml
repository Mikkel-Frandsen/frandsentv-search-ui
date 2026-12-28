import QtQuick
import QtTest
import "../components/search" as Search

// The request rules: numbering, late and out-of-order answers, timeout, retry.
TestCase {
    id: test
    name: "SearchController"
    when: windowShown

    QtObject {
        id: fake
        property var calls: []
        signal searchResultsReceived(int requestId, var results)
        function search(type, text, id) { calls.push({ type: type, text: text, id: id }) }
        function answer(id, title) { searchResultsReceived(id, title ? [test.movie(1, title)] : []) }
    }
    Component { id: factory; Search.SearchController { backend: fake; debounceMs: 20; timeoutMs: 300 } }
    property var c: null

    function movie(id, title) { return { kind: "media", type: "movie", tmdbId: id, title: title } }
    function init() { fake.calls = []; c = createTemporaryObject(factory, test) }
    function last() { return Number(fake.calls[fake.calls.length - 1].id) }
    function ask(text) {
        const n = fake.calls.length
        c.text = text
        tryVerify(() => fake.calls.length === n + 1)
        return last()
    }
    function shuffled(list) {
        const from = list.slice(), out = []
        while (from.length) out.push(from.splice(Math.floor(Math.random() * from.length), 1)[0])
        return out
    }
    function shown() { return c.results.map(r => r.title).join() }

    function test_waitsForAPauseInTyping() {
        c.text = "b"; c.text = "ba"; c.text = "bat"
        compare(fake.calls.length, 0)
        compare(c.status, "loading")
        tryCompare(fake.calls, "length", 1)
        compare(fake.calls[0].text, "bat")
        compare(fake.calls[0].type, "multi")
        compare(typeof fake.calls[0].id, "string")
    }
    function test_numbersKeepCountingInANewPage() {
        const first = ask("one")
        c.close()
        compare(ask("two"), first + 1)
        c = createTemporaryObject(factory, test)
        compare(ask("three"), first + 2)
    }
    function test_olderAnswerNeverReplacesNewer() {
        const a = ask("bat"), b = ask("batman")
        fake.answer(b, "new")
        fake.answer(a, "old")
        compare(shown(), "new")
        compare(c.waiting, false)
    }
    function test_olderAnswerMayShowUntilNewerArrives() {
        const a = ask("bat"), b = ask("batman")
        fake.answer(a, "old")
        compare(shown(), "old")
        compare(c.waiting, true)             // the latest one is still out
        fake.answer(b, "new")
        compare(shown(), "new")
        compare(c.waiting, false)
    }
    function test_numbersAreNotComparedAsText() {
        while (ask("x" + fake.calls.length) % 10 !== 9) {}
        const nine = last(), ten = ask("ten")
        fake.searchResultsReceived(String(ten), [movie(1, "ten")])
        fake.searchResultsReceived(String(nine), [movie(1, "nine")])
        compare(shown(), "ten")
    }
    function test_anyOrderEndsOnTheLatest() {
        for (let round = 0; round < 20; ++round) {
            const ids = []
            for (let i = 0; i < 5; ++i) { c.text = "r" + round + i; c.searchNow(); ids.push(last()) }
            let newest = 0
            for (const id of shuffled(ids)) {
                fake.answer(id, String(id))
                newest = Math.max(newest, id)
                compare(shown(), String(newest))
            }
            compare(newest, ids[4])
            compare(c.waiting, false)
        }
    }
    function test_filterChangeSearchesAgainAndDropsOldAnswers() {
        const a = ask("bat")
        c.setFilter("person")
        compare(fake.calls.length, 2)     // at once, without the typing delay
        compare(fake.calls[1].type, "person")
        fake.answer(a, "old filter")
        compare(shown(), "")
        fake.answer(last(), "right filter")
        compare(shown(), "right filter")
        c.setFilter("person")
        compare(fake.calls.length, 2)
    }
    function mixed() {
        return [movie(1, "Film"), { kind: "person", id: 2, name: "Actor" }, { kind: "media", type: "tv", tmdbId: 3, title: "Show" }]
    }
    function test_filterShowsPartOfAllWhileFetching() {
        fake.searchResultsReceived(ask("pasta"), mixed())
        for (const [filter, part] of [["movie", "Film"], ["tv", "Show"], ["person", "Actor"], ["media", "Film,Show"]]) {
            const n = fake.calls.length
            c.setFilter(filter)
            compare(shown(), part)
            compare(fake.calls.length, n + 1)
            compare(fake.calls[n].type, filter)
            compare(c.silent, true)
        }
        fake.searchResultsReceived(last(), [movie(1, "Film"), movie(4, "Film 2")])
        compare(shown(), "Film,Film 2")
        compare(c.silent, false)
    }
    function test_filterAnsweredBeforeIsNotAskedAgain() {
        fake.searchResultsReceived(ask("pasta"), mixed())
        c.setFilter("person")
        const late = last()
        c.setFilter("multi")
        compare(shown(), "Film,Actor,Show")
        compare(c.waiting, false)
        fake.answer(late, "late")                // for People, which is no longer shown
        compare(shown(), "Film,Actor,Show")
        wait(400)                                // no delayed search, no timeout
        compare(fake.calls.length, 2)
        compare(c.failed, false)
    }
    function test_filterAfterNewTextDoesNotUseOldResults() {
        fake.searchResultsReceived(ask("pasta"), mixed())
        c.text = "pastas"
        c.setFilter("movie")
        compare(shown(), "")
        compare(c.status, "loading")
        compare(fake.calls[1].text, "pastas")
    }
    function test_nothingInAllForTheFilterIsLoadingNotEmpty() {
        fake.answer(ask("pasta"), "Film")
        c.setFilter("person")
        compare(c.status, "loading")
        fake.answer(last(), "")
        compare(c.status, "empty")
    }
    function test_previewStaysWhenItsAnswerNeverComes() {
        fake.searchResultsReceived(ask("pasta"), mixed())
        c.setFilter("movie")
        tryCompare(c, "failed", true)
        compare(shown(), "Film")
        c.setFilter("multi")
        compare(c.failed, false)
        c.setFilter("movie")                     // asked again: it was never answered
        compare(fake.calls.length, 3)
    }
    function test_filterWithoutTextDoesNotSearch() {
        c.setFilter("tv")
        wait(50)
        compare(fake.calls.length, 0)
    }
    function test_clearingIgnoresLateAnswers() {
        const a = ask("bat")
        c.text = ""
        fake.answer(a, "late")
        compare(shown(), "")
        compare(c.status, "idle")
        compare(c.waiting, false)
    }
    function test_closingIgnoresLateAnswers() {
        const a = ask("bat")
        fake.answer(a, "bat")
        const b = ask("batm")
        c.close()
        compare(shown(), "")
        fake.answer(b, "late")
        compare(shown(), "")
        compare(c.text, "")
    }
    function test_timeoutThenRetry() {
        ask("bat")
        tryCompare(c, "status", "error")
        compare(c.waiting, false)
        c.retry()
        compare(c.status, "loading")
        compare(fake.calls[1].text, "bat")
        fake.answer(last(), "found")
        compare(c.status, "results")
    }
    function test_answerAfterTheTimeoutStillCounts() {
        const a = ask("bat")
        tryCompare(c, "failed", true)
        fake.answer(a, "better late")
        compare(shown(), "better late")
        compare(c.failed, false)
    }
    function test_timeoutKeepsResultsOnScreen() {
        fake.answer(ask("bat"), "bat")
        ask("batm")
        tryCompare(c, "failed", true)
        compare(c.status, "results")
    }
    function test_noResults() {
        fake.answer(ask("zzz"), "")
        compare(c.status, "empty")
    }
    function test_addingASpaceDoesNotSearchAgain() {
        ask("bat")
        c.text = "bat "
        wait(60)
        compare(fake.calls.length, 1)
    }
    function test_idsBecomeTextAndMissingFieldsAreFine() {
        fake.searchResultsReceived(ask("x"), [
            { kind: "media", type: "tv", tmdbId: 1396, title: "Breaking Bad", year: 2008, poster: "/a.jpg" },
            { kind: "media", tmdbId: "0042" },
            { kind: "person", id: 31 },
            { kind: "person", id: 32, name: "Tom", imgPath: null },
            { kind: "media", title: "no id" }, { kind: "podcast", id: 1 }, null
        ])
        compare(c.results.length, 4)
        compare(c.results[0].id, "1396")
        compare(c.results[0].raw.poster, "/a.jpg")
        compare(Object.assign({}, c.results[1], { raw: null }), { key: "media::0042", kind: "media", type: "", id: "0042", title: "Untitled", year: "", image: "", raw: null })
        compare(c.results[2].title, "Unknown name")
        compare(c.results[3].type, "")
    }
    function test_unknownNumberIsIgnored() {
        fake.answer(ask("bat") + 1000, "from nowhere")
        compare(shown(), "")
    }
}
