import QtQuick
import "../components"
import "../icons"
import "../components/Theme.js" as Theme
import FrandsenTV.Ui 1.0

// On-screen controls for PlayerView, driven entirely by the TV remote.
//
//   Overlay hidden:  Left/Right seek 10 s (as before), OK/Up/Down show it,
//                    Back closes the player. While a skip segment (intro,
//                    recap, outro) is playing, OK presses the Skip pill.
//   Overlay shown:   Up/Down move between the seek bar and the button row.
//                    On the seek bar Left/Right seek; on the buttons they move
//                    focus. OK presses the button. Back hides the overlay.
//   Audio/Subtitles: the button row turns into a row of track chips.
//                    Left/Right move, OK picks, Back/Up/Down closes.
//   It hides itself after a few seconds without input, unless paused.
FocusScope {
    id: root

    readonly property real bk: Ui.playerButtonScale     // Settings > Player > Button size

    // Bound from PlayerView.
    property var player              // the MpvVideoPlayer
    property string title: ""
    property string subtitle: ""
    property bool shown: false

    signal closeRequested()
    signal playNextRequested()
    property bool hasNext: false     // a next episode exists (bound from PlayerView)
    signal switchStreamRequested()
    property bool canSwitchStream: false   // false for YouTube

    readonly property real position: player ? player.position : 0
    readonly property real duration: player ? player.duration : 0
    readonly property bool paused: player ? player.paused : false

    // ---- skip segments ----------------------------------------------------
    // From the core: { intro: {start_ms, end_ms, confidence}, recap: ..., outro: ... }
    property var segments: ({})

    // The segment we are inside right now, or null. Low-confidence segments are
    // ignored, and the last second is left out so the pill does not flicker
    // when a skip lands exactly on the end.
    readonly property var activeSkip: {
        const ms = position * 1000
        for (const k of ["intro", "recap", "outro"]) {
            const s = segments[k]
            if (s && s.confidence >= 0.5 && ms >= s.start_ms && ms < s.end_ms - 1000)
                return { kind: k, end: s.end_ms / 1000 }
        }
        return null
    }
    readonly property string skipLabel: !activeSkip ? ""
        : (activeSkip.kind === "outro" && hasNext ? "Next episode" : "Skip " + activeSkip.kind)

    function doSkip() {
        if (!activeSkip) return
        if (activeSkip.kind === "outro" && hasNext) root.playNextRequested()
        else player.seek(activeSkip.end - position)       // seek() is relative
    }

    property int row: 1              // 0 = seek bar, 1 = buttons
    property int buttonIndex: 1      // starts on Play/Pause

    // Track menu ("" = closed, "audio" or "sub").
    property string menuKind: ""
    property var menuItems: []       // [{ id, label }]
    property int menuIndex: 0
    property var selectedId: ({ audio: undefined, sub: undefined })

    // ---- track names ------------------------------------------------------
    // Tracks arrive from MpvObject as "lang:id:Title", e.g. "eng:3:English (SDH)".
    // Edit this map to change how a language is shown.
    readonly property var languageNames: ({
        eng: "English",  en: "English",
        "en-us": "English",  "en-uk": "English",
        dan: "Danish",   da: "Danish",
        swe: "Swedish",  sv: "Swedish",
        nor: "Norwegian", nob: "Norwegian", nno: "Norwegian", no: "Norwegian",
        fin: "Finnish",  fi: "Finnish",
        ger: "German",   deu: "German",  de: "German",
        fre: "French",   fra: "French",  fr: "French",
        spa: "Spanish",  es: "Spanish",
        ita: "Italian",  it: "Italian",
        dut: "Dutch",    nld: "Dutch",   nl: "Dutch",
        por: "Portuguese", pt: "Portuguese",
        pol: "Polish",   pl: "Polish",
        jpn: "Japanese", ja: "Japanese",
        kor: "Korean",   ko: "Korean",
        chi: "Chinese",  zho: "Chinese", zh: "Chinese",
        ara: "Arabic",   ar: "Arabic",
        tur: "Turkish",  tr: "Turkish",
        rus: "Russian",  ru: "Russian"
    })
    // Title spellings that also mean a language ("Eng", "dansk", "Svenska").
    readonly property var titleAliases: ({
        eng: "English", english: "English",
        dansk: "Danish", danish: "Danish",
        svenska: "Swedish", swedish: "Swedish",
        norsk: "Norwegian", norwegian: "Norwegian",
        suomi: "Finnish", deutsch: "German", "français": "French",
        "español": "Spanish", italiano: "Italian", nederlands: "Dutch"
    })

    // "eng:3:English (SDH)" -> { lang: "eng", id: 3, title: "English (SDH)" }
    // Only the first two colons split, so titles may contain ':'.
    function parseTrack(str) {
        const a = str.indexOf(":")
        const b = str.indexOf(":", a + 1)
        if (a < 0 || b < 0) return null
        return { lang: str.slice(0, a).toLowerCase(),
            id: parseInt(str.slice(a + 1, b)),
            title: str.slice(b + 1).trim() }
    }

    // One naming scheme for every track:
    //   forced subs              -> "None"
    //   English / Eng / eng      -> "English"
    //   English (SDH), CC, HI    -> "English (SDH)"
    //   commentary audio         -> "English (Commentary)"
    function trackLabel(t, kind) {
        const lower = t.title.toLowerCase()
        if (kind === "sub" && lower.indexOf("forced") >= 0) return "None"

        // Title without any "(...)" / "[...]" part, e.g. "English (SDH)" -> "english"
        const bare = lower.replace(/[\(\[].*?[\)\]]/g, "").trim()
        let name = languageNames[t.lang] || titleAliases[bare]
        if (!name) {
            if (bare.length > 0) name = bare.charAt(0).toUpperCase() + bare.slice(1)
            else if (t.lang && t.lang !== "und") name = t.lang.toUpperCase()
            else name = "Track " + t.id
        }

        if (kind === "sub" && /\bsdh\b|\bcc\b|hearing|\bhi\b/.test(lower)) name += " (SDH)"
        if (kind === "audio" && lower.indexOf("commentary") >= 0) name += " (Commentary)"
        return name
    }

    // List for the menu. Subtitles always start with exactly one "None":
    // the first forced track if there is one, otherwise "subtitles off" (id -1).
    function buildTracks(kind) {
        const raw = (kind === "audio" ? player.audio : player.subtitles) || []
        const out = []
        let none = null
        for (let i = 0; i < raw.length; ++i) {
            const t = parseTrack(String(raw[i]))
            if (!t) continue
            const label = trackLabel(t, kind)
            if (label === "None") { if (!none) none = { id: t.id, label: label }; continue }
            out.push({ id: t.id, label: label })
        }
        // Two tracks with the same name: number them so they can be told apart.
        const seen = {}
        for (const item of out) seen[item.label] = (seen[item.label] || 0) + 1
        const count = {}
        for (const item of out) {
            if (seen[item.label] > 1) {
                count[item.label] = (count[item.label] || 0) + 1
                if (count[item.label] > 1) item.label += " " + count[item.label]
            }
        }
        if (kind === "sub") out.unshift(none || { id: -1, label: "None" })
        return out
    }

    function openMenu(kind) {
        menuItems = buildTracks(kind)
        if (menuItems.length === 0) return
        const cur = selectedId[kind]
        const at = menuItems.findIndex(m => m.id === cur)
        menuIndex = at >= 0 ? at : 0
        menuKind = kind
        hideTimer.stop()
    }
    function closeMenu() {
        menuKind = ""
        hideTimer.restart()
    }
    function chooseTrack(item) {
        // "audio" or "sub"; id -1 turns subtitles off.
        player.setTrack(menuKind, item.id)
        const ids = selectedId
        ids[menuKind] = item.id
        selectedId = ids
        closeMenu()
    }

    function show() {
        shown = true
        hideTimer.restart()
    }
    function hide() {
        shown = false
        row = 1
        buttonIndex = 1
    }
    function poke() { if (shown) hideTimer.restart() }

    function formatTime(s) {
        if (!isFinite(s) || s < 0) s = 0
        const h = Math.floor(s / 3600)
        const m = Math.floor((s % 3600) / 60)
        const sec = Math.floor(s % 60)
        const mm = (h > 0 && m < 10 ? "0" : "") + m
        return (h > 0 ? h + ":" : "") + mm + ":" + (sec < 10 ? "0" : "") + sec
    }

    // ---- buttons ----------------------------------------------------------
    // icon: "" = text only, "playpause" or "skip" = drawn icon (no glyphs).
    readonly property var skipButton: activeSkip
        ? [{ label: skipLabel, icon: "skip", action: () => root.doSkip() }]
        : []
    // During the outro the skip button already says "Next episode".
    readonly property var nextButton: hasNext && !(activeSkip && activeSkip.kind === "outro")
        ? [{ label: "Next episode", icon: "skip", action: () => root.playNextRequested() }]
        : []

    readonly property var buttons: [
        { label: "−10",       icon: "",          action: () => player.seek(-10) },
        { label: "",          icon: "playpause", action: () => player.togglePause() },
        { label: "+10",       icon: "",          action: () => player.seek(10) },
        { label: "Audio",     icon: "",          action: () => openMenu("audio") },
        { label: "Subtitles", icon: "",          action: () => openMenu("sub") }
    ].concat(streamButton, skipButton, nextButton)

    readonly property var streamButton: canSwitchStream
        ? [{ label: "Try another copy", icon: "", action: () => root.switchStreamRequested() }]
        : []

    // Buttons can disappear (skip segment ended, finale reached): keep focus on a real one
    onButtonsChanged: if (buttonIndex > buttons.length - 1) buttonIndex = buttons.length - 1

    Timer {
        id: hideTimer
        interval: 4000
        onTriggered: if (!root.paused && root.menuKind === "") root.hide()
    }
    // Keep the overlay up while paused, and start the countdown on resume.
    onPausedChanged: paused ? show() : hideTimer.restart()

    Keys.onPressed: (event) => {
        const k = event.key
        if (k === Qt.Key_MediaNext && hasNext) {
            root.playNextRequested()
            event.accepted = true
            return
        }
        if (!shown) {
            if ((k === Qt.Key_Return || k === Qt.Key_Enter) && activeSkip) {
                doSkip()
                event.accepted = true
                return
            }
            if (k === Qt.Key_Left)       player.seek(-10)
            else if (k === Qt.Key_Right) player.seek(10)
            else if (k === Qt.Key_Back || k === Qt.Key_Escape) root.closeRequested()
            else if (k === Qt.Key_Space || k === Qt.Key_MediaTogglePlayPause) player.togglePause()
            else if (k === Qt.Key_Return || k === Qt.Key_Enter
                || k === Qt.Key_Up || k === Qt.Key_Down) show()
            else return
            event.accepted = true
            return
        }

        if (menuKind !== "") {
            if (k === Qt.Key_Left)       menuIndex = Math.max(0, menuIndex - 1)
            else if (k === Qt.Key_Right) menuIndex = Math.min(menuItems.length - 1, menuIndex + 1)
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) chooseTrack(menuItems[menuIndex])
            else if (k === Qt.Key_Back || k === Qt.Key_Escape
                || k === Qt.Key_Up || k === Qt.Key_Down) closeMenu()
            else return
            event.accepted = true
            return
        }

        poke()
        if (k === Qt.Key_Back || k === Qt.Key_Escape) {
            hide()
        } else if (k === Qt.Key_Up) {
            row = 0
        } else if (k === Qt.Key_Down) {
            row = 1
        } else if (k === Qt.Key_Left) {
            if (row === 0) player.seek(-10)
            else buttonIndex = Math.max(0, buttonIndex - 1)
        } else if (k === Qt.Key_Right) {
            if (row === 0) player.seek(10)
            else buttonIndex = Math.min(buttons.length - 1, buttonIndex + 1)
        } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            if (row === 0) player.togglePause()
            else buttons[buttonIndex].action()
        } else if (k === Qt.Key_Space || k === Qt.Key_MediaTogglePlayPause) {
            player.togglePause()
        } else {
            return
        }
        event.accepted = true
    }

    // ---- visuals -----------------------------------------------------------
    // Sketch A look: dark scrim in the page colour, title bottom-left on the
    // same 5% margin as the details page, accent progress, pill buttons that
    // turn white when focused (like Resume/Back on the details page).

    readonly property real progress: duration > 0 ? Math.min(1, position / duration) : 0

    Item {
        id: overlay
        anchors.fill: parent
        opacity: root.shown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        readonly property int margin: Math.round(width * 0.05)

        // Scrim: page colour rising from the bottom
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Math.round(parent.height * 0.55)
            gradient: Gradient {
                GradientStop { position: 0.0;  color: "#000F1014" }
                GradientStop { position: 0.35; color: "#590F1014" }
                GradientStop { position: 0.7;  color: "#B30F1014" }
                GradientStop { position: 1.0;  color: "#F20F1014" }
            }
        }
        Column {
            id: panel
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                leftMargin: overlay.margin; rightMargin: overlay.margin
                bottomMargin: Math.round(overlay.height * 0.07) }
            spacing: 14

            // Small accent label, like "STARTING" on the loading screen
            Text {
                text: root.paused ? "PAUSED" : "NOW PLAYING"
                color: Theme.accent
                font.pixelSize: 15
                font.bold: true
                font.letterSpacing: 2
            }

            Text {
                text: root.title
                visible: text.length > 0
                width: parent.width * 0.7
                color: Theme.textStrong
                font.pixelSize: Math.round(Ui.playerTitleSize)      // Settings > Player > Title size
                font.bold: true
                elide: Text.ElideRight
            }
            Text {
                text: root.subtitle
                visible: text.length > 0
                width: parent.width * 0.7
                color: Theme.text
                font.pixelSize: Math.round(Ui.playerTitleSize * 0.6)
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            // Seek bar: faint track, accent fill; grows and shows a playhead when focused
            Item {
                width: parent.width
                height: Math.max(28, Math.round(Ui.playerBarSize * 2) + 8)

                Rectangle {
                    id: track
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: Math.round(root.row === 0 ? Ui.playerBarSize * 2 : Ui.playerBarSize)   // Settings > Player > Seek bar
                    radius: height / 2
                    color: "#33FFFFFF"
                    Behavior on height { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: parent.width * root.progress
                        height: parent.height
                        radius: parent.radius
                        color: Theme.accent
                    }
                }
                // Playhead, only while the bar has focus
                Rectangle {
                    property real d: root.row === 0 ? 20 : 0
                    width: d; height: d; radius: d / 2
                    color: Theme.textStrong
                    anchors.verticalCenter: parent.verticalCenter
                    x: track.width * root.progress - d / 2
                    Behavior on d { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                }
            }

            // Times
            Item {
                width: parent.width
                height: 22
                Text {
                    text: root.formatTime(root.position)
                    color: Theme.text
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                }
                Text {
                    anchors.right: parent.right
                    text: "-" + root.formatTime(root.duration - root.position)
                    color: Theme.textDim
                    font.pixelSize: 17
                }
            }

            Item { width: 1; height: 4 }

            // Buttons: left-aligned pills, same as the details page
            Item {
                width: parent.width
                height: Math.round(52 * root.bk)

                Row {
                    id: buttonRow
                    spacing: 12
                    opacity: root.menuKind === "" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }

                    Repeater {
                        model: root.buttons.length
                        delegate: Rectangle {
                            id: btn
                            readonly property var b: root.buttons[index]
                            readonly property bool isFocused: root.row === 1 && root.buttonIndex === index
                            readonly property bool iconOnly: b.icon !== "" && b.label === ""
                            readonly property color fg: isFocused ? Theme.bg : Theme.text
                            width: Math.max(Math.round((iconOnly ? 72 : 88) * root.bk), content.implicitWidth + Math.round(44 * root.bk))
                            height: Math.round(52 * root.bk)
                            radius: height / 2
                            color: isFocused ? Theme.textStrong : "#33FFFFFF"
                            scale: isFocused ? 1.06 : 1.0
                            Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 120 } }

                            Row {
                                id: content
                                anchors.centerIn: parent
                                spacing: 10

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: btn.b.label !== ""
                                    text: btn.b.label
                                    color: btn.fg
                                    font.pixelSize: Math.round(18 * root.bk)
                                    font.weight: btn.isFocused ? Font.DemiBold : Font.Normal
                                }
                                PlayPauseIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: btn.b.icon === "playpause"
                                    width: Math.round(22 * root.bk); height: width
                                    paused: root.paused
                                    color: btn.fg
                                }
                                SkipIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: btn.b.icon === "skip"
                                    width: Math.round(18 * root.bk); height: width
                                    color: btn.fg
                                }
                            }
                        }
                    }
                }

                // Track chips: take the button row's place while Audio/Subtitles is open
                Item {
                    anchors.fill: parent
                    opacity: root.menuKind !== "" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }

                    Text {
                        id: menuLabel
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.menuKind === "audio" ? "AUDIO" : "SUBTITLES"
                        color: Theme.accent
                        font.pixelSize: 14
                        font.bold: true
                        font.letterSpacing: 2
                    }

                    ListView {
                        id: chips
                        anchors { left: menuLabel.right; leftMargin: 20; right: parent.right
                            top: parent.top; bottom: parent.bottom }
                        orientation: ListView.Horizontal
                        spacing: 12
                        clip: true
                        interactive: false
                        model: root.menuItems
                        currentIndex: root.menuIndex
                        // Keep the focused chip in view, with the next one peeking in
                        // at the edge so it is clear the list goes on.
                        highlight: Item {}
                        highlightFollowsCurrentItem: true
                        highlightMoveDuration: Theme.anim
                        preferredHighlightBegin: 80
                        preferredHighlightEnd: width - 80
                        highlightRangeMode: ListView.ApplyRange
                        leftMargin: 4; rightMargin: 4

                        delegate: Rectangle {
                            readonly property bool isFocused: root.menuIndex === index
                            readonly property bool isSelected: root.selectedId[root.menuKind] === modelData.id
                            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                            width: chipText.implicitWidth + Math.round(44 * root.bk)
                            height: Math.round(48 * root.bk)
                            radius: height / 2
                            color: isFocused ? Theme.textStrong : "#33FFFFFF"
                            border.color: isSelected && !isFocused ? Theme.accent : "transparent"
                            border.width: 2
                            scale: isFocused ? 1.06 : 1.0
                            Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                id: chipText
                                anchors.centerIn: parent
                                // The selected chip already has an accent border, so no glyph tick
                                text: modelData.label
                                color: parent.isFocused ? Theme.bg : Theme.text
                                font.pixelSize: Math.round(18 * root.bk)
                                font.weight: parent.isFocused || parent.isSelected ? Font.DemiBold : Font.Normal
                            }
                        }
                    }
                }
            }
        }
    }

    // Skip pill: bottom-right while the overlay is hidden. OK presses it
    // (see the !shown branch in Keys.onPressed).
    Rectangle {
        id: skipPill
        visible: root.activeSkip !== null && !root.shown
        anchors { right: parent.right; bottom: parent.bottom
                  rightMargin: Math.round(parent.width * 0.05)
                  bottomMargin: Math.round(parent.height * 0.1) }
        height: 56
        radius: 28
        width: skipRow.implicitWidth + 56
        color: Theme.textStrong

        Row {
            id: skipRow
            anchors.centerIn: parent
            spacing: 12

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.skipLabel
                color: Theme.bg
                font.pixelSize: 20
                font.weight: Font.DemiBold
            }
            SkipIcon {
                anchors.verticalCenter: parent.verticalCenter
                width: 20; height: 20
                color: Theme.bg
            }
        }
    }
}
