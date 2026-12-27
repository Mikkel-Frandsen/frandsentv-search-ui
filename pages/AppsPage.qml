import QtQuick
import "../components/Theme.js" as Theme
import FrandsenTV.Ui 1.0

// The "Apps" tab (sketch A look): a row of wide app tiles under the top bar.
// Left/Right to move, OK to open, Up to the nav bar.
// To add an app: add an entry to `apps` and handle its id in Main.qml (onOpenApp).
// Optional per app: `desc` (one line shown under the row when the tile is focused).
FocusScope {
    id: page

    signal exitUp()
    signal openApp(string appId)

    property var apps: [
        { id: "youtube", name: "YouTube", color: "#e62117" },
        { id: "jetpunk",  name: "JetPunk",  color: "#9146ff" },
        { id: "wordle",  name: "Wordle",  color: "#46ff90" }
    ]

    // Default one-liners, used when an entry has no `desc`
    readonly property var descs: ({
        youtube: "Videos, music and channels",
        jetpunk: "Quizzes on geography, history and more",
        wordle:  "Guess the five-letter word in six tries"
    })

    // Same sizes as the 16:9 cards on the home page (Settings > Card size)
    readonly property int tileW: Math.round(256 * Ui.appsCardScale)
    readonly property int tileH: Math.round(144 * Ui.appsCardScale)
    readonly property int edge: Theme.edgeFor(Ui.appsCardScale)
    readonly property var current: page.apps[list.currentIndex] || null

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
    }

    // ---- heading ---------------------------------------------------------
    Column {
        id: heading
        anchors.left: parent.left
        anchors.leftMargin: 64
        anchors.top: parent.top
        anchors.topMargin: 32 + Math.round(Ui.appsGap)
        spacing: 6

        Text {
            text: "APPS"
            color: Theme.accent
            font.pixelSize: Math.round(Ui.appsLabelSize)
            font.weight: Font.DemiBold
            font.letterSpacing: 2
        }
        Text {
            text: page.apps.length === 1 ? "1 app" : page.apps.length + " apps"
            color: Theme.textStrong
            font.pixelSize: Math.round(Ui.appsCountSize)
            font.weight: Font.DemiBold
        }
    }

    // ---- tiles -----------------------------------------------------------
    ListView {
        id: list
        anchors.top: heading.bottom
        anchors.topMargin: 28 - page.edge
        anchors.left: parent.left
        anchors.leftMargin: 64 - page.edge     // the row brings its own edge, like the home rows
        anchors.right: parent.right
        height: page.tileH + 2 * page.edge
        leftMargin: page.edge
        rightMargin: page.edge
        orientation: ListView.Horizontal
        spacing: Math.round(24 * Ui.appsCardScale)
        focus: true
        clip: false
        keyNavigationEnabled: true
        highlightMoveDuration: Theme.anim
        preferredHighlightBegin: page.edge
        preferredHighlightEnd: width - page.tileW - page.edge
        highlightRangeMode: ListView.ApplyRange
        model: page.apps

        Keys.onUpPressed: page.exitUp()
        Keys.onReturnPressed: page.openApp(page.apps[currentIndex].id)
        Keys.onEnterPressed: page.openApp(page.apps[currentIndex].id)
        Keys.onBackPressed: page.exitUp()
        Keys.onEscapePressed: page.exitUp()
        delegate: Item {
            id: tile
            required property int index
            required property var modelData

            readonly property bool selected: ListView.isCurrentItem && list.activeFocus
            readonly property color base: modelData.color || Theme.surfaceHi

            width: page.tileW
            height: page.tileH
            y: page.edge                    // room above for the ring (ListView ignores topMargin when horizontal)
            z: selected ? 1 : 0
            scale: selected ? Theme.focusScale : 1.0
            transformOrigin: Item.Top
            opacity: selected ? 1.0 : 0.78
            Behavior on scale   { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: Theme.anim } }

            Rectangle {
                id: frame
                anchors.fill: parent
                radius: 8
                clip: true
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.darker(tile.base, 2.6) }
                    GradientStop { position: 1.0; color: Qt.darker(tile.base, 1.25) }
                }

                // Big faint initial as artwork (no logos)
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: -Math.round(parent.height * 0.06)
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: Math.round(parent.height * 0.06)
                    text: tile.modelData.name.charAt(0)
                    color: "white"
                    opacity: 0.16
                    font.pixelSize: Math.round(parent.height * 1.15)
                    font.weight: Font.Black
                }

                // Brand stripe along the left edge
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 6
                    color: tile.base
                }

                // Darken the bottom so the name always reads
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: parent.height * 0.6
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#000F1014" }
                        GradientStop { position: 1.0; color: "#990F1014" }
                    }
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: Math.round(24 * Ui.appsCardScale)
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Math.round(16 * Ui.appsCardScale)
                    text: tile.modelData.name
                    color: Theme.textStrong
                    font.pixelSize: Math.round(26 * Ui.appsCardScale)
                    font.weight: Font.Bold
                }
            }

            // Focus ring, just outside the tile (same as MediaCard)
            Rectangle {
                anchors.fill: parent
                anchors.margins: -Theme.focusRing - 1
                radius: frame.radius + Theme.focusRing
                color: "transparent"
                border.color: Theme.textStrong
                border.width: Theme.focusRing
                visible: tile.selected
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    list.currentIndex = tile.index
                    list.forceActiveFocus()
                    page.openApp(tile.modelData.id)
                }
            }
        }
    }

    // ---- focused app info ------------------------------------------------
    Column {
        anchors.left: parent.left
        anchors.leftMargin: 64
        anchors.top: list.bottom
        anchors.topMargin: Math.round(page.tileH * (Theme.focusScale - 1)) + 20
        spacing: 8
        opacity: list.activeFocus && page.current ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }

        Text {
            text: page.current ? page.current.name : ""
            color: Theme.textStrong
            font.pixelSize: Math.round(Ui.appsNameSize)             // Settings > Apps > App name size
            font.weight: Font.DemiBold
        }
        Text {
            text: page.current ? (page.current.desc || page.descs[page.current.id] || "") : ""
            visible: text.length > 0
            color: Theme.textDim
            font.pixelSize: Math.round(Ui.appsNameSize * 14 / 20)
        }
        Text {
            text: "OK to open"
            color: Theme.textFaint
            font.pixelSize: Math.round(Ui.appsNameSize * 12 / 20)
        }
    }
}
