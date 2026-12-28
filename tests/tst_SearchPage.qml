import QtQuick
import QtTest
import "../pages" as Pages

// The page driven by keys only, as with the remote.
Item {
    id: window
    width: 1280
    height: 720

    QtObject {
        id: fake
        property var calls: []
        signal searchResultsReceived(int requestId, var results)
        function search(type, text, id) { calls.push({ type: type, text: text, id: id }) }
    }
    Component {
        id: factory
        Pages.SearchPage { anchors.fill: parent; backend: fake }
    }
    SignalSpy { id: selected; signalName: "resultSelected" }
    SignalSpy { id: closed; signalName: "closed" }

    TestCase {
        id: test
        name: "SearchPage"
        when: windowShown
        property var page: null

        function init() {
            fake.calls = []
            page = createTemporaryObject(factory, window)
            selected.target = page; closed.target = page
            selected.clear(); closed.clear()
            page.open()
        }
        function cleanup() { page.close() }

        function movies(n) {
            return Array.from({ length: n }, (_, i) => ({ kind: "media", type: "movie", tmdbId: 100 + i, title: "Movie " + i, year: 2000 + i }))
        }
        function people(n) { return Array.from({ length: n }, (_, i) => ({ kind: "person", id: 500 + i, name: "Person " + i })) }
        function type(text) {
            const n = fake.calls.length
            for (const ch of text) keyClick(ch)
            tryVerify(() => fake.calls.length > n)
        }
        function answer(list) { fake.searchResultsReceived(Number(fake.calls[fake.calls.length - 1].id), list) }
        function press(...keys) { for (const k of keys) keyClick(k) }
        function chosen() {
            const n = selected.count
            keyClick(Qt.Key_Return)
            compare(selected.count, n + 1)
            return Array.from(selected.signalArguments[n]).join("|")
        }
        function find(name, item = page) {       // first visible Text with this text
            if (item.text === name && item.visible) return item
            for (const c of item.children) { const f = find(name, c); if (f) return f }
            return null
        }

        function test_groupedNavigation() {
            type("m")
            answer(movies(9).concat(people(3)))
            press(Qt.Key_Down, Qt.Key_Down)
            compare(chosen(), "media|movie|100")
            press(Qt.Key_Right, Qt.Key_Right)
            compare(chosen(), "media|movie|102")
            press(Qt.Key_Down)
            compare(chosen(), "person||502")
            press(Qt.Key_Left, Qt.Key_Up)
            compare(chosen(), "media|movie|101")
        }
        function test_gridKeepsTheColumnOverAShortRow() {
            type("m")
            press(Qt.Key_Down, Qt.Key_Right, Qt.Key_Right, Qt.Key_Return)
            compare(fake.calls[fake.calls.length - 1].type, "movie")
            answer(movies(8))                        // 6 columns at 1280: rows of 6 and 2
            press(Qt.Key_Down, Qt.Key_Right, Qt.Key_Right, Qt.Key_Right, Qt.Key_Down)
            compare(chosen(), "media|movie|107")
            press(Qt.Key_Up)
            compare(chosen(), "media|movie|103")
        }
        function test_enterAfterTypingWaitsInTheResults() {
            type("m")
            press(Qt.Key_Return)
            answer(movies(3))
            compare(chosen(), "media|movie|100")
        }
        function test_newAnswerKeepsTheFocusedResult() {
            type("m")
            answer(movies(5))
            press(Qt.Key_Down, Qt.Key_Down, Qt.Key_Right)
            keyClick("o")                            // back to the field, adds a letter
            compare(find("mo") !== null, true)
            tryCompare(fake.calls, "length", 2)
            press(Qt.Key_Down, Qt.Key_Down, Qt.Key_Right)         // comes back to Movie 1, then 2
            answer(movies(5).slice(1))
            compare(chosen(), "media|movie|102")
        }
        function test_noResultsOffersEverything() {
            type("m")
            press(Qt.Key_Down, Qt.Key_Right, Qt.Key_Return)
            answer([])
            verify(find("No results for “m”"))
            press(Qt.Key_Down, Qt.Key_Return)
            compare(fake.calls[fake.calls.length - 1].type, "multi")
            answer(movies(1))
            compare(chosen(), "media|movie|100")
        }
        function test_backClearsThenCloses() {
            type("m")
            answer(movies(2))
            press(Qt.Key_Down, Qt.Key_Down, Qt.Key_Escape)
            verify(find("m"))
            press(Qt.Key_Escape)
            verify(find("What are you looking for?"))
            compare(closed.count, 0)
            press(Qt.Key_Escape)
            compare(closed.count, 1)
            compare(page.visible, false)
        }
        function test_tabWalksTheStopsAndWraps() {
            type("m")
            answer(movies(2))
            press(Qt.Key_Tab, Qt.Key_Tab)
            compare(chosen(), "media|movie|100")
            press(Qt.Key_Tab)
            keyClick("x")
            verify(find("mx"))
        }
        function test_onScreenKeyboard() {
            press(Qt.Key_Return)                     // nothing typed here yet: opens the keyboard
            wait(250)
            press(Qt.Key_Return)                     // "q", with the one-shot capital
            tryCompare(fake.calls, "length", 1)
            compare(fake.calls[0].text, "Q")
            answer(movies(3))
            press(Qt.Key_Down, Qt.Key_Down, Qt.Key_Down, Qt.Key_Right, Qt.Key_Right, Qt.Key_Return)     // Done
            wait(250)
            compare(chosen(), "media|movie|100")
        }
        function openKeyboardWith(list) {
            press(Qt.Key_Return)
            wait(250)
            keyClick("m")
            tryCompare(fake.calls, "length", 1)
            answer(list)
        }
        function test_upFromTheKeyboardGoesToPeople() {
            openKeyboardWith(movies(9).concat(people(3)))
            press(Qt.Key_Up, Qt.Key_Up)              // letters, numbers, out; no waiting for the animation
            compare(chosen(), "person||501")         // nearest to where the key was
            wait(300)
            compare(chosen(), "person||501")
            press(Qt.Key_Up)
            compare(chosen().split("|")[0], "media")
            press(Qt.Key_Down, Qt.Key_Down)          // past the last row: the keyboard is back
            wait(250)
            press(Qt.Key_Return)
            tryCompare(fake.calls, "length", 2)
            compare(fake.calls[1].text, "mq")
        }
        function test_upFromTheKeyboardWithoutPeople() {
            openKeyboardWith(movies(9))
            press(Qt.Key_Up, Qt.Key_Up)
            compare(chosen().split("|")[0], "media")
        }
        function test_upFromAnEmptyKeyboardGoesToTheFilters() {
            press(Qt.Key_Return)
            wait(250)
            press(Qt.Key_Up, Qt.Key_Up, Qt.Key_Right, Qt.Key_Return)
            wait(250)
            keyClick("m")
            tryCompare(fake.calls, "length", 1)
            compare(fake.calls[0].type, "media")
        }
        function test_downOpensNoKeyboardIfYouTypedYourself() {
            type("m")
            answer(movies(2))
            press(Qt.Key_Down, Qt.Key_Down, Qt.Key_Down)
            wait(250)
            compare(chosen(), "media|movie|100")
        }
        function test_windowSizes_data() {
            return [{ tag: "phone", w: 360, h: 640 }, { tag: "small", w: 800, h: 480 }, { tag: "720p", w: 1280, h: 720 },
                    { tag: "1080p", w: 1920, h: 1080 }, { tag: "4K", w: 3840, h: 2160 }]
        }
        function test_windowSizes(data) {
            type("m")
            answer(movies(20).concat(people(4)))
            press(Qt.Key_Down, Qt.Key_Down, Qt.Key_Right)
            window.width = data.w; window.height = data.h
            compare(chosen(), "media|movie|101")     // resizing keeps your place
            window.width = 1280; window.height = 720
        }
    }
}
