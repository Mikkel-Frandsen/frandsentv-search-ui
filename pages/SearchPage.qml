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

    function open() {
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
    function back() {
        if (!field.activeFocus) field.focusInput()
        else if (controller.text !== "") controller.text = ""
        else close()
    }
    Keys.onBackPressed: back()
    Keys.onEscapePressed: back()

    Search.SearchController { id: controller }

    Rectangle { anchors.fill: parent; color: Theme.bg }
    MouseArea { anchors.fill: parent }          // clicks don't reach the page below

    Search.SearchField {
        id: field
        focus: true
        u: root.u
        anchors.top: parent.top
        anchors.topMargin: Math.round(60 * root.u)
        x: root.margin
        width: parent.width - 2 * root.margin
        text: controller.text
        placeholder: root.filters.find(f => f.key === controller.filter).hint
        editing: keyboard.opened
        onEdited: text => controller.text = text
        onCleared: controller.text = ""
        onSubmitted: controller.searchNow()
        onKeyboardRequested: keyboard.openWith(controller.text, "Search")
        Keys.onDownPressed: filterBar.forceActiveFocus()
    }

    Search.FilterBar {
        id: filterBar
        anchors.top: field.bottom
        anchors.topMargin: Math.round(18 * root.u)
        width: parent.width
        u: root.u
        margin: root.margin
        filters: root.filters
        current: controller.filter
        onPicked: key => controller.setFilter(key)
        Keys.onUpPressed: field.focusInput()
        Keys.onDownPressed: if (controller.results.length > 0) results.forceActiveFocus()
    }

    Search.SearchResults {
        id: results
        anchors.top: filterBar.bottom
        anchors.topMargin: Math.round(20 * root.u)
        anchors.bottom: parent.bottom
        width: parent.width
        u: root.u
        margin: root.margin
        results: controller.results
        grouped: controller.filter === "multi"
        onChosen: (kind, type, id) => root.resultSelected(kind, type, id)
        onExitUp: filterBar.forceActiveFocus()
    }

    Text {
        anchors.centerIn: results
        visible: controller.status !== "results"
        text: ({ idle: "Search for a movie, TV show or person", loading: "Searching…",
                 error: "No answer. Press Enter to try again.", empty: "No results" })[controller.status] || ""
        color: Theme.textDim
        font.pixelSize: Math.max(16, Math.round(26 * root.u))
    }

    Components.OnScreenKeyboard {
        id: keyboard
        onTextChanged: if (visible) controller.text = text
        onClosed: field.focusInput()
    }
}
