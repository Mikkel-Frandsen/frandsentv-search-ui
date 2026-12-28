import QtQuick
import QtQuick.Controls
import "Theme.js" as Theme
import "settings/SettingsModel.js" as Model
import "settings" as Settings
import FrandsenTV.Ui 1.0

// Settings (replaces SettingsPanel.qml). Three tabs at the top: Visual, .env and Rows.
//
// Visual
// 1. Opens on a grid of pages (Home & rows, Details, People, Player, Games, Apps, Search, Top bar).
//    Each tile is a live sketch of that page and says how many of its options you changed.
// 2. OK opens one page: its sketch large on the left, only its options on the right.
//    The option you're on is outlined in orange on the sketch.
//
// Remote: picker   arrows move, OK opens, Back closes Settings.
//         editor   Up/Down picks, Left/Right changes (saved at once), OK resets that one
//                  (on a switch: flips it), "Reset this page" at the bottom, Back to the grid.
//
// .env   the API keys: edit, check, see whether they work (settings/KeysPane.qml, talks to
// Rows   shortcuts into the row manager; emits rowsRequested(page) and closes.
//
// Tabs: Up from the top of a tab goes to the tab bar, Left/Right switches, Down goes back in.
//
// The options themselves live in settings/SettingsModel.js, the sketches in settings/Preview*.qml.
// Everything is laid out on a 1920x1080 canvas and scaled to the screen.
Popup {
    id: root

    property string mode: "picker"           // "picker" | "editor"
    property int tile: 0                     // focused tile in the picker
    property var page: null                  // the open page (an entry of Model.pages)
    property var rows: []                    // Model.flat(page)
    property int current: 0                  // focused row in the editor (rows.length = Reset)
    property bool longTitle: false           // "Two-line title" preview switch, never saved
    property int tab: 0                      // 0 Visual, 1 .env, 2 Rows
    readonly property var tabNames: ["Visual", ".env", "Rows"]

    // Your SettingsManager, exposed to QML as "settingsManager" (context property).
    // Main.qml may also set it directly: SettingsScreen { manager: mySettings }
    property var manager: typeof settingsManager !== "undefined" ? settingsManager : null

    // Rows tab: Main.qml opens the row manager for this page (0 Home, 1 TV, 2 Movies, -1 all)
    signal rowsRequested(int page)

    // Kept from SettingsPanel so Main.qml only changes the type name
    function openPanel() {
        mode = "picker"
        longTitle = false
        open()
        focusContent()
    }
    // Into the current tab's content
    function focusContent() {
        picker.forceActiveFocus()
        if (tab === 0) grid.forceActiveFocus()
        else if (tab === 1) keysPane.forceActiveFocus()
        else rowsPane.forceActiveFocus()
    }
    function openPage(i) {
        tile = i
        page = Model.pages[i]
        rows = Model.flat(page)
        current = 0
        mode = "editor"
        optionList.positionViewAtBeginning()
        optionList.forceActiveFocus()
    }
    function backToPicker() {
        mode = "picker"
        focusContent()
    }

    // ---- values -------------------------------------------------------------------
    function def(it) { return it.preview ? 0 : Number(Ui.defaults[it.key]) }
    function value(it) { return it.preview ? (longTitle ? 1 : 0) : Number(Ui[it.key]) }
    function setValue(it, v) {
        if (it.preview) longTitle = v > 0.5
        else Ui[it.key] = v
    }
    // px / num / slider as is, scale as a percentage of its default, choice as an index
    function position(it) {
        const v = value(it)
        return it.kind === "scale" ? v / def(it) * 100 : v
    }
    function isDefault(it) { return it.preview || Math.abs(value(it) - def(it)) < 1e-6 }
    function isOn(it) { return value(it) > 0.5 }
    function atMin(it) { return it.kind === "choice" ? position(it) <= 0 : position(it) <= it.min + 1e-6 }
    function atMax(it) { return it.kind === "choice" ? position(it) >= it.options.length - 1 : position(it) >= it.max - 1e-6 }
    function shown(it) {
        const v = value(it)
        if (it.kind === "choice") return it.options[Math.round(v)] || it.options[0]
        if (it.kind === "check" || it.kind === "slider") return ""
        if (it.kind === "scale") return Math.round(v / def(it) * 100) + "%"
        if (it.kind === "num") return String(Math.round(v))
        return Math.round(v) + " px"
    }
    function defaultText(it) {
        if (it.preview) return ""
        const d = def(it)
        if (it.kind === "check") return d > 0.5 ? "on" : "off"
        if (it.kind === "choice") return it.options[Math.round(d)]
        if (it.kind === "scale") return "100%"
        if (it.kind === "num" || it.kind === "slider") return String(Math.round(d))
        return Math.round(d) + " px"
    }
    function change(it, dir) {
        if (it.kind === "check") { setValue(it, dir > 0 ? 1 : 0); return }
        if (it.kind === "choice") {
            setValue(it, Math.max(0, Math.min(it.options.length - 1, Math.round(position(it)) + dir)))
            return
        }
        const p = Math.max(it.min, Math.min(it.max, Math.round(position(it) / it.step + dir) * it.step))
        const v = it.kind === "scale" ? def(it) * p / 100 : p
        setValue(it, Math.round(v * 10000) / 10000)
    }
    function activate(it) {
        if (it.kind === "check") setValue(it, isOn(it) ? 0 : 1)
        else setValue(it, def(it))
    }
    function resetPage() {
        for (let i = 0; i < rows.length; ++i)
            if (!rows[i].it.preview) Ui[rows[i].it.key] = def(rows[i].it)
    }
    // How many options of a page differ from their defaults (shown on its tile)
    function changedCount(p) {
        let n = 0
        for (const s of p.sections)
            for (const it of s.items)
                if (!it.preview && Math.abs(Number(Ui[it.key]) - Number(Ui.defaults[it.key])) > 1e-6) n++
        return n
    }

    // ---- popup ----------------------------------------------------------------------
    parent: Overlay.overlay
    x: 0; y: 0
    width: parent ? parent.width : 1920
    height: parent ? parent.height : 1080
    modal: true
    focus: true
    padding: 0
    closePolicy: Popup.NoAutoClose            // Back is handled below (editor -> grid -> close)
    background: Rectangle { color: Theme.bg }

    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 } }
    exit:  Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120 } }

    contentItem: Item {
        // 1920x1080 canvas, scaled to whatever the screen is
        Item {
            id: canvas
            width: 1920; height: 1080
            readonly property real s: Math.min(parent.width / width, parent.height / height)
            scale: s
            transformOrigin: Item.TopLeft
            x: (parent.width - width * s) / 2
            y: (parent.height - height * s) / 2

            // =========================== picker ===========================
            FocusScope {
                id: picker
                anchors.fill: parent
                visible: root.mode === "picker"
                focus: root.mode === "picker"

                Keys.onBackPressed: root.close()
                Keys.onEscapePressed: root.close()

                Text { x: 110; y: 80; text: "Settings"; color: Theme.textStrong; font.pixelSize: 56; font.weight: Font.Bold }

                // ---- tabs ----
                FocusScope {
                    id: tabsBar
                    x: 110 - 22; y: 170
                    width: tabsRow.width; height: 56
                    Keys.onLeftPressed:  root.tab = Math.max(0, root.tab - 1)
                    Keys.onRightPressed: root.tab = Math.min(root.tabNames.length - 1, root.tab + 1)
                    Keys.onDownPressed:  root.focusContent()
                    Keys.onReturnPressed: root.focusContent()
                    Keys.onEnterPressed:  root.focusContent()
                    Row {
                        id: tabsRow
                        spacing: 8
                        Repeater {
                            model: root.tabNames
                            Item {
                                required property string modelData
                                required property int index
                                readonly property bool isCur: root.tab === index
                                readonly property bool foc: tabsBar.activeFocus && isCur
                                width: tl.implicitWidth + 44; height: 56
                                Rectangle { anchors.fill: parent; radius: 28; color: parent.foc ? Theme.textStrong : "transparent" }
                                Text { id: tl; anchors.centerIn: parent; text: parent.modelData
                                       color: parent.foc ? Theme.bg : parent.isCur ? Theme.textStrong : Theme.textDim
                                       font.pixelSize: 26; font.weight: parent.isCur ? Font.DemiBold : Font.Normal }
                                Rectangle { visible: parent.isCur && !parent.foc; anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                                            width: tl.implicitWidth; height: 3; radius: 1.5; color: Theme.accent }
                                MouseArea { anchors.fill: parent; onClicked: { root.tab = parent.index; root.focusContent() } }
                            }
                        }
                    }
                }
                Text {
                    x: 110; y: 246
                    text: ["Pick a page to adjust how it looks.   OK opens  \u00B7  Back closes",
                           "API keys the app uses. Edit one, then check that it works.   Back closes",
                           "Choose, hide and reorder the rows on each page.   Back closes"][root.tab]
                    color: Theme.textFaint; font.pixelSize: 22
                }

                // ---- .env ----
                Settings.KeysPane {
                    id: keysPane
                    x: 110; y: 310
                    width: 1700; height: 740
                    visible: root.tab === 1
                    manager: root.manager
                    onExitUp: tabsBar.forceActiveFocus()
                }

                // ---- Rows ----
                Settings.RowsPane {
                    id: rowsPane
                    x: 110; y: 310
                    width: 1700; height: 600
                    visible: root.tab === 2
                    onExitUp: tabsBar.forceActiveFocus()
                    onRowsRequested: page => { root.close(); root.rowsRequested(page) }
                }

                GridView {
                    id: grid
                    visible: root.tab === 0
                    x: 110 - 12; y: 300
                    width: 4 * cellWidth; height: parent.height - y
                    cellWidth: 440; cellHeight: 345
                    model: Model.pages
                    focus: true
                    interactive: false
                    currentIndex: root.tile
                    keyNavigationEnabled: false
                    Keys.onLeftPressed:  root.tile = Math.max(0, root.tile - 1)
                    Keys.onRightPressed: root.tile = Math.min(Model.pages.length - 1, root.tile + 1)
                    Keys.onUpPressed:    if (root.tile >= 4) root.tile -= 4; else tabsBar.forceActiveFocus()
                    Keys.onDownPressed:  root.tile = Math.min(Model.pages.length - 1, root.tile + 4)
                    Keys.onReturnPressed: root.openPage(root.tile)
                    Keys.onEnterPressed:  root.openPage(root.tile)

                    delegate: Item {
                        id: tileItem
                        required property var modelData
                        required property int index
                        readonly property bool sel: index === root.tile
                        readonly property int changed: root.changedCount(modelData)
                        width: 440; height: 345

                        // focus ring
                        Rectangle {
                            x: 12 - 8; y: 12 - 8
                            width: 400 + 16; height: 225 + 16
                            radius: 20
                            color: "transparent"
                            border.color: Theme.textStrong
                            border.width: 4
                            visible: tileItem.sel
                        }
                        Rectangle {
                            id: thumb
                            x: 12; y: 12
                            width: 400; height: 225
                            radius: 14
                            color: Theme.bg
                            border.color: "#2A2F36"; border.width: 2
                            clip: true
                            Loader {
                                // only the picker's tiles are drawn while it shows
                                active: root.visible && root.mode === "picker"
                                source: "settings/" + tileItem.modelData.preview
                                scale: 400 / 1920
                                transformOrigin: Item.TopLeft
                            }
                        }
                        Text {
                            x: 12; anchors.top: thumb.bottom; anchors.topMargin: 18
                            text: tileItem.modelData.name
                            color: Theme.textStrong; font.pixelSize: 26; font.weight: Font.Bold
                        }
                        Text {
                            x: 12; anchors.top: thumb.bottom; anchors.topMargin: 56
                            text: tileItem.modelData.sub + (tileItem.changed > 0
                                  ? "  \u00B7  <font color=\"" + Theme.accent + "\">" + tileItem.changed + " changed</font>" : "")
                            textFormat: Text.StyledText
                            color: Theme.textDim; font.pixelSize: 18
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.openPage(tileItem.index)
                        }
                    }
                }
            }

            // =========================== editor ===========================
            FocusScope {
                id: editor
                anchors.fill: parent
                visible: root.mode === "editor"
                focus: root.mode === "editor"

                readonly property var cur: root.current < root.rows.length ? root.rows[root.current].it : null

                Keys.onBackPressed: root.backToPicker()
                Keys.onEscapePressed: root.backToPicker()

                Row {
                    x: 48; y: 44
                    spacing: 12
                    Text { text: "Settings  \u203A"; color: Theme.textDim; font.pixelSize: 22; anchors.baseline: crumb.baseline }
                    Text { id: crumb; text: root.page ? root.page.name : ""; color: Theme.textStrong; font.pixelSize: 34; font.weight: Font.Bold }
                }

                // ---- the big live sketch ----
                Rectangle {
                    id: frame
                    x: 48; y: 120
                    width: 1216; height: 684
                    radius: 16
                    color: Theme.bg
                    border.color: "#2A2F36"; border.width: 2
                    clip: true

                    Loader {
                        id: previewLoader
                        active: root.visible && root.mode === "editor" && !!root.page
                        source: root.page ? "settings/" + root.page.preview : ""
                        scale: 1216 / 1920
                        transformOrigin: Item.TopLeft
                        onLoaded: item.longTitle = Qt.binding(() => root.longTitle)
                    }

                    // Orange box around the part the focused option changes
                    Rectangle {
                        id: mark
                        property rect r: Qt.rect(0, 0, 0, 0)
                        readonly property real k: 1216 / 1920
                        visible: r.width > 0 && editor.cur !== null
                        x: r.x * k - 8; y: r.y * k - 8
                        width: r.width * k + 16; height: r.height * k + 16
                        radius: 8
                        color: "transparent"
                        border.color: Theme.accent
                        border.width: 4
                    }
                    // Layout changes as you press Left/Right, so follow the part while the editor is open
                    Timer {
                        interval: 80
                        repeat: true
                        running: editor.visible
                        triggeredOnStart: true
                        onTriggered: {
                            const p = previewLoader.item
                            const it = editor.cur
                            const m = p && it && p.marks ? p.marks[it.key] : null
                            if (!m || !m.visible) { mark.r = Qt.rect(0, 0, 0, 0); return }
                            const tl = m.mapToItem(p, 0, 0)
                            mark.r = Qt.rect(tl.x, tl.y, Math.max(m.width, 8), Math.max(m.height, 8))
                        }
                    }
                }

                // ---- what the focused option does ----
                Column {
                    x: 48; y: 836
                    width: 1216
                    spacing: 8
                    Text {
                        text: editor.cur ? editor.cur.label : "Reset this page"
                        color: Theme.textStrong; font.pixelSize: 28; font.weight: Font.Bold
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        color: Theme.textDim; font.pixelSize: 22; lineHeight: 1.3
                        text: !editor.cur
                              ? "Puts every " + (root.page ? root.page.name : "") + " option back to its default. Other pages keep their changes."
                              : editor.cur.why + (editor.cur.preview ? "" : "  Default: " + root.defaultText(editor.cur) + ".")
                    }
                }

                // ---- options ----
                Rectangle {
                    x: 1312; y: 0
                    width: 608; height: 1080
                    color: "#141619"
                    Rectangle { width: 1; height: parent.height; color: "#22FFFFFF" }

                    Column {
                        id: sideHead
                        x: 48; y: 44
                        spacing: 8
                        Text { text: "Options"; color: Theme.textStrong; font.pixelSize: 40; font.weight: Font.Bold }
                        Text { text: "\u25C0 \u25B6 change   \u00B7   OK resets one   \u00B7   Back to pages"
                               color: Theme.textFaint; font.pixelSize: 18 }
                    }

                    ListView {
                        id: optionList
                        anchors.top: sideHead.bottom; anchors.topMargin: 24
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 32; anchors.rightMargin: 32
                        clip: true
                        spacing: 6
                        focus: true
                        interactive: false
                        model: root.rows.length + 1          // the options, then "Reset this page"
                        currentIndex: root.current
                        highlightMoveDuration: 0
                        highlightRangeMode: ListView.ApplyRange
                        preferredHighlightBegin: 80
                        preferredHighlightEnd: height - 120

                        Keys.onUpPressed:    root.current = Math.max(0, root.current - 1)
                        Keys.onDownPressed:  root.current = Math.min(root.rows.length, root.current + 1)
                        Keys.onLeftPressed:  if (editor.cur) root.change(editor.cur, -1)
                        Keys.onRightPressed: if (editor.cur) root.change(editor.cur, +1)
                        function ok() { if (editor.cur) root.activate(editor.cur); else root.resetPage() }
                        Keys.onReturnPressed: ok()
                        Keys.onEnterPressed:  ok()

                        delegate: Item {
                            id: row
                            required property int index
                            readonly property bool isReset: index === root.rows.length
                            readonly property var it: isReset ? null : root.rows[index].it
                            readonly property string heading: isReset || !root.rows[index].first ? "" : root.rows[index].section
                            readonly property bool sel: root.current === index
                            readonly property int headH: heading ? (index === 0 ? 44 : 64) : 0
                            width: ListView.view.width
                            height: (isReset ? 96 : 72) + headH

                            Text {
                                visible: row.heading !== ""
                                x: 20; y: row.headH - height - 10
                                text: row.heading.toUpperCase()
                                color: Theme.accent
                                font.pixelSize: 16; font.weight: Font.DemiBold; font.letterSpacing: 1.6
                            }

                            Item {
                                anchors.fill: parent
                                anchors.topMargin: row.headH

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.topMargin: row.isReset ? 20 : 0
                                    radius: 14
                                    color: row.sel ? (row.isReset ? Theme.textStrong : "#26FFFFFF") : "transparent"
                                    border.width: row.isReset ? 2 : (row.sel ? 2 : 0)
                                    border.color: row.isReset && !row.sel ? "#2A2F36" : Theme.textStrong
                                }

                                // label + a dot when changed from its default
                                Row {
                                    visible: !row.isReset
                                    x: 20
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 10
                                    Text {
                                        text: row.it ? row.it.label : ""
                                        color: row.sel ? Theme.textStrong : Theme.text
                                        font.pixelSize: 24
                                        font.weight: row.sel ? Font.DemiBold : Font.Normal
                                    }
                                    Rectangle {
                                        visible: !!row.it && !root.isDefault(row.it)
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 8; height: 8; radius: 4
                                        color: Theme.accent
                                    }
                                }

                                // switch
                                Rectangle {
                                    visible: !!row.it && row.it.kind === "check"
                                    readonly property bool on: !!row.it && root.isOn(row.it)
                                    anchors.right: parent.right; anchors.rightMargin: 20
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 64; height: 34; radius: 17
                                    color: on ? Theme.accent : "#4A4E57"
                                    Rectangle {
                                        width: 26; height: 26; radius: 13
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: parent.on ? parent.width - width - 4 : 4
                                        color: Theme.textStrong
                                        Behavior on x { NumberAnimation { duration: 120 } }
                                    }
                                }

                                // ◀ value ▶  (or a slider)
                                Row {
                                    visible: !row.isReset && !(row.it && row.it.kind === "check")
                                    anchors.right: parent.right; anchors.rightMargin: 16
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 10
                                    Text {
                                        text: "\u25C0"; font.pixelSize: 20
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: row.it && root.atMin(row.it) ? "#33FFFFFF" : (row.sel ? Theme.textStrong : Theme.textFaint)
                                    }
                                    Item {
                                        visible: !!row.it && row.it.kind === "slider"
                                        width: 150; height: 24
                                        anchors.verticalCenter: parent.verticalCenter
                                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: "#33FFFFFF" }
                                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: knob.x + knob.width / 2; height: 4; radius: 2; color: Theme.accent }
                                        Rectangle {
                                            id: knob
                                            width: 22; height: 22; radius: 11
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: row.it && row.it.kind === "slider" ? (parent.width - width) * (root.position(row.it) - row.it.min) / (row.it.max - row.it.min) : 0
                                            color: row.sel ? Theme.textStrong : Theme.textDim
                                        }
                                    }
                                    Text {
                                        visible: !row.it || row.it.kind !== "slider"
                                        width: row.it && row.it.kind === "choice" ? 150 : 110
                                        horizontalAlignment: Text.AlignHCenter
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: row.it ? root.shown(row.it) : ""
                                        color: row.it && !root.isDefault(row.it) ? Theme.accent : (row.sel ? Theme.textStrong : Theme.textDim)
                                        font.pixelSize: 24; font.weight: Font.DemiBold
                                    }
                                    Text {
                                        text: "\u25B6"; font.pixelSize: 20
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: row.it && root.atMax(row.it) ? "#33FFFFFF" : (row.sel ? Theme.textStrong : Theme.textFaint)
                                    }
                                }

                                Text {
                                    visible: row.isReset
                                    anchors.fill: parent; anchors.topMargin: 20
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    text: "\u21BA  Reset this page"
                                    color: row.sel ? Theme.bg : Theme.textDim
                                    font.pixelSize: 22; font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: { root.current = row.index; if (!row.it || row.it.kind === "check") optionList.ok() }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
