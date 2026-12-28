import QtQuick
import "../Theme.js" as Theme
import "../../icons"
import FrandsenTV.Ui 1.0

// Sketch of SearchPage, drawn from the same Ui values. 1920x1080, shown scaled.
Item {
    id: page
    width: 1920; height: 1080
    clip: true
    property bool longTitle: false
    readonly property var marks: ({
        longTitle: firstTitleMark, searchBarScale: top, searchKeyScale: keys,
        searchColumns: grid, searchTitleSize: firstTitleMark
    })
    readonly property real bk: Ui.searchBarScale
    readonly property real kk: Ui.searchKeyScale
    readonly property int cols: Math.round(Ui.searchColumns)
    readonly property int gap: 28
    readonly property int cardW: Math.floor((width - grid.x - 96 - (cols - 1) * gap) / cols)

    Rectangle { anchors.fill: parent; color: Theme.bg }

    Column {
        id: top
        x: 96; y: 60
        width: page.width - 192
        spacing: 18
        Rectangle {
            width: parent.width; height: Math.round(66 * page.bk); radius: height / 2
            color: "#14161B"; border.color: "#33FFFFFF"; border.width: 1
            SearchIcon {
                id: glass
                x: Math.round(parent.height * 0.36); anchors.verticalCenter: parent.verticalCenter
                width: Math.round(parent.height * 0.42); height: width; color: Theme.textDim
            }
            Text {
                anchors.left: glass.right; anchors.leftMargin: Math.round(parent.height * 0.22)
                anchors.verticalCenter: parent.verticalCenter
                text: "dune"; color: Theme.textStrong; font.pixelSize: Math.round(parent.height * 0.4)
            }
        }
        Row {
            spacing: Math.round(44 * page.bk)
            Repeater {
                model: ["All", "Movies & TV", "Movies", "TV shows", "People"]
                Text {
                    required property string modelData
                    required property int index
                    height: Math.round(60 * page.bk); verticalAlignment: Text.AlignVCenter
                    text: modelData; color: index === 0 ? Theme.textStrong : Theme.textDim
                    font.pixelSize: Math.round(24 * page.bk); font.weight: index === 0 ? Font.DemiBold : Font.Normal
                }
            }
        }
    }

    Grid {
        id: keys
        x: 96
        anchors.top: top.bottom; anchors.topMargin: 20
        columns: 6
        spacing: Math.round(6 * page.kk)
        Repeater {
            model: "abcdefghijklmnopqrstuvwxyzæøå-1234567890.'".split("")
            Rectangle {
                required property string modelData
                width: Math.round(62 * page.kk); height: Math.round(56 * page.kk); radius: 10
                color: Theme.surfaceHi
                Text { anchors.centerIn: parent; text: parent.modelData; color: Theme.text; font.pixelSize: Math.round(24 * page.kk) }
            }
        }
    }

    Grid {
        id: grid
        x: keys.x + keys.width + 56
        anchors.top: top.bottom; anchors.topMargin: 20
        columns: page.cols
        columnSpacing: page.gap
        rowSpacing: 32
        Repeater {
            model: page.cols * 3
            Column {
                id: card
                required property int index
                readonly property bool person: index === 1
                spacing: 8
                Item {
                    width: page.cardW; height: Math.round(page.cardW * 1.5)
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width; height: card.person ? width : parent.height
                        radius: card.person ? width / 2 : 8
                        color: card.person ? Theme.surfaceHi : Theme.surface
                        border.color: card.index === 0 ? Theme.textStrong : "transparent"; border.width: 4
                    }
                }
                Text {
                    width: page.cardW; elide: Text.ElideRight
                    horizontalAlignment: card.person ? Text.AlignHCenter : Text.AlignLeft
                    text: card.index === 0 && page.longTitle ? "Dr. Strangelove or: How I Learned to Stop Worrying"
                        : ["Dune", "Denis Villeneuve", "Dune: Part Two", "Dune", "Jodorowsky\u2019s Dune", "Arrival", "Sicario"][card.index % 7]
                    color: Theme.text; font.pixelSize: Math.round(Ui.searchTitleSize); font.weight: Font.DemiBold
                    Component.onCompleted: if (card.index === 0) page.firstTitle = this
                }
                Text { text: card.person ? " " : "2021"; color: Theme.textDim; font.pixelSize: Math.round(Ui.searchTitleSize * 0.9) }
            }
        }
    }
    property Item firstTitle: null
    readonly property Item firstTitleMark: firstTitle ? firstTitle : grid
}
