import QtQuick
import "../Theme.js" as Theme
import FrandsenTV.Ui 1.0

// Sketch of GamesPage, drawn from the same Ui values. 1920x1080, shown scaled.
Item {
    id: page
    width: 1920; height: 1080
    clip: true
    property bool longTitle: false
    readonly property var marks: ({
        gamesGap: gapMark, gamesLabelSize: label, gamesCountSize: count,
        gamesCardScale: grid, gamesListSize: rail
    })
    readonly property real k: Ui.gamesCardScale
    readonly property int cardW: Math.round(150 * k)
    readonly property int cardH: Math.round(200 * k)
    readonly property int gap: Math.round(22 * k)
    readonly property int railW: Math.round(300 * Theme.textScale / 1.6)

    Rectangle { anchors.fill: parent; color: Theme.bg }
    NavSketch { id: nav; current: 4 }

    Item { id: gapMark; x: 64; y: nav.height; width: 400; height: Math.max(4, 32 + Ui.gamesGap) }
    Column {
        id: heading
        x: 64; y: nav.height + 32 + Math.round(Ui.gamesGap)
        spacing: 6
        Text { id: label; text: "GAMES"; color: Theme.accent; font.pixelSize: Math.round(Ui.gamesLabelSize); font.weight: Font.DemiBold; font.letterSpacing: 2 }
        Text { id: count; text: "212 games"; color: Theme.textStrong; font.pixelSize: Math.round(Ui.gamesCountSize); font.weight: Font.DemiBold }
    }
    Column {
        id: rail
        x: 64 - 16
        anchors.top: heading.bottom; anchors.topMargin: 28
        width: page.railW
        spacing: 4
        Repeater {
            model: [["Recently played", 8], ["Favourites", 5], ["NES", 54], ["SNES", 41], ["Nintendo 64", 22], ["GameCube", 12], ["PlayStation", 30], ["Xbox", 6], ["PC", 9], ["Rescan", -1]]
            Rectangle {
                required property var modelData
                required property int index
                width: page.railW; height: Math.round(Ui.gamesListSize * 34 / 24)
                radius: height / 2
                color: index === 2 ? Theme.textStrong : "transparent"
                Text { x: 28; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData[0]
                    color: parent.index === 2 ? Theme.bg : parent.modelData[1] < 0 ? Theme.textDim : Theme.text
                    font.pixelSize: Math.round(Ui.gamesListSize) }
                Text { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                    visible: parent.modelData[1] >= 0; text: parent.modelData[1]
                    color: parent.index === 2 ? Theme.bg : Theme.textFaint; font.pixelSize: Math.round(Ui.gamesListSize * 12 / 15) }
            }
        }
    }
    Flow {
        id: grid
        anchors.left: rail.right; anchors.leftMargin: 48
        anchors.top: rail.top
        width: page.width - x - 64
        spacing: page.gap
        Repeater {
            model: 24
            Column {
                required property int index
                spacing: 6
                Rectangle { width: page.cardW; height: page.cardH; radius: 8; color: Theme.surface
                    border.color: parent.index === 0 ? Theme.textStrong : "transparent"; border.width: Theme.focusRing }
                Text { width: page.cardW; elide: Text.ElideRight; color: Theme.text; font.pixelSize: Math.round(14 * page.k)
                    text: ["Super Mario Bros.", "The Legend of Zelda", "Metroid", "Kirby's Adventure", "Contra", "Mega Man 2"][parent.index % 6] }
            }
        }
    }
}
