import QtQuick
import QtTest
import ".."
import "../mock" as Mock

// Search inside the whole app (Main.qml with stand-ins for its C++ parts):
// where it opens from, and where Back goes from everything on top of it.
Item {
    QtObject {
        id: fake
        signal searchResultsReceived(int requestId, var results)
        function search(type, text, id) {
            searchResultsReceived(Number(id), [
                { kind: "media", type: "movie", tmdbId: 603, title: "The Matrix", year: 1999, description: "Extra field" },
                { kind: "person", id: 31, name: "Tom Hanks" },
                { kind: "media", type: "tv", tmdbId: 1396, title: "Breaking Bad", year: 2008 }
            ])
        }
    }
    Mock.CoreStub { id: coreClient; backend: fake }

    Main {
        id: app
        width: 1920; height: 1080
        visibility: Window.Windowed

        TestCase {
            id: test
            name: "App"
            when: app.visible && windowShown

            // Main.qml's own objects, told apart by a function only they have
            function part(has) {
                const all = Array.from(app.contentItem.children).concat(Array.from(app.contentItem.resources))
                return all.find(o => has in o)
            }
            property var search
            property var details
            property var person
            property var loading

            function initTestCase() {
                search = part("resultSelected")
                details = part("openFromPerson")
                person = part("setMedias")
                loading = part("timedOut")
                app.requestActivate()
                tryCompare(app, "active", true)
                tryVerify(() => on() !== null)
            }

            function press(...keys) { for (const k of keys) keyClick(k) }
            function on() { return app.activeFocusItem }
            function inside(item, outer) { for (let i = item; i; i = i.parent) if (i === outer) return true; return false }
            function navBar() { for (let i = on(); i; i = i.parent) if (i.focusSearch) return i; return null }

            function openSearch() {
                for (let i = 0; i < 3 && !navBar(); ++i) press(Qt.Key_Up)
                verify(navBar())
                navBar().focusSearch()
                press(Qt.Key_Return)
                compare(search.visible, true)
                keyClick("t")
                tryVerify(() => search.enabled && inside(on(), search))
            }
            // column: 0 the movie, 1 the person, 2 the show
            function focusResult(column) {
                wait(350)                            // the typing delay
                press(Qt.Key_Down, Qt.Key_Down)
                for (let i = 0; i < column; ++i) press(Qt.Key_Right)
                verify(inside(on(), search))
                return on()
            }
            function backOnResult(card) {
                tryCompare(app, "activeFocusItem", card)
                compare(details.visible, false)
                compare(person.visible, false)
            }
            function init() { openSearch() }
            function cleanup() {
                person.close(); details.close(); loading.close(); search.close()
                app.isPlayingVideo = false
                tryVerify(() => !person.visible && !details.visible && !loading.visible)
            }

            // Remotes send Back, keyboards Escape
            function keys() { return [{ tag: "Back", back: Qt.Key_Back }, { tag: "Escape", back: Qt.Key_Escape }] }
            function test_closing_data() { return keys() }
            function test_closing(data) {
                focusResult(0)
                press(data.back)                     // the keyboard
                press(data.back)                     // deletes "t"
                compare(search.visible, true)
                press(data.back)                     // closes
                compare(search.visible, false)
                compare(navBar().cursor, -1)         // the button it was opened with
                press(data.back)
                compare(navBar().cursor, 0)          // Home
            }
            function test_details_data() { return keys() }
            function test_details(data) {
                const card = focusResult(0)
                press(Qt.Key_Return)
                tryCompare(details, "opened", true)
                compare(details.item.content_id, "movie:603")
                compare(details.item.description, "Extra field")
                press(data.back)
                backOnResult(card)
            }
            function test_show_data() { return keys() }
            function test_show(data) {
                const card = focusResult(2)
                press(Qt.Key_Return)
                tryCompare(details, "opened", true)
                compare(details.item.content_id, "tv:1396")
                press(data.back)
                backOnResult(card)
            }
            function test_cancelledLoading_data() { return keys() }
            function test_cancelledLoading(data) {
                const card = focusResult(0)
                press(Qt.Key_Return)
                tryCompare(details, "opened", true)
                press(Qt.Key_Return)                 // Play
                tryCompare(loading, "opened", true)
                press(data.back)
                backOnResult(card)
                tryCompare(loading, "visible", false)
                compare(app.activeFocusItem, card)
            }
            function test_player_data() { return keys() }
            function test_player(data) {
                const card = focusResult(0)
                press(Qt.Key_Return)
                tryCompare(details, "opened", true)
                press(Qt.Key_Return)
                tryCompare(app, "isPlayingVideo", true)
                wait(300)                            // details and the loading screen are gone
                for (let i = 0; i < 3 && app.isPlayingVideo; ++i) press(data.back)      // the first may only hide the controls
                compare(app.isPlayingVideo, false)
                backOnResult(card)
            }
            function test_person_data() { return keys() }
            function test_person(data) {
                const card = focusResult(1)
                press(Qt.Key_Return)
                tryCompare(person, "opened", true)
                compare(String(person.person.id), "31")
                press(data.back)
                backOnResult(card)
            }
            function test_personFromTheCast_data() { return keys() }
            function test_personFromTheCast(data) {
                const card = focusResult(0)
                press(Qt.Key_Return)
                tryCompare(details, "opened", true)
                wait(100)
                press(Qt.Key_Down, Qt.Key_Return)    // first in the cast row
                tryCompare(person, "opened", true)
                wait(100)
                press(Qt.Key_Return)                 // a title of theirs
                tryVerify(() => details.item.content_id === "movie:438631")
                tryCompare(person, "visible", false)
                press(data.back)
                tryCompare(person, "opened", true)
                wait(100)
                press(data.back)
                tryCompare(person, "visible", false)
                compare(details.visible, true)
                compare(details.item.content_id, "movie:603")
                press(data.back)
                backOnResult(card)
            }
            function test_titleFromAPerson_data() { return keys() }
            function test_titleFromAPerson(data) {
                const card = focusResult(1)
                press(Qt.Key_Return)
                tryCompare(person, "opened", true)
                wait(100)                            // its titles arrive and take the focus
                press(Qt.Key_Return)
                tryCompare(details, "opened", true)
                compare(details.item.content_id, "movie:438631")
                press(data.back)
                tryCompare(person, "opened", true)
                tryCompare(details, "visible", false)
                wait(200)
                press(data.back)
                backOnResult(card)
            }
        }
    }
}
