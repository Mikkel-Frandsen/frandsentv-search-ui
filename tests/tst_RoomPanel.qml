import QtQuick
import QtTest
import ".."
import "../mock" as Mock

// The lights and purifier panel inside the whole app, driven by keys only, as with the remote.
Item {
    QtObject { id: noSearch; signal searchResultsReceived(int requestId, var results); function search() {} }
    Mock.CoreStub { id: coreClient; backend: noSearch }
    Mock.RoomStub { id: roomControl }

    Main {
        id: app
        width: 1920; height: 1080
        visibility: Window.Windowed

        TestCase {
            id: test
            name: "RoomPanel"
            when: app.visible && windowShown
            property var panel

            function initTestCase() {
                panel = Array.from(app.contentItem.resources).concat(Array.from(app.contentItem.children)).find(o => "modeCursor" in o)
                app.requestActivate()
                tryCompare(app, "active", true)
                tryVerify(() => app.activeFocusItem !== null)
            }
            function press(...keys) { for (const k of keys) keyClick(k) }
            function navBar() { for (let i = app.activeFocusItem; i; i = i.parent) if (i.focusRoom) return i; return null }
            function last() { return roomControl.calls[roomControl.calls.length - 1] }
            function key() { let l = app.activeFocusItem; return l ? l.key : "" }
            function goTo(row) {
                press(...Array(8).fill(Qt.Key_Up))
                for (let i = 0; i < 8 && key() !== row; ++i) press(Qt.Key_Down)
                compare(key(), row)
            }
            function type(text) { for (const c of text) keyClick(c); press(Qt.Key_Down, Qt.Key_Down, Qt.Key_Down, Qt.Key_Down, Qt.Key_Right, Qt.Key_Right, Qt.Key_Right, Qt.Key_Right, Qt.Key_Right, Qt.Key_Return) }

            function init() {
                roomControl.lights = [{ address: "AA", name: "Hue strip", known: true, on: true, percent: 60, busy: false, error: "" }]
                roomControl.air({ available: true, added: false, mode: "", busy: false, error: "", signIn: "", signInError: "" })
                for (let i = 0; i < 4 && !navBar(); ++i) press(Qt.Key_Up)
                verify(navBar())
                press(...Array(10).fill(Qt.Key_Right))           // it is the last button
                press(Qt.Key_Return)
                tryCompare(panel, "opened", true)
                tryVerify(() => key() === "light:AA")
                roomControl.calls = []
            }
            function cleanup() { panel.close(); tryCompare(panel, "visible", false) }

            function test_opensConnectsAndReturns_data() { return [{ tag: "Back", key: Qt.Key_Back }, { tag: "Esc", key: Qt.Key_Escape }] }
            function test_opensConnectsAndReturns(data) {
                press(data.key)
                tryCompare(panel, "visible", false)
                compare(last(), "close")
                verify(navBar())
                verify(navBar().onRoom)
                press(Qt.Key_Return)                             // straight back in
                tryCompare(panel, "opened", true)
                compare(last(), "open")
            }
            function test_dims() {
                press(Qt.Key_Left)
                compare(last(), "setLight AA true 50")
                press(...Array(9).fill(Qt.Key_Left))
                compare(last(), "setLight AA true 1")            // dim, never off by accident
                press(Qt.Key_Right)
                compare(last(), "setLight AA true 5")
                press(Qt.Key_Return)
                compare(last(), "setLight AA false 5")
                press(Qt.Key_Left)
                compare(last(), "setLight AA false 5")           // stays off
                press(Qt.Key_Right)
                compare(last(), "setLight AA true 5")            // on as it was
            }
            function test_waitsUntilTheLightIsKnown() {
                roomControl.light("AA", { known: false })
                press(Qt.Key_Return, Qt.Key_Right, Qt.Key_Left)
                compare(roomControl.calls.length, 0)
                roomControl.light("AA", { error: "Can't reach the light." })
                press(Qt.Key_Return)
                compare(roomControl.calls[0], "open")
            }
            function test_addsAndRemovesALight() {
                goTo("addLight")
                press(Qt.Key_Return)
                compare(panel.view, "find")
                tryVerify(() => key() === "found:BB")
                press(Qt.Key_Return)
                compare(last(), "addLight BB")
                tryCompare(panel, "view", "main")
                compare(key(), "light:BB")
                goTo("remove")
                press(Qt.Key_Return, Qt.Key_Down, Qt.Key_Return)
                compare(last(), "addLight BB")                   // asks first
                press(Qt.Key_Return)
                compare(last(), "removeLight BB")
                press(Qt.Key_Back)
                compare(panel.view, "main")
                compare(panel.opened, true)
            }
            function test_signsInAndSetsThePurifier() {
                goTo("addPurifier")
                press(Qt.Key_Return)
                tryVerify(() => key() === undefined)              // the keyboard has the focus
                type("me@example.com")
                compare(last(), "sendCode me@example.com")
                tryCompare(panel, "asking", "code")
                wait(200)
                type("123")
                compare(last(), "signIn 123")
                tryVerify(() => roomControl.purifier.added)
                tryVerify(() => key() === "purifier")
                press(Qt.Key_Right, Qt.Key_Return)
                compare(last(), "setPurifier sleep")
                press(Qt.Key_Right, Qt.Key_Return)
                compare(last(), "setPurifier medium")
                press(Qt.Key_Right, Qt.Key_Right, Qt.Key_Return)
                compare(last(), "setPurifier turbo")
            }
            function test_withoutTheIds() {
                roomControl.air({ available: false })
                goTo("addPurifier")
                press(Qt.Key_Return)
                compare(panel.view, "ids")
                press(Qt.Key_Back)
                compare(panel.view, "main")
            }
            function test_closesWhenAVideoStarts() {
                app.isPlayingVideo = true
                tryCompare(panel, "visible", false)
                verify(!navBar())
                app.isPlayingVideo = false
                app.focusPage()
            }
        }
    }
}
