import QtQuick
import QtTest
import FrandsenTV.Ui 1.0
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

        function test_allMixesPeopleAndTitlesInOrder() {
            type("m")
            const m = movies(7), p = people(3)
            answer([p[0], m[0], p[1], m[1], m[2], m[3], m[4], p[2], m[5]])      // rows of 6 and 3
            press(Qt.Key_Down, Qt.Key_Down)
            compare(chosen(), "person||500")
            press(Qt.Key_Right)
            compare(chosen(), "media|movie|100")
            press(Qt.Key_Right)
            compare(chosen(), "person||501")
            press(Qt.Key_Down)
            compare(chosen(), "media|movie|105")
            press(Qt.Key_Left)
            compare(chosen(), "person||502")
            press(Qt.Key_Up)
            compare(chosen(), "media|movie|100")
        }
        function test_namesLineUpWithTitles() {
            type("m")
            answer(people(1).concat(movies(1)))
            wait(400)                                // the first results rise into place
            const y = name => find(name).mapToItem(page, 0, 0).y
            compare(y("Person 0"), y("Movie 0"))
        }
        function test_gridKeepsTheColumnOverAShortRow() {
            type("m")
            press(Qt.Key_Down, Qt.Key_Right, Qt.Key_Right, Qt.Key_Return)
            compare(fake.calls[fake.calls.length - 1].type, "movie")
            answer(movies(8))                       // 6 columns at 1280: rows of 6 and 2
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
        function test_backDeletesThenCloses() {
            type("mo")
            answer(movies(2))
            press(Qt.Key_Down, Qt.Key_Down, Qt.Key_Escape)                      // to the keyboard
            verify(find("mo"))
            press(Qt.Key_Escape)
            verify(find("m"))
            press(Qt.Key_Escape)
            verify(find("What are you looking for?"))
            compare(closed.count, 0)
            press(Qt.Key_Escape)
            compare(closed.count, 1)
            compare(page.visible, false)
        }
        function test_backInTheFieldClears() {
            type("mo")
            press(Qt.Key_Escape)
            verify(find("What are you looking for?"))
            compare(closed.count, 0)
        }
        function test_tabWalksTheStopsAndWraps() {
            type("m")
            answer(movies(2))
            press(Qt.Key_Tab, Qt.Key_Tab, Qt.Key_Tab)                           // filters, keyboard, results
            compare(chosen(), "media|movie|100")
            press(Qt.Key_Tab)
            keyClick("x")
            verify(find("mx"))
        }
        // "m" with the keyboard beside the results: opens on "a", two rows down
        function typeM() { press(Qt.Key_Down, Qt.Key_Down, Qt.Key_Return); tryCompare(fake.calls, "length", 1) }

        function test_keyboardTypesDeletesAndClears() {
            press(Qt.Key_Return, Qt.Key_Right, Qt.Key_Return)                   // a, b
            verify(find("ab"))
            press(Qt.Key_Backspace)
            for (let i = 0; i < 7; ++i) press(Qt.Key_Down)                      // Space, under "b"
            press(Qt.Key_Return, Qt.Key_Right, Qt.Key_Return, Qt.Key_Up)        // space, delete; up to "9"
            press(Qt.Key_Return)
            tryCompare(fake.calls, "length", 1)
            compare(fake.calls[0].text, "a9")
            press(Qt.Key_Down, Qt.Key_Right, Qt.Key_Return)                     // Clear
            verify(find("What are you looking for?"))
        }
        function test_keyboardAndResultsSideBySide() {
            typeM()
            answer(movies(9).concat(people(3)))
            for (let i = 0; i < 6; ++i) press(Qt.Key_Right)                     // past "r", into the row beside it
            compare(chosen(), "media|movie|100")
            press(Qt.Key_Right, Qt.Key_Left, Qt.Key_Left)                       // first card, then the keyboard again
            press(Qt.Key_Return)                                                // on "r", where it was left
            tryCompare(fake.calls, "length", 2)
            compare(fake.calls[1].text, "mr")
        }
        function test_rightWhileLoadingWaitsForTheResults() {
            typeM()
            for (let i = 0; i < 6; ++i) press(Qt.Key_Right)
            answer(movies(3))
            compare(chosen(), "media|movie|100")
        }
        function test_rightWithNothingToSeeStaysOnTheKeyboard() {
            for (let i = 0; i < 9; ++i) press(Qt.Key_Right)
            press(Qt.Key_Return)
            tryCompare(fake.calls, "length", 1)
            compare(fake.calls[0].text, "f")
        }
        function test_upFromTheKeyboardGoesToTheFilters() {
            press(Qt.Key_Up, Qt.Key_Right, Qt.Key_Return)
            type("m")
            compare(fake.calls[0].type, "media")
        }
        function test_backspaceInTheResultsDeletes() {
            type("mo")
            answer(movies(3))
            press(Qt.Key_Down, Qt.Key_Down, Qt.Key_Backspace)
            verify(find("m"))
        }
        function test_keyboardInANarrowWindow() {
            window.width = 400
            page.close(); page.open()
            press(Qt.Key_Return)                     // nothing typed: opens the keyboard
            press(Qt.Key_Return)
            tryCompare(fake.calls, "length", 1)
            compare(fake.calls[0].text, "a")
            answer(movies(3))
            for (let i = 0; i < 8; ++i) press(Qt.Key_Down)
            compare(chosen(), "media|movie|100")
            window.width = 1280
        }
        function test_settings() {
            type("m")
            answer(movies(20))
            press(Qt.Key_Down, Qt.Key_Down)
            const title = find("Movie 0"), size = title.font.pixelSize
            for (const columns of [4, 6, 9]) {
                Ui.searchColumns = columns
                press(Qt.Key_Down)
                compare(chosen(), "media|movie|" + (100 + columns))       // one row down
                press(Qt.Key_Up)
            }
            Ui.searchTitleSize = 36
            verify(find("Movie 0").font.pixelSize > size)
            for (const key of ["searchColumns", "searchTitleSize"]) Ui[key] = Ui.defaults[key]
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
