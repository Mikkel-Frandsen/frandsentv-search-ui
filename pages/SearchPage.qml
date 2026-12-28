import QtQuick
import "../components/search" as Search
import "../components/Theme.js" as Theme
import FrandsenTV.Ui 1.0

// Search for movies, TV shows and people.
//
//   SearchPage {
//       backend: coreClient                       // search() + searchResultsReceived()
//       onResultSelected: (kind, type, id) => ...
//       onClosed: ...                             // give focus back to the page below
//   }
//   searchPage.open()
//
// Field and filters on top, the keyboard on the left, results on the right. In a
// narrow window the keyboard only shows while it is used, above the results.
//
// What was asked, which answers count and the state live in SearchController;
// this file is the layout.
FocusScope {
    id: root

    property alias backend: controller.backend

    // kind "media": type "movie" | "tv", id = TMDB id. kind "person": type "".
    signal resultSelected(string kind, string type, string id)
    signal closed()
    // The chosen result as the backend sent it, for whoever opens it
    property var chosen: ({})

    // Settings > Search
    readonly property real barScale: Number(Ui.searchBarScale) || 1
    readonly property real keyScale: Number(Ui.searchKeyScale) || 1
    readonly property int columns: Math.round(Ui.searchColumns) || 6
    readonly property real titleSize: Number(Ui.searchTitleSize) || 23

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
        keyboard.curRow = 0
        keyboard.curCol = 0
        focusHome()
    }
    function close() {
        if (!visible) return
        controller.close()
        visible = false
        closed()
    }

    // ---- keys -----------------------------------------------------------------
    // From top to bottom: field, filters, then the keyboard with the results next
    // to it. Right from the keyboard goes to the results, Left from the first card
    // comes back. Tab walks all of it. Back goes to the keyboard, deletes there letter
    // by letter, then closes. With a real keyboard, in the field, it clears the text.

    readonly property bool narrow: width < 760
    property bool keyboardWanted: false      // in a narrow window: opened with OK in the field

    // What the right side offers: the message line, then results or a button in their place
    function rightStops() {
        const list = []
        if (notice.visible) list.push(notice)
        if (message.hasAction) list.push(message)
        else if (results.count > 0) list.push(results)
        return list
    }
    function focusKeyboard() {
        keyboardWanted = true
        keyboard.forceActiveFocus()
    }
    function focusHome() {
        if (narrow) field.focusInput()
        else focusKeyboard()
    }
    function focusStop(item) {
        if (item === field) field.focusInput()
        else if (item === keyboard) focusKeyboard()
        else item.forceActiveFocus()
    }
    function go(step) {
        const right = rightStops()
        const i = right.findIndex(s => s.activeFocus)
        if (field.activeFocus) { if (step > 0) filterBar.forceActiveFocus() }
        else if (filterBar.activeFocus) {
            if (step < 0) field.focusInput()
            else if (right.length > 0) focusStop(right[0])
            else if (controller.status === "loading") results.forceActiveFocus()
            else focusHome()
        }
        else if (i + step >= 0 && i >= 0) { if (i + step < right.length) focusStop(right[i + step]) }
        else if (step < 0) filterBar.forceActiveFocus()
    }
    function tab(step) {
        const list = [field, filterBar].concat(narrow ? [] : [keyboard], rightStops())
        const i = list.findIndex(s => s.activeFocus)
        focusStop(list[((i < 0 ? 0 : i + step) + list.length) % list.length])
    }
    function goRight(y) {
        const right = rightStops()
        if (right.includes(results)) results.enterFromLeft(y)
        else if (right.length > 0) focusStop(right[0])
        else if (controller.status === "loading") results.forceActiveFocus()
    }
    function back(event) {
        if (!field.activeFocus && !keyboard.activeFocus) focusHome()
        else if (keyboard.activeFocus && controller.text !== "") erase()
        else if (event.isAutoRepeat) return  // holding Back to delete doesn't close the page
        else if (controller.text !== "") controller.text = ""
        else close()
    }

    Keys.onUpPressed: go(-1)
    Keys.onDownPressed: go(1)
    Keys.onTabPressed: tab(1)
    Keys.onBacktabPressed: tab(-1)
    Keys.onBackPressed: event => back(event)
    Keys.onEscapePressed: event => back(event)
    // Letters from a real keyboard go into the field, wherever the focus is
    Keys.onPressed: event => {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        if (event.key === Qt.Key_Backspace) {
            if (!keyboard.activeFocus) focusHome()
            root.erase()
            event.accepted = true
            return
        }
        if (event.text.length !== 1 || event.text <= " " || event.key === Qt.Key_Delete) return
        field.focusInput()
        field.append(event.text)
        event.accepted = true
    }
    function erase() { controller.text = controller.text.slice(0, -1) }
    Shortcut {
        sequences: [StandardKey.Find]
        enabled: root.visible
        onActivated: { field.focusInput(); field.selectAll() }
    }

    // Retry and the like: the results wait with the focus, so the first card gets it
    function searchFromMessage(action) {
        results.forceActiveFocus()
        action()
    }
    // What had the focus may have disappeared, or the results it waited for won't come
    function repairFocus() {
        if (!visible || !activeFocus) return
        const waitingInVain = results.activeFocus && (controller.status === "error" || controller.status === "empty")
        const lost = ![field, filterBar, keyboard, notice, message, results].some(s => s.activeFocus)
        if (waitingInVain || lost) {
            if (message.hasAction) message.forceActiveFocus()
            else if (results.count > 0) results.forceActiveFocus()
            else focusHome()
        }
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

    // ---- layout ---------------------------------------------------------------
    Rectangle { anchors.fill: parent; color: Theme.bg }
    MouseArea { anchors.fill: parent }          // clicks don't reach the page below

    Search.SearchField {
        id: field
        focus: true
        u: root.u * root.barScale
        anchors.top: parent.top
        anchors.topMargin: Math.round(60 * root.u)
        x: root.margin
        width: parent.width - 2 * root.margin
        text: controller.text
        placeholder: root.filters.find(f => f.key === controller.filter).hint
        editing: keyboard.activeFocus
        onEdited: text => controller.text = text
        onCleared: controller.text = ""
        onSubmitted: {
            controller.searchNow()
            results.forceActiveFocus()
        }
        onKeyboardRequested: root.focusKeyboard()
    }

    Search.FilterBar {
        id: filterBar
        anchors.top: field.bottom
        anchors.topMargin: Math.round(18 * root.u)
        width: parent.width
        u: root.u * root.barScale
        margin: root.margin
        filters: root.filters
        current: controller.filter
        onPicked: key => controller.setFilter(key)
    }

    Search.SideKeyboard {
        id: keyboard
        visible: !root.narrow || root.keyboardWanted
        x: root.narrow ? Math.round((parent.width - width) / 2) : root.margin
        anchors.top: filterBar.bottom
        anchors.topMargin: Math.round(20 * root.u)
        u: root.u * root.keyScale
        maxHeight: root.height - y - Math.round(32 * root.u)
        onActiveFocusChanged: if (!activeFocus) root.keyboardWanted = false
        onTyped: text => {
            // A search never starts with a space
            if (controller.text.length < field.maxLength && (text !== " " || controller.text !== "")) controller.text += text
        }
        onErased: root.erase()
        onCleared: controller.text = ""
        onExitUp: filterBar.forceActiveFocus()
        onExitDown: if (root.narrow) root.goRight(0)
        onExitRight: y => { if (!root.narrow) root.goRight(y) }
    }

    // The right side: results, or what there is to say instead
    Item {
        id: content
        readonly property int pad: Math.min(root.margin, Math.round(24 * Math.max(root.u, 0.7)))      // room for the first card to grow
        x: root.narrow ? root.margin - pad : keyboard.x + keyboard.width + Math.round(56 * root.u) - pad
        width: root.width - x
        anchors.top: root.narrow && keyboard.visible ? keyboard.bottom : filterBar.bottom
        anchors.bottom: parent.bottom

        // Results are on screen and newer ones are on their way: a short accent
        // segment sliding along, as on the loading screen
        Item {
            id: progress
            y: Math.round(5 * root.u)
            x: content.pad
            width: parent.width - content.pad - root.margin
            height: 3
            clip: true
            visible: opacity > 0
            opacity: controller.busy && !controller.silent && controller.status === "results" ? 1 : 0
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
            y: visible ? Math.round(16 * root.u) : 0
            x: content.pad
            width: parent.width - content.pad - root.margin
            height: implicitHeight
            u: root.u
            visible: controller.failed && controller.status === "results"
            text: controller.silent ? "The rest of the results for “" + controller.query + "” didn't arrive."
                : "No answer for “" + controller.query + "”. These are the results for “" + controller.shownQuery + "”."
            action: "Try again"
            Keys.onLeftPressed: root.focusHome()
            onTriggered: root.searchFromMessage(() => controller.retry())
        }

        Item {
            id: body
            anchors.top: notice.bottom
            anchors.topMargin: Math.round(12 * root.u)
            anchors.bottom: parent.bottom
            width: parent.width

            Search.SearchSkeleton {
                anchors.fill: parent
                visible: controller.status === "loading"
                layout: results
                people: controller.filter === "person"
            }

            Search.SearchResults {
                id: results
                anchors.fill: parent
                u: root.u
                maxColumns: root.columns
                titleSize: root.titleSize
                leftMargin: content.pad
                rightMargin: root.margin
                results: controller.results
                mixed: controller.filter === "multi"
                onChosen: (kind, type, id) => {
                    root.chosen = controller.results.find(r => r.kind === kind && r.type === type && r.id === id).raw
                    root.resultSelected(kind, type, id)
                }
                onExitUp: root.go(-1)
                onExitLeft: if (!root.narrow) root.focusKeyboard()
            }

            Search.SearchMessage {
                id: message
                anchors.fill: parent
                anchors.leftMargin: content.pad
                anchors.rightMargin: root.margin
                u: root.u
                visible: ["idle", "empty", "error"].includes(controller.status)
                error: controller.status === "error"
                Keys.onLeftPressed: if (!root.narrow) root.focusKeyboard()

                readonly property bool filtered: controller.filter !== "multi"
                title: controller.status === "error" ? "The search got no answer"
                    : controller.status === "empty" ? "No results for “" + controller.query + "”"
                    : "What are you looking for?"
                detail: controller.status === "error"
                        ? "Nothing came back within " + Math.round(controller.timeoutMs / 1000) + " seconds."
                    : controller.status === "empty"
                        ? (filtered ? "Only " + field.placeholder.toLowerCase().replace("tv", "TV") + " were searched."
                                    : "Check the spelling, or try fewer letters.")
                    : root.narrow ? "Start typing, or press OK for the keyboard." : "Pick letters on the left, or just start typing."
                action: controller.status === "error" ? "Try again"
                    : controller.status === "empty" && filtered ? "Search everything" : ""
                onTriggered: root.searchFromMessage(() => {
                    if (controller.status === "error") controller.retry()
                    else controller.setFilter("multi")
                })
            }
        }
    }
}
