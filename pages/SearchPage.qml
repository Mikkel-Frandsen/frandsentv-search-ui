import QtQuick
import QtQuick.Controls
import "../components" as Components
import "../components/search" as Search
import "../components/Theme.js" as Theme

// Search for movies, TV shows and people.
//
//   SearchPage {
//       backend: coreClient                       // search() + searchResultsReceived()
//       onResultSelected: (kind, type, id) => ...
//       onClosed: ...                             // give focus back to the page below
//   }
//   searchPage.open()
//
// What was asked, which answers count and the state live in SearchController;
// this file is the layout.
FocusScope {
    id: root

    property alias backend: controller.backend

    // kind "media": type "movie" | "tv", id = TMDB id. kind "person": type "".
    signal resultSelected(string kind, string type, string id)
    signal closed()

    // Everything scales with the window: 1 = a 1080p TV
    readonly property real u: Math.max(0.6, Math.min(2, width / 1920, height / 1080))
    readonly property int margin: Math.max(16, Math.round(Math.min(width * 0.05, 96 * u)))

    // key: what the backend's search() takes as type
    readonly property var filters: [
        { key: "multi",  label: "All",         hint: "Movies, TV shows and people" },
        { key: "media",  label: "Movies & TV", hint: "Movies and TV shows" },
        { key: "movie",  label: "Movies",      hint: "Movies" },
        { key: "tv",     label: "TV shows",    hint: "TV shows" },
        { key: "person", label: "People",      hint: "People" }
    ]

    visible: false
    enabled: visible

    opacity: 0
    NumberAnimation on opacity { id: fadeIn; running: false; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }

    function open() {
        if (!visible) fadeIn.restart()
        visible = true
        field.focusInput()
    }
    function close() {
        if (!visible) return
        keyboard.close()
        controller.close()
        visible = false
        closed()
    }

    // ---- keys -----------------------------------------------------------------
    // The page is a stack of stops: field, filters, message line, results (or the
    // message in their place). Up/Down and Tab walk them; Left/Right and OK belong
    // to the stop itself. Back goes to the field, clears it, then closes.

    function stops() {
        const list = [field, filterBar]
        if (notice.visible) list.push(notice)
        if (message.hasAction) list.push(message)
        else if (results.count > 0) list.push(results)
        return list
    }
    function go(step, wrap) {
        const list = stops()
        let i = list.findIndex(s => s.activeFocus)
        if (i < 0) i = list.length           // results that are still loading
        i += step
        if (wrap) i = (i + list.length) % list.length
        if (i >= 0 && i < list.length) focusStop(list[i])
    }
    function focusStop(item) {
        if (item === field) field.focusInput()
        else item.forceActiveFocus()
    }
    function openKeyboard() {
        keyboard.leaveTo = ""
        keyboard.openWith(controller.text, "")
    }
    function back() {
        if (!field.activeFocus) field.focusInput()
        else if (controller.text !== "") controller.text = ""
        else close()
    }

    Keys.onUpPressed: go(-1)
    Keys.onDownPressed: go(1)
    Keys.onTabPressed: go(1, true)
    Keys.onBacktabPressed: go(-1, true)
    Keys.onBackPressed: back()
    Keys.onEscapePressed: back()
    // Letters typed on a filter or a result continue the search text
    Keys.onPressed: event => {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        if (event.text.length !== 1 || event.text <= " " || event.key === Qt.Key_Delete) return
        field.focusInput()
        field.append(event.text)
        event.accepted = true
    }
    Shortcut {
        sequences: [StandardKey.Find]
        enabled: root.visible && !keyboard.visible
        onActivated: { field.focusInput(); field.selectAll() }
    }

    // Retry and the like: the results wait with the focus, so the first card gets it
    function searchFromMessage(action) {
        results.forceActiveFocus()
        action()
    }
    // What had the focus may have disappeared, or the results it waited for won't come
    function repairFocus() {
        if (!visible || typing || !activeFocus) return
        const waitingInVain = results.activeFocus && (controller.status === "error" || controller.status === "empty")
        const lost = ![field, filterBar, notice, message, results].some(s => s.activeFocus)
        if (waitingInVain || lost) focusStop(message.hasAction ? message : results.count > 0 ? results : field)
    }

    Search.SearchController {
        id: controller
        onStatusChanged: { Qt.callLater(root.repairFocus); root.announce() }
        onFailedChanged: Qt.callLater(root.repairFocus)
    }

    // For screen readers (Accessible.announce needs Qt 6.8)
    function announce() {
        if (!visible || typeof root.Accessible.announce !== "function") return
        const text = controller.status === "results" ? results.count + (results.count === 1 ? " result" : " results")
            : controller.status === "empty" || controller.status === "error" ? message.title : ""
        if (text) root.Accessible.announce(text)
    }

    // 0..1: how far the on-screen keyboard is up. The page moves along with it.
    property bool typing: false
    property real lift: typing ? 1 : 0
    Behavior on lift { NumberAnimation { id: liftAnim; duration: 200; easing.type: Easing.OutCubic } }

    // ---- layout ---------------------------------------------------------------
    Rectangle { anchors.fill: parent; color: Theme.bg }
    MouseArea { anchors.fill: parent }          // clicks don't reach the page below

    Search.SearchField {
        id: field
        focus: true
        u: root.u
        anchors.top: parent.top
        anchors.topMargin: Math.round((60 - 24 * root.lift) * root.u)
        x: root.margin
        width: parent.width - 2 * root.margin
        text: controller.text
        placeholder: root.filters.find(f => f.key === controller.filter).hint
        editing: keyboard.visible
        onEdited: text => controller.text = text
        onCleared: controller.text = ""
        onSubmitted: {
            controller.searchNow()
            results.forceActiveFocus()
        }
        onKeyboardRequested: root.openKeyboard()
    }

    Search.FilterBar {
        id: filterBar
        anchors.top: field.bottom
        anchors.topMargin: Math.round((18 - 8 * root.lift) * root.u)
        width: parent.width
        u: root.u
        margin: root.margin
        filters: root.filters
        current: controller.filter
        onPicked: key => controller.setFilter(key)
    }

    // Results are on screen and newer ones are on their way: a short accent
    // segment sliding along, as on the loading screen
    Item {
        id: progress
        anchors.top: filterBar.bottom
        anchors.topMargin: Math.round(6 * root.u)
        x: root.margin
        width: parent.width - 2 * root.margin
        height: 3
        clip: true
        visible: opacity > 0
        opacity: controller.busy && controller.status === "results" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 250 } }
        Rectangle { anchors.fill: parent; radius: 1.5; color: "#1FFFFFFF" }
        Rectangle {
            id: segment
            width: progress.width * 0.2
            height: parent.height
            radius: 1.5
            color: Theme.accent
            NumberAnimation on x {
                from: -segment.width; to: progress.width
                duration: 1300
                easing.type: Easing.InOutQuad
                loops: Animation.Infinite
                running: progress.visible
            }
        }
    }

    Search.SearchNotice {
        id: notice
        anchors.top: filterBar.bottom
        anchors.topMargin: visible ? Math.round(20 * root.u) : 0
        x: root.margin
        width: parent.width - 2 * root.margin
        u: root.u
        visible: controller.failed && controller.status === "results"
        text: "No answer for “" + controller.query + "”. These are the results for “" + controller.shownQuery + "”."
        action: "Try again"
        onTriggered: root.searchFromMessage(() => controller.retry())
    }

    Item {
        id: body
        anchors.top: notice.bottom
        anchors.topMargin: Math.round((20 - 14 * root.lift) * root.u)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.round(keyboard.height * root.lift)
        width: parent.width

        Search.SearchSkeleton {
            anchors.fill: parent
            visible: controller.status === "loading"
            layout: results
            grouped: controller.filter === "multi"
            people: controller.filter === "person"
        }

        Search.SearchResults {
            id: results
            anchors.fill: parent
            u: root.u
            margin: root.margin
            results: controller.results
            grouped: controller.filter === "multi"
            onChosen: (kind, type, id) => root.resultSelected(kind, type, id)
            onExitUp: root.go(-1)
            onExitDown: if (keyboard.leaveTo === "above") root.openKeyboard()     // back where you came from
        }

        Search.SearchMessage {
            id: message
            anchors.fill: parent
            u: root.u
            visible: ["idle", "empty", "error"].includes(controller.status)
            error: controller.status === "error"

            readonly property bool filtered: controller.filter !== "multi"
            title: controller.status === "error" ? "The search got no answer"
                : controller.status === "empty" ? "No results for “" + controller.query + "”"
                : "What are you looking for?"
            detail: controller.status === "error"
                    ? "Nothing came back within " + Math.round(controller.timeoutMs / 1000) + " seconds."
                : controller.status === "empty"
                    ? (filtered ? "Only " + field.placeholder.toLowerCase().replace("tv", "TV") + " were searched."
                                : "Check the spelling, or try fewer letters.")
                : keyboard.visible ? "" : "Start typing, or press OK for the on-screen keyboard."
            action: controller.status === "error" ? "Try again"
                : controller.status === "empty" && filtered ? "Search everything" : ""
            onTriggered: root.searchFromMessage(() => {
                if (controller.status === "error") controller.retry()
                else controller.setFilter("multi")
            })
        }
    }

    // Docked at the bottom, without the dark layer, so the results update in view
    Components.OnScreenKeyboard {
        id: keyboard
        property string leaveTo: ""          // where focus goes: "" = field, "first" = results, "above" = what is above the keys
        property real keyX: 0
        showField: false
        hint: "Up or Done goes to the results · Back closes the keyboard"
        hintSize: Math.max(13, Math.round(20 * root.u))
        keyScale: Math.max(0.4, Math.min((root.width - 32) / 770, Math.max(0.6, root.height / 1080 * 0.94)))
        height: panelHeight
        y: parent ? parent.height - height * root.lift : 0
        enter: Transition {}
        // Stays until it has slid out
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 1; duration: liftAnim.duration } }
        onAboutToShow: root.typing = true
        onAboutToHide: root.typing = false
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        Overlay.modal: Item {}
        background: Rectangle {
            color: "#14161B"
            Rectangle { width: parent.width; height: 1; color: "#1FFFFFFF" }
        }
        onTextChanged: if (visible) controller.text = text
        // Focus moves before close(): then it is where it belongs at once, and the popup
        // has none left to give back to the field
        onAccepted: { leaveTo = "first"; handOver() }
        onExitUp: {
            const key = (curCol + 0.5) / keys[curRow].length        // the top row has keys of one width
            keyX = width / 2 + (key - 0.5) * 11 * unit
            leaveTo = "above"
            handOver()
            close()
        }

        function handOver() {
            if (!root.visible) return
            if (leaveTo === "" || controller.query === "") {
                if (leaveTo === "above") filterBar.forceActiveFocus()
                else field.focusInput()
                return
            }
            controller.searchNow()
            if (message.hasAction) message.forceActiveFocus()
            else if (controller.status === "empty") {
                if (leaveTo === "above") filterBar.forceActiveFocus()
                else field.focusInput()
            } else if (leaveTo === "above" && results.count > 0) results.enterFromBelow(keyX)
            else results.forceActiveFocus()
        }
        onClosed: if (leaveTo === "") handOver()
    }
}
