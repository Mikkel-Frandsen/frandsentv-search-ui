import QtQuick
import QtQuick.Controls
import "Theme.js" as Theme
import FrandsenTV.Ui 1.0

// Settings: text, row and top bar sizes. A panel on the right, so the home page
// stays visible on the left and every change shows there at once. Changes are
// saved straight away (UiSettings.h), so there is no Save button.
//
// Remote: Up/Down picks a setting, Left/Right changes it (hold to repeat),
// OK on a setting puts that one back to its default (on a tick box: ticks or
// unticks it), OK on "Reset all" resets everything, Back closes.
Popup {
    id: root

    // kind "px": the value is a pixel size. kind "scale": shown as a percentage
    // of the default, so 100% is the look you started with. kind "slider":
    // 0..100 as is, drawn as a track with a knob. kind "choice": an index into
    // `options`, Left/Right step through them. kind "check": a tick box, 1 = ticked.
    // "section" starts a new heading when it differs from the row above.
    readonly property var items: [
        { section: "Hero",         key: "heroGap",          label: "Space above",       kind: "px",    step: 4, min: 0,  max: 300 },
        { section: "Hero",         key: "heroLabelSize",    label: "Row title size",    kind: "px",    step: 1, min: 12, max: 48 },
        { section: "Hero",         key: "titleSize",        label: "Title size",        kind: "px",    step: 4, min: 32, max: 160 },
        { section: "Hero",         key: "heroMetaSize",     label: "Metadata size",     kind: "px",    step: 1, min: 12, max: 56 },
        { section: "Hero",         key: "descSize",         label: "Description size",  kind: "px",    step: 1, min: 14, max: 56 },
        { section: "Nav bar",      key: "navScale",         label: "Nav bar size",      kind: "scale", step: 5, min: 70, max: 200 },
        { section: "Nav bar",      key: "navTextSize",      label: "Nav bar text size", kind: "px",    step: 1, min: 12, max: 48 },
        { section: "Nav bar",      key: "navTabsPos",       label: "Tab position",      kind: "slider", step: 5, min: 0, max: 100 },
        { section: "Top 10",       key: "top10Country",     label: "Country",           kind: "choice", options: ["Denmark", "USA"] },
        { section: "Top 10",       key: "top10HomeSeries",  label: "Series row on Home", kind: "check" },
        { section: "Top 10",       key: "top10HomeMovies",  label: "Movies row on Home", kind: "check" },
        { section: "Rows",         key: "rowTitleSize",     label: "Row title size",    kind: "px",    step: 2, min: 16, max: 90 },
        { section: "Rows",         key: "cardScale",        label: "Row size",          kind: "scale", step: 5, min: 50, max: 160 },
        { section: "Details page", key: "detailsTitleSize", label: "Title size",        kind: "px",    step: 4, min: 24, max: 160 },
        { section: "Details page", key: "detailsMetaSize",  label: "Metadata size",     kind: "px",    step: 1, min: 12, max: 56 },
        { section: "Details page", key: "detailsDescSize",  label: "Description size",  kind: "px",    step: 1, min: 12, max: 56 },
        { section: "Details page", key: "seasonTitleSize",  label: "Seasons title size", kind: "px",   step: 1, min: 12, max: 48 },
        { section: "Details page", key: "episodeScale",     label: "Seasons size",      kind: "scale", step: 5, min: 50, max: 200 },
        { section: "Details page", key: "similarTitleSize", label: "“More like this” title size", kind: "px", step: 2, min: 16, max: 90 },
        { section: "Details page", key: "similarScale",     label: "“More like this” size", kind: "scale", step: 5, min: 50, max: 160 }
    ]
    readonly property int resetRow: items.length

    property int current: 0

    function openPanel() {
        current = 0
        open()
        list.forceActiveFocus()
    }

    function def(key) { return Number(Ui.defaults[key]) }
    // What the row shows: "40 px" or "105%"
    function shown(it) {
        const v = Number(Ui[it.key])
        if (it.kind === "choice") return it.options[Math.round(v)] || it.options[0]
        if (it.kind === "check") return ""
        return it.kind === "px" ? Math.round(v) + " px"
                                : Math.round(v / def(it.key) * 100) + "%"
    }
    function isDefault(it) { return Math.abs(Number(Ui[it.key]) - def(it.key)) < 1e-6 }
    function atMin(it) { return it.kind === "choice" ? position(it) <= 0 : position(it) <= it.min + 1e-6 }
    function atMax(it) { return it.kind === "choice" ? position(it) >= it.options.length - 1 : position(it) >= it.max - 1e-6 }
    function isOn(it) { return Number(Ui[it.key]) > 0.5 }

    // px for "px" rows, percent of default for "scale" rows
    function position(it) {
        const v = Number(Ui[it.key])
        return it.kind === "scale" ? v / def(it.key) * 100 : v
    }
    function change(it, dir) {
        if (it.kind === "check") { Ui[it.key] = dir > 0 ? 1 : 0; return }
        if (it.kind === "choice") {
            Ui[it.key] = Math.max(0, Math.min(it.options.length - 1, Math.round(position(it)) + dir))
            return
        }
        const p = Math.max(it.min, Math.min(it.max, Math.round(position(it) / it.step + dir) * it.step))
        const v = it.kind === "scale" ? def(it.key) * p / 100 : p
        Ui[it.key] = Math.round(v * 10000) / 10000
    }
    function reset(it) { Ui[it.key] = def(it.key) }
    function resetAll() { items.forEach(it => reset(it)) }

    parent: Overlay.overlay
    x: parent ? parent.width - width : 0
    y: 0
    width: parent ? Math.max(560, Math.round(parent.width * 0.36)) : 640
    height: parent ? parent.height : 720
    modal: true
    focus: true
    padding: 0
    closePolicy: Popup.CloseOnEscape
    Overlay.modal: Item {}                 // no dimming: the page is the preview

    enter: Transition {
        NumberAnimation { property: "x"; from: root.parent.width; to: root.parent.width - root.width
                          duration: 200; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120 }
    }

    background: Rectangle {
        color: "#141619"
        Rectangle { width: 1; height: parent.height; color: "#22FFFFFF" }
    }

    contentItem: Item {
        Keys.onBackPressed: root.close()
        Keys.onEscapePressed: root.close()

        Column {
            id: header
            x: 48; y: 56
            width: parent.width - 96
            spacing: 8
            Text {
                text: "Settings"
                color: Theme.textStrong
                font.pixelSize: 40
                font.weight: Font.Bold
            }
            Text {
                width: parent.width
                text: "◀ ▶ change   ·   OK resets one   ·   Back closes"
                color: Theme.textFaint
                font.pixelSize: 18
                wrapMode: Text.WordWrap
            }
        }

        ListView {
            id: list
            anchors.top: header.bottom
            anchors.topMargin: 32
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 32
            anchors.rightMargin: 32
            clip: true
            spacing: 6
            focus: true
            interactive: false
            currentIndex: root.current
            highlightMoveDuration: 0
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: 80
            preferredHighlightEnd: height - 120

            // The settings, then "Reset all"
            model: root.items.length + 1

            Keys.onUpPressed:   root.current = Math.max(0, root.current - 1)
            Keys.onDownPressed: root.current = Math.min(root.resetRow, root.current + 1)
            Keys.onLeftPressed:  if (root.current < root.resetRow) root.change(root.items[root.current], -1)
            Keys.onRightPressed: if (root.current < root.resetRow) root.change(root.items[root.current], +1)
            function activate() {
                if (root.current === root.resetRow) { root.resetAll(); return }
                const it = root.items[root.current]
                if (it.kind === "check") Ui[it.key] = root.isOn(it) ? 0 : 1
                else root.reset(it)
            }
            Keys.onReturnPressed: activate()
            Keys.onEnterPressed: activate()

            delegate: Item {
                id: row
                required property int index
                readonly property bool isReset: index === root.resetRow
                readonly property var it: isReset ? null : root.items[index]
                readonly property bool sel: root.current === index
                // Section heading above the first setting of each section
                readonly property string heading: !it ? ""
                    : (index === 0 || root.items[index - 1].section !== it.section) ? it.section : ""
                readonly property int headH: heading ? (index === 0 ? 44 : 68) : 0

                width: ListView.view.width
                height: (isReset ? 96 : (it.hint ? 96 : 76)) + headH

                Text {
                    visible: row.heading !== ""
                    x: 20
                    y: row.headH - height - 10
                    text: row.heading.toUpperCase()
                    color: Theme.accent
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.6
                }

                Item {
                    id: body
                    anchors.fill: parent
                    anchors.topMargin: row.headH

                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: row.isReset ? 20 : 0
                    radius: 14
                    color: row.sel ? (row.isReset ? Theme.textStrong : "#26FFFFFF") : "transparent"
                    border.width: row.sel && !row.isReset ? 2 : 0
                    border.color: Theme.textStrong
                }

                // ---- a setting ----
                Column {
                    visible: !row.isReset
                    anchors.left: parent.left
                    anchors.leftMargin: 20
                    anchors.right: row.it && row.it.kind === "check" ? parent.right : valueBox.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text {
                        width: parent.width
                        text: row.it ? row.it.label : ""
                        color: row.sel ? Theme.textStrong : Theme.text
                        font.pixelSize: 24
                        font.weight: row.sel ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: !!(row.it && row.it.hint)
                        text: row.it && row.it.hint ? row.it.hint : ""
                        color: Theme.textFaint
                        font.pixelSize: 16
                    }
                }

                // Tick box rows
                Rectangle {
                    visible: !!row.it && row.it.kind === "check"
                    anchors.right: parent.right
                    anchors.rightMargin: 24
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34; height: 34; radius: 8
                    readonly property bool on: !!row.it && root.isOn(row.it)
                    color: on ? Theme.accent : "transparent"
                    border.width: on ? 0 : 2
                    border.color: row.sel ? Theme.textStrong : "#4A4E57"
                    Text {
                        anchors.centerIn: parent
                        visible: parent.on
                        text: "✓"
                        color: Theme.bg
                        font.pixelSize: 24
                        font.weight: Font.Black
                    }
                }

                Row {
                    id: valueBox
                    visible: !row.isReset && !(row.it && row.it.kind === "check")
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Text {
                        text: "◀"
                        font.pixelSize: 20
                        anchors.verticalCenter: parent.verticalCenter
                        color: row.it && root.atMin(row.it) ? "#33FFFFFF" : (row.sel ? Theme.textStrong : Theme.textFaint)
                    }
                    // Slider rows: a track with a knob instead of a number
                    Item {
                        visible: !!row.it && row.it.kind === "slider"
                        width: 150; height: 24
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width; height: 4; radius: 2
                            color: "#33FFFFFF"
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: knob.x + knob.width / 2; height: 4; radius: 2
                            color: Theme.accent
                        }
                        Rectangle {
                            id: knob
                            width: 22; height: 22; radius: 11
                            anchors.verticalCenter: parent.verticalCenter
                            x: row.it ? (parent.width - width) * root.position(row.it) / 100 : 0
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
                        font.pixelSize: 24
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: "▶"
                        font.pixelSize: 20
                        anchors.verticalCenter: parent.verticalCenter
                        color: row.it && root.atMax(row.it) ? "#33FFFFFF" : (row.sel ? Theme.textStrong : Theme.textFaint)
                    }
                }

                // ---- "Reset all" ----
                Text {
                    visible: row.isReset
                    anchors.fill: parent
                    anchors.topMargin: 20
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "↺  Reset all to defaults"
                    color: row.sel ? Theme.bg : Theme.textDim
                    font.pixelSize: 22
                    font.weight: Font.DemiBold
                }
                }   // body
            }
        }
    }
}
