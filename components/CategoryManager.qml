

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Theme.js" as Theme

// "Manage rows": a page list on the left (All rows / Home / TV Shows / Movies)
// and the rows on the right. Picking a page shows only the rows on that page,
// in the order they are displayed there, and lets you move them.
//
// Remote: Up/Down picks, Left/Right moves between the page list and the row
// actions, Enter runs an action. "Move" picks a row up: Up/Down moves it,
// Enter drops it (and saves the order), Back cancels the move.
Popup {
    id: root

    property var categories: []          // CategoryView JSON objects from the core

    signal toggleRequested(var category)  // category with "enabled" already flipped
    signal editRequested(var category)
    signal deleteRequested(string id)
    signal newRequested()
    signal reorderRequested(int page, var ids)

    readonly property var pageNames: ["Home", "TV Shows", "Movies"]
    // Sidebar entries: -1 = all rows, otherwise a Protocol::Page value
    readonly property var sidebarPages: [-1, 0, 1, 2]

    property int selectedPage: -1
    property bool sidebarFocused: true

    // Cursor in the row list: -1 = the "New row"/"Close" bar at the bottom
    property int currentRow: 0
    property int currentAction: 0
    property string confirmDeleteId: ""

    // Move mode: the id being moved and the working order of ids on the page
    property string movingId: ""
    property var moveOrder: []

    // Actions offered for each row (Move only makes sense on a page)
    readonly property var actions: selectedPage === -1 ? ["toggle", "edit", "delete"]
        : ["move", "toggle", "edit", "delete"]
    // Built-in rows (Continue watching, Added) are pinned to the top of the page:
    // they can only be switched on/off
    function actionsFor(cat) { return cat && cat.builtIn === true ? ["toggle"] : actions }
    function clampAction() {
        const n = currentRow === -1 ? 2 : actionsFor(shown[currentRow]).length
        currentAction = Math.max(0, Math.min(currentAction, n - 1))
    }

    // "pages" is {"<page>": order}. Accepts an old [page, ...] array too.
    function pageMap(cat) {
        const p = cat.pages
        if (!p) return {}
        if (Array.isArray(p) || typeof p.length === "number") { const m = {}; p.forEach(x => m[String(x)] = 0); return m }   // list from C++ too
        return p
    }

    function position(cat, page) {
        const p = pageMap(cat)[String(page)]
        return p === undefined ? 1e6 : Number(p)
    }

    // The rows shown on the right, for the selected page and in its order:
    // the pinned built-ins first (their own fixed order), then your rows
    readonly property var pinned: {
        if (selectedPage === -1) return []
        const list = []
        for (let i = 0; i < categories.length; ++i) {
            const c = categories[i]
            if (c.builtIn === true && pageMap(c)[String(selectedPage)] !== undefined)
                list.push({ cat: c, file: i })
        }
        list.sort((a, b) => (position(a.cat, selectedPage) - position(b.cat, selectedPage)) || (a.file - b.file))
        return list.map(e => e.cat)
    }
    readonly property var shown: {
        const onPage = []
        for (let i = 0; i < categories.length; ++i) {
            const c = categories[i]
            if (c.builtIn === true) continue
            if (selectedPage === -1 || pageMap(c)[String(selectedPage)] !== undefined)
                onPage.push({ cat: c, file: i })
        }
        if (movingId !== "") {
            const byId = {}
            onPage.forEach(e => byId[e.cat.id] = e.cat)
            return pinned.concat(moveOrder.map(id => byId[id]).filter(c => c !== undefined))
        }
        if (selectedPage !== -1)
            onPage.sort((a, b) => (position(a.cat, selectedPage) - position(b.cat, selectedPage)) || (a.file - b.file))
        return pinned.concat(onPage.map(e => e.cat))
    }

    function openManager(page) {
        selectedPage = page === undefined ? -1 : page
        currentRow = 0
        currentAction = 0
        confirmDeleteId = ""
        movingId = ""
        sidebarFocused = true
        open()
        list.forceActiveFocus()
    }

    function pagesText(cat) {
        const p = Object.keys(pageMap(cat)).map(Number).sort().map(i => pageNames[i] ?? ("Page " + i))
        return p.length ? p.join(" · ") : "No page"
    }

    function selectPage(p) {
        if (movingId !== "") cancelMove()
        selectedPage = p
        currentRow = shown.length > 0 ? 0 : -1
        currentAction = 0
        confirmDeleteId = ""
    }

    // ---- Move mode ----
    function startMove(row) {
        const cat = shown[row]
        if (!cat || cat.builtIn === true) return
        moveOrder = shown.slice(pinned.length).map(c => c.id)   // only your rows move
        movingId = cat.id
    }
    function moveBy(delta) {
        const i = moveOrder.indexOf(movingId)
        const j = i + delta
        if (i < 0 || j < 0 || j >= moveOrder.length) return
        const copy = moveOrder.slice()
        copy[i] = copy[j]; copy[j] = movingId
        moveOrder = copy
        currentRow = j + pinned.length
    }
    function finishMove() {
        const ids = moveOrder.slice()
        const page = selectedPage
        movingId = ""
        moveOrder = []
        root.reorderRequested(page, ids)
    }
    function cancelMove() {
        const id = movingId
        movingId = ""
        moveOrder = []
        currentRow = Math.max(0, shown.findIndex(c => c.id === id))
    }

    function runAction(row, actionIndex) {
        if (row === -1) {
            if (actionIndex === 0) { root.newRequested(); close() }
            else close()
            return
        }
        const cat = shown[row]
        if (!cat) return
        const action = actionsFor(cat)[actionIndex]
        if (action === "move") {
            startMove(row)
        } else if (action === "toggle") {
            const copy = Object.assign({}, cat)
            copy.enabled = cat.enabled === false
            root.toggleRequested(copy)
        } else if (action === "edit") {
            root.editRequested(cat)
            close()
        } else if (action === "delete") {
            if (confirmDeleteId !== cat.id) { confirmDeleteId = cat.id; return }
            confirmDeleteId = ""
            root.deleteRequested(cat.id)
        }
    }

    // Keep the cursor valid when the list changes (after a delete, say)
    onShownChanged: {
        if (currentRow >= shown.length) currentRow = shown.length - 1
        clampAction()
    }
    // Up/Down between rows: stay on the same kind of button (On/Off stays On/Off)
    function goToRow(row) {
        const before = currentRow >= 0 ? actionsFor(shown[currentRow])[currentAction] : ""
        currentRow = row
        if (row >= 0) {
            const i = actionsFor(shown[row]).indexOf(before)
            if (i >= 0) currentAction = i
        }
        clampAction()
    }

    modal: true
    focus: true
    closePolicy: Popup.NoAutoClose      // Escape/Back handled below so it can cancel a move
    // Full screen, like the details page
    parent: Overlay.overlay
    x: 0
    y: 0
    width: parent ? parent.width : 1280
    height: parent ? parent.height : 720
    topPadding: 48
    bottomPadding: 40
    leftPadding: Math.max(64, (width - 1240) / 2)
    rightPadding: leftPadding

    Overlay.modal: Rectangle { color: Theme.bg }
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 } }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120 } }

    background: Rectangle { color: Theme.bg }

    // Pill button. The remote cursor turns it white (like every focus in the app);
    // "filled" marks a state that is on (the row's On/Off), "danger" the delete confirm.
    component ActionButton: Rectangle {
        id: action
        property string text: ""
        property bool active: false      // keyboard cursor is here
        property bool filled: false
        property bool danger: false

        signal activated()
        implicitWidth: Math.max(92, label.implicitWidth + 32)
        implicitHeight: 40
        radius: height / 2
        color: active ? Theme.textStrong
            : danger ? "#4A1F22"
                : filled ? "#1E3B30"
                    : Theme.surfaceHi
        scale: active ? 1.06 : 1.0
        Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
        Text {
            id: label
            anchors.centerIn: parent
            text: action.text
            color: action.active ? Theme.bg
                : action.danger ? "#FF8A8F"
                    : action.filled ? "#5FD3A3"
                        : Theme.text
            font.pixelSize: 16
            font.weight: action.active ? Font.DemiBold : Font.Normal
        }
        MouseArea { anchors.fill: parent; onClicked: action.activated() }
    }

    contentItem: FocusScope {
        // All keys are handled here so focus never gets lost between the two panes
        Item {
            id: list
            anchors.fill: parent
            focus: true

            Keys.onPressed: event => {
                const k = event.key
                const back = k === Qt.Key_Escape || k === Qt.Key_Back
                const enter = k === Qt.Key_Return || k === Qt.Key_Enter
                event.accepted = true

                // --- moving a row ---
                if (root.movingId !== "") {
                    if (k === Qt.Key_Up) root.moveBy(-1)
                    else if (k === Qt.Key_Down) root.moveBy(1)
                    else if (enter) root.finishMove()
                    else if (back) root.cancelMove()
                    return
                }

                if (back) { root.close(); return }

                // --- page list ---
                if (root.sidebarFocused) {
                    const i = root.sidebarPages.indexOf(root.selectedPage)
                    if (k === Qt.Key_Up && i > 0) root.selectPage(root.sidebarPages[i - 1])
                    else if (k === Qt.Key_Down && i < root.sidebarPages.length - 1) root.selectPage(root.sidebarPages[i + 1])
                    else if (k === Qt.Key_Right || enter) {
                        root.sidebarFocused = false
                        root.currentRow = root.shown.length > 0 ? Math.max(0, root.currentRow) : -1
                        root.currentAction = 0
                    }
                    return
                }

                // --- rows ---
                root.confirmDeleteId = k === Qt.Key_Left || k === Qt.Key_Right || k === Qt.Key_Up || k === Qt.Key_Down
                    ? "" : root.confirmDeleteId
                if (k === Qt.Key_Up) {
                    if (root.currentRow === -1) root.goToRow(root.shown.length - 1)
                    else root.goToRow(Math.max(0, root.currentRow - 1))
                } else if (k === Qt.Key_Down) {
                    if (root.currentRow !== -1)
                        root.goToRow(root.currentRow + 1 >= root.shown.length ? -1 : root.currentRow + 1)
                } else if (k === Qt.Key_Left) {
                    if (root.currentAction === 0) root.sidebarFocused = true
                    else root.currentAction -= 1
                } else if (k === Qt.Key_Right) {
                    const last = root.currentRow === -1 ? 1 : root.actionsFor(root.shown[root.currentRow]).length - 1
                    root.currentAction = Math.min(last, root.currentAction + 1)
                } else if (enter) {
                    root.runAction(root.currentRow, root.currentAction)
                } else {
                    event.accepted = false
                }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            Text {
                text: "Manage rows"
                color: Theme.textStrong
                font.pixelSize: 40
                font.weight: Font.Bold
                Layout.bottomMargin: 12
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 16

                // ---- Page list ----
                ColumnLayout {
                    Layout.preferredWidth: 200
                    Layout.maximumWidth: 200
                    Layout.minimumWidth: 200
                    Layout.alignment: Qt.AlignTop
                    spacing: 6

                    Repeater {
                        model: root.sidebarPages
                        delegate: Rectangle {
                            id: pageItem
                            required property int modelData
                            readonly property bool selected: root.selectedPage === modelData
                            readonly property bool cursor: selected && root.sidebarFocused && root.movingId === ""
                            Layout.fillWidth: true
                            implicitHeight: 48
                            radius: height / 2
                            color: cursor ? Theme.textStrong : selected ? "#24FFFFFF" : "transparent"
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 20
                                text: pageItem.modelData === -1 ? "All rows" : root.pageNames[pageItem.modelData]
                                color: pageItem.cursor ? Theme.bg : pageItem.selected ? Theme.textStrong : Theme.textDim
                                font.pixelSize: 18
                                font.weight: pageItem.selected ? Font.DemiBold : Font.Normal
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: { root.selectPage(pageItem.modelData); root.sidebarFocused = true }
                            }
                        }
                    }
                }

                Rectangle { Layout.fillHeight: true; implicitWidth: 1; color: "#1FFFFFFF" }

                // ---- rows ----
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: root.movingId !== ""
                            ? "Moving: Up/Down to move, Enter to drop, Back to cancel"
                            : root.selectedPage === -1
                                ? "Every saved row. Pick a page on the left to see and reorder its rows."
                                : "rows on " + root.pageNames[root.selectedPage] + ", in display order. The pinned rows always come first."
                        color: root.movingId !== "" ? Theme.accent : Theme.textDim
                        font.pixelSize: 16
                        font.weight: root.movingId !== "" ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: root.shown.length === 0
                        text: root.selectedPage === -1 ? "No rows yet. Choose \"+ New row\" to make one."
                            : "No rows on this page yet."
                        color: Theme.textDim
                        font.pixelSize: 18
                        Layout.topMargin: 12
                    }

                    ListView {
                        id: rowList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 8
                        model: root.shown
                        currentIndex: root.currentRow
                        highlightRangeMode: ListView.ApplyRange
                        preferredHighlightBegin: 0
                        preferredHighlightEnd: height
                        interactive: true

                        delegate: Rectangle {
                            id: rowItem
                            required property int index
                            required property var modelData
                            readonly property bool isCurrent: !root.sidebarFocused && root.currentRow === index
                            readonly property bool isMoving: root.movingId === modelData.id
                            readonly property bool rowEnabled: modelData.enabled !== false
                            width: ListView.view.width
                            height: 72
                            radius: 12
                            color: isMoving ? Theme.accent : isCurrent ? "#262A33" : Theme.surface
                            Behavior on color { ColorAnimation { duration: 120 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 20
                                anchors.rightMargin: 14
                                spacing: 10

                                Text {
                                    visible: root.selectedPage !== -1
                                    text: (rowItem.index + 1) + "."
                                    color: rowItem.isMoving ? Theme.bg : Theme.textFaint
                                    font.pixelSize: 18
                                    font.weight: Font.DemiBold
                                    Layout.preferredWidth: 32
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        Layout.fillWidth: true
                                        text: (rowItem.isMoving ? "↕  " : "") + (rowItem.modelData.title || "(untitled)")
                                        elide: Text.ElideRight
                                        color: rowItem.isMoving ? Theme.bg : rowItem.rowEnabled ? Theme.textStrong : Theme.textFaint
                                        font.pixelSize: 19
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: {
                                            const m = rowItem.modelData
                                            const type = m.mediaType === "tv" ? "TV Shows"
                                                : m.mediaType === "" ? "TV Shows & Movies" : "Movies"
                                            if (m.builtIn) return "Pinned to the top  ·  " + type
                                            const trend = m.sortBy === "trending.day" ? "Trending today  ·  "
                                                : m.sortBy === "trending.week" ? "Trending this week  ·  " : ""
                                            return trend + type + "  ·  Shown on: " + root.pagesText(m)
                                        }
                                        elide: Text.ElideRight
                                        color: rowItem.isMoving ? "#5A3C10" : Theme.textDim
                                        font.pixelSize: 15
                                    }
                                }

                                Repeater {
                                    model: rowItem.isMoving ? [] : root.actionsFor(rowItem.modelData)
                                    delegate: ActionButton {
                                        required property int index
                                        required property string modelData
                                        text: modelData === "move" ? "Move"
                                            : modelData === "toggle" ? (rowItem.rowEnabled ? "On" : "Off")
                                                : modelData === "edit" ? "Edit"
                                                    : (root.confirmDeleteId === rowItem.modelData.id ? "Press again" : "Delete")
                                        filled: modelData === "toggle" && rowItem.rowEnabled
                                        danger: modelData === "delete" && root.confirmDeleteId === rowItem.modelData.id
                                        active: rowItem.isCurrent && root.currentAction === index
                                        onActivated: {
                                            root.sidebarFocused = false
                                            root.currentRow = rowItem.index
                                            root.currentAction = index
                                            root.runAction(rowItem.index, index)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Item { Layout.fillWidth: true }
                        ActionButton {
                            text: "+  New row"
                            implicitWidth: 160; implicitHeight: 48
                            active: !root.sidebarFocused && root.currentRow === -1 && root.currentAction === 0
                            onActivated: root.runAction(-1, 0)
                        }
                        ActionButton {
                            text: "Close"
                            implicitWidth: 140; implicitHeight: 48
                            active: !root.sidebarFocused && root.currentRow === -1 && root.currentAction === 1
                            onActivated: root.runAction(-1, 1)
                        }
                    }
                }
            }
        }
    }
}
