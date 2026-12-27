
import QtQuick
import "../components/Theme.js" as Theme
import FrandsenTV.Ui 1.0

// The "Games" tab (page 4 in Main.qml's pageLoader).
//
//   left rail:  Recently played, Favourites, then one entry per system, Rescan
//   right:      box-art grid of the selected entry
//
// Remote / keyboard / gamepad (through GamepadNav):
//   arrows move, OK plays, Back goes grid -> list -> top bar,
//   Up from the top goes to the top bar,
//   Menu (gamepad Y, keyboard F) toggles favourite.
//
// The game list comes from the core (Main.qml sets `games`), the systems and
// the actual launch come from `launcher` (GameLauncher).
FocusScope {
    id: root

    signal exitUp()
    signal rescanRequested()
    signal favoriteToggled(int gameId, bool favorite)

    // [{ id, system, title, path, region, art, last_played, play_count, playtime, favorite }]
    property var games: []
    property var launcher: null
    property bool scanning: false        // Main.qml: true from rescan until gamesReceived
    property string romRoot: "/srv/games/roms"

    Component.onCompleted: rebuild()
    onLauncherChanged: rebuild()

    function showMessage(text) {
        toast.text = text
        toastTimer.restart()
    }

    // ---- sections ----------------------------------------------------------
    property var sections: []
    readonly property var section: sections[rail.currentIndex] || null
    readonly property var items: section && section.items ? section.items : []
    readonly property var current: grid.activeFocus ? (items[grid.currentIndex] || null) : null

    onGamesChanged: rebuild()
    Connections {
        target: root.launcher
        ignoreUnknownSignals: true
        function onSystemsChanged() { root.rebuild() }
        // The cover takes the keys while a game runs, then hands them back
        function onRunningChanged() {
            if (root.launcher.running) runningCover.forceActiveFocus()
            else if (runningCover.activeFocus) (root.items.length ? grid : rail).forceActiveFocus()
        }
        function onFailed(reason) { root.showMessage(reason) }
    }

    function rebuild() {
        const keepKey = section ? section.key : ""
        const keepGame = current ? current.id : -1
        const all = games || []
        let out = []

        const recent = all.filter(g => g.last_played > 0)
            .sort((a, b) => b.last_played - a.last_played).slice(0, 18)
        if (recent.length) out.push({ key: "recent", name: "Recently played", items: recent })

        const favs = all.filter(g => g.favorite)
        if (favs.length) out.push({ key: "fav", name: "Favourites", items: favs })

        // Systems in the launcher's order, then any folder it doesn't know
        let bySystem = {}
        for (const g of all) (bySystem[g.system] = bySystem[g.system] || []).push(g)
        let ids = launcher ? launcher.systemIds.filter(id => bySystem[id]) : []
        for (const id in bySystem) if (ids.indexOf(id) < 0) ids.push(id)
        for (const id of ids) {
            // No launcher wired up yet: still list the games, they just can't start
            const info = launcher ? launcher.system(id)
                : { id: id, name: id, color: Theme.surfaceHi, coreFound: true, coreName: "",
                    biosMissing: [], biosOptional: true, note: "", known: true }
            out.push({ key: "sys:" + id, name: info.name, info: info, items: bySystem[id] })
        }

        out.push({ key: "rescan", name: "Rescan library", action: true, items: [] })
        sections = out

        // Stay where the user was
        let idx = out.findIndex(s => s.key === keepKey)
        rail.currentIndex = idx >= 0 ? idx : 0
        if (keepGame >= 0) {
            const gi = items.findIndex(g => g.id === keepGame)
            if (gi >= 0) grid.currentIndex = gi
        }
        if (grid.activeFocus && items.length === 0) rail.forceActiveFocus()
    }

    function play(game) {
        if (!game) return
        if (!launcher) { showMessage("The game launcher isn't connected (Main.qml: item.launcher = gameLauncher)."); return }
        if (launcher.running) return
        launcher.launch(game)          // failures come back through onFailed
    }

    function ago(secs) {
        if (!secs) return ""
        const d = Math.floor(Date.now() / 1000 - secs)
        if (d < 3600) return "just now"
        if (d < 86400) return Math.floor(d / 3600) + " h ago"
        if (d < 86400 * 2) return "yesterday"
        if (d < 86400 * 60) return Math.floor(d / 86400) + " days ago"
        return Math.floor(d / (86400 * 30)) + " months ago"
    }
    function playtime(s) {
        if (!s || s < 60) return ""
        if (s < 3600) return Math.round(s / 60) + " min played"
        return (s / 3600).toFixed(s < 36000 ? 1 : 0) + " h played"
    }
    function systemName(id) { return launcher ? launcher.system(id).name : id }

    // Why the selected system can't (fully) run, "" when it's fine
    function problem(info) {
        if (!info) return ""
        if (info.known === false) return "FrandsenTV doesn't know this folder name."
        if (!info.coreFound) return "Emulator not installed yet (" + info.coreName + "). Run install-emulation.sh."
        if (info.biosMissing.length && !info.biosOptional)
            return "Needs a BIOS file from your console: " + info.biosMissing.join(", ")
        if (info.biosMissing.length)
            return "Works without a BIOS, better with: " + info.biosMissing.join(", ")
        return ""
    }

    readonly property int cardW: Math.round(150 * Ui.gamesCardScale)
    readonly property int cardH: Math.round(200 * Ui.gamesCardScale)     // 3:4, most box art
    readonly property int gap: Math.round(22 * Ui.gamesCardScale)
    readonly property int railW: Math.round(300 * Theme.textScale / 1.6)

    Rectangle { anchors.fill: parent; color: Theme.bg }
    MouseArea { anchors.fill: parent }   // nothing underneath gets clicks

    // ---- heading -----------------------------------------------------------
    Column {
        id: heading
        anchors.left: parent.left
        anchors.leftMargin: 64
        anchors.top: parent.top
        anchors.topMargin: 32 + Math.round(Ui.gamesGap)
        spacing: 6
        Text {
            text: "GAMES"
            color: Theme.accent
            font.pixelSize: Math.round(Ui.gamesLabelSize)
            font.weight: Font.DemiBold
            font.letterSpacing: 2
        }
        Text {
            text: root.scanning ? "Looking for games…"
                : root.games.length === 1 ? "1 game" : root.games.length + " games"
            color: Theme.textStrong
            font.pixelSize: Math.round(Ui.gamesCountSize)
            font.weight: Font.DemiBold
        }
    }

    // ---- left rail ---------------------------------------------------------
    ListView {
        id: rail
        anchors.left: parent.left
        anchors.leftMargin: 64 - 16
        anchors.top: heading.bottom
        anchors.topMargin: 28
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 32
        width: root.railW
        focus: true
        model: root.sections
        spacing: 4
        highlightMoveDuration: Theme.anim
        preferredHighlightBegin: 60
        preferredHighlightEnd: height - 60
        highlightRangeMode: ListView.ApplyRange

        onCurrentIndexChanged: grid.currentIndex = 0

        function enter() {
            const s = root.section
            if (!s) return
            if (s.action) { root.rescanRequested(); return }
            if (root.items.length) grid.forceActiveFocus()
        }
        Keys.onRightPressed: enter()
        Keys.onReturnPressed: enter()
        Keys.onEnterPressed: enter()
        Keys.priority: Keys.BeforeItem
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Back || event.key === Qt.Key_Escape
                || (event.key === Qt.Key_Up && currentIndex === 0)) {
                root.exitUp(); event.accepted = true
            } else if (event.key === Qt.Key_Left) {
                event.accepted = true
            } else if (event.key === Qt.Key_Select) {
                enter(); event.accepted = true
            }
        }

        delegate: Item {
            id: row
            required property int index
            required property var modelData
            readonly property bool isCurrent: ListView.isCurrentItem
            readonly property bool focused: isCurrent && rail.activeFocus
            width: rail.width
            height: Math.round(Ui.gamesListSize * 34 / 15)

            Rectangle {
                anchors.fill: parent
                radius: 8
                color: row.focused ? Theme.textStrong : row.isCurrent ? Theme.surfaceHi : "transparent"
            }
            // System colour dot (accent for the collections)
            Rectangle {
                id: dot
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                width: 10; height: 10; radius: 5
                visible: !row.modelData.action
                color: row.modelData.info ? row.modelData.info.color : Theme.accent
                border.width: 1
                border.color: row.focused ? "#33000000" : "#33FFFFFF"
            }
            Text {
                anchors.left: dot.right
                anchors.leftMargin: 12
                anchors.right: count.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.action && root.scanning ? "Scanning…" : row.modelData.name
                elide: Text.ElideRight
                color: row.focused ? Theme.bg : row.modelData.action ? Theme.textDim : Theme.text
                font.pixelSize: Math.round(Ui.gamesListSize)        // Settings > Games > List text size
                font.weight: row.isCurrent ? Font.DemiBold : Font.Normal
            }
            Text {
                id: count
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.action ? "" : row.modelData.items.length
                color: row.focused ? Theme.bg : Theme.textFaint
                font.pixelSize: Math.round(Ui.gamesListSize * 12 / 15)
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { rail.currentIndex = row.index; rail.forceActiveFocus(); if (row.modelData.action) rail.enter() }
            }
        }
    }

    // ---- right side --------------------------------------------------------
    Item {
        id: right
        anchors.left: rail.right
        anchors.leftMargin: 40
        anchors.right: parent.right
        anchors.rightMargin: 48
        anchors.top: rail.top
        anchors.bottom: parent.bottom

        // Emulator / BIOS note for the selected system
        Text {
            id: sysNote
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.right: parent.right
            readonly property string warn: root.section && root.section.info ? root.problem(root.section.info) : ""
            readonly property string note: root.section && root.section.info ? (root.section.info.note || "") : ""
            text: warn || note
            visible: text.length > 0
            height: text.length > 0 ? Theme.fs(12) + 18 : 0
            color: warn ? Theme.accent : Theme.textFaint
            font.pixelSize: Theme.fs(12)
            elide: Text.ElideRight
        }

        GridView {
            id: grid
            anchors.top: sysNote.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: info.top
            anchors.bottomMargin: 12
            model: root.items
            // Spread the columns over the full width, cards stay their size
            cellWidth: Math.floor((width - 32) / columns)
            cellHeight: root.cardH + root.gap
            // Room for the focused card's scale and ring
            topMargin: 22; leftMargin: 16; rightMargin: 16; bottomMargin: 22
            highlightMoveDuration: 0
            keyNavigationEnabled: true
            preferredHighlightBegin: root.cardH * 0.3
            preferredHighlightEnd: height - root.cardH * 1.3
            highlightRangeMode: GridView.ApplyRange

            readonly property int columns: Math.max(1, Math.floor((width - 32) / (root.cardW + root.gap)))

            Keys.priority: Keys.BeforeItem
            Keys.onPressed: event => {
                const k = event.key
                if (k === Qt.Key_Back || k === Qt.Key_Escape) {
                    rail.forceActiveFocus(); event.accepted = true
                } else if (k === Qt.Key_Up && currentIndex < columns) {
                    root.exitUp(); event.accepted = true
                } else if (k === Qt.Key_Left && currentIndex % columns === 0) {
                    rail.forceActiveFocus(); event.accepted = true
                } else if (k === Qt.Key_Right && (currentIndex % columns === columns - 1 || currentIndex === count - 1)) {
                    event.accepted = true                    // don't wrap to the next line
                } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Select) {
                    root.play(root.items[currentIndex]); event.accepted = true
                } else if (k === Qt.Key_Menu || k === Qt.Key_F) {
                    const g = root.items[currentIndex]
                    if (g) root.favoriteToggled(g.id, !g.favorite)
                    event.accepted = true
                }
            }

            delegate: Item {
                id: cell
                required property int index
                required property var modelData
                readonly property bool selected: GridView.isCurrentItem && grid.activeFocus
                readonly property var sys: root.launcher ? root.launcher.system(modelData.system) : ({})
                width: grid.cellWidth
                height: grid.cellHeight
                z: selected ? 1 : 0

                Item {
                    id: card
                    width: root.cardW
                    height: root.cardH
                    scale: cell.selected ? Theme.focusScale : 1.0
                    opacity: cell.selected || !grid.activeFocus ? 1.0 : 0.78
                    Behavior on scale   { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Theme.anim } }

                    Rectangle {
                        id: frame
                        anchors.fill: parent
                        radius: 8
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.darker(cell.sys.color || Theme.surfaceHi, 1.5) }
                            GradientStop { position: 1.0; color: Qt.darker(cell.sys.color || Theme.surfaceHi, 3.2) }
                        }

                        // No box art: system name on top, title in the middle
                        Text {
                            anchors.left: parent.left; anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 12
                            visible: art.status !== Image.Ready
                            text: (cell.sys.name || "").toUpperCase()
                            color: "#B3FFFFFF"
                            font.pixelSize: Math.round(9 * Ui.gamesCardScale)
                            font.weight: Font.DemiBold
                            font.letterSpacing: 1
                            elide: Text.ElideRight
                        }
                        Text {
                            anchors.fill: parent
                            anchors.margins: 12
                            anchors.topMargin: 30
                            visible: art.status !== Image.Ready
                            text: cell.modelData.title
                            color: Theme.textStrong
                            font.pixelSize: Math.round(14 * Ui.gamesCardScale)
                            font.weight: Font.DemiBold
                            wrapMode: Text.WordWrap
                            maximumLineCount: 5
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                        }

                        Image {
                            id: art
                            anchors.fill: parent
                            source: cell.modelData.art || ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: Math.ceil(root.cardW * Theme.focusScale)
                            visible: status === Image.Ready
                        }

                        // Favourite marker
                        Rectangle {
                            anchors.right: parent.right; anchors.top: parent.top
                            anchors.margins: 8
                            width: 12; height: 12; radius: 6
                            color: Theme.accent
                            visible: cell.modelData.favorite === true
                        }
                    }
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -Theme.focusRing - 1
                        radius: frame.radius + Theme.focusRing
                        color: "transparent"
                        border.color: Theme.textStrong
                        border.width: Theme.focusRing
                        visible: cell.selected
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            grid.currentIndex = cell.index
                            grid.forceActiveFocus()
                            root.play(cell.modelData)
                        }
                    }
                }
            }
        }

        // Nothing here at all: say where the games go
        Column {
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.top: parent.top
            anchors.topMargin: 20
            width: Math.min(parent.width - 32, 900)
            spacing: 14
            visible: root.games.length === 0 && !root.scanning
            Text {
                text: "No games yet"
                color: Theme.textStrong
                font.pixelSize: Theme.fs(22)
                font.weight: Font.DemiBold
            }
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                color: Theme.textDim
                font.pixelSize: Theme.fs(14)
                lineHeight: 1.3
                text: "Copy your games into a folder per system under " + root.romRoot
                    + ", for example " + root.romRoot + "/snes or " + root.romRoot + "/psx."
                    + " Then choose Rescan library."
            }
        }

        // ---- focused game ---------------------------------------------------
        Column {
            id: info
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 28
            spacing: 4
            height: Theme.fs(20) + Theme.fs(13) + Theme.fs(12) + 24
            opacity: root.current ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.anim } }

            Text {
                width: parent.width
                text: root.current ? root.current.title : ""
                color: Theme.textStrong
                font.pixelSize: Theme.fs(20)
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                color: Theme.textDim
                font.pixelSize: Theme.fs(13)
                text: {
                    const g = root.current
                    if (!g) return ""
                    let parts = [root.systemName(g.system)]
                    if (g.region) parts.push(g.region)
                    const pt = root.playtime(g.playtime)
                    if (pt) parts.push(pt)
                    if (g.last_played) parts.push("last played " + root.ago(g.last_played))
                    return parts.join("  ·  ")
                }
            }
            Text {
                text: "OK to play   ·   Menu / Y: " + (root.current && root.current.favorite ? "remove favourite" : "favourite")
                    + "   ·   In a game: Select + Start to come back"
                color: Theme.textFaint
                font.pixelSize: Theme.fs(12)
            }
        }
    }

    // ---- message (launch problems) -----------------------------------------
    Rectangle {
        id: toastBox
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 24
        width: Math.min(toast.implicitWidth + 56, parent.width - 200)
        height: toast.implicitHeight + 32
        radius: 12
        color: Theme.surfaceHi
        border.color: Theme.accent
        border.width: 2
        opacity: toastTimer.running ? 1 : 0
        visible: opacity > 0
        z: 5
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
        Text {
            id: toast
            anchors.centerIn: parent
            width: Math.min(implicitWidth, toastBox.parent.width - 256)
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            color: Theme.textStrong
            font.pixelSize: Theme.fs(14)
        }
        Timer { id: toastTimer; interval: 7000 }
    }

    // ---- while a game runs -------------------------------------------------
    // RetroArch covers the screen; this is what's underneath while it starts
    // and the moment it quits. Keys are swallowed so nothing moves below.
    Rectangle {
        id: runningCover
        anchors.fill: parent
        z: 10
        color: Theme.bg
        visible: root.launcher ? root.launcher.running : false
        Keys.onPressed: event => {
            // A keyboard/remote can still get out if RetroArch never shows up
            if (event.key === Qt.Key_Back || event.key === Qt.Key_Escape) root.launcher.stop()
            event.accepted = true
        }
        MouseArea { anchors.fill: parent }
        Column {
            anchors.centerIn: parent
            spacing: 14
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "STARTING"
                color: Theme.accent
                font.pixelSize: Math.round(Ui.gamesLabelSize)
                font.weight: Font.DemiBold
                font.letterSpacing: 2
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.launcher ? root.launcher.title : ""
                color: Theme.textStrong
                font.pixelSize: Theme.fs(28)
                font.weight: Font.Bold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Select + Start on the controller comes back here"
                color: Theme.textDim
                font.pixelSize: Theme.fs(14)
            }
        }
    }
}
