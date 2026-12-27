import QtQuick
import "../Theme.js" as Theme
import FrandsenTV.Ui 1.0

// Sketch of MovieDetails (a show), drawn from the same Ui values. 1920x1080, shown scaled.
Item {
    id: page
    width: 1920; height: 1080
    clip: true
    property bool longTitle: false
    readonly property var marks: ({
        longTitle: title, detailsTitleSize: title, detailsMetaSize: meta, detailsDescSize: descBlock,
        castPhotoSize: firstPhotoMark, castCount: castRow,
        seasonTitleSize: tabs, episodeScale: episodes
    })
    readonly property int castPhoto: Math.round(Ui.castPhotoSize)
    readonly property int castCell: Math.max(150, castPhoto + 48)

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.4; color: Theme.bg }
            GradientStop { position: 1.0; color: "#26303C" }
        }
    }

    Column {
        x: 96; y: 90
        width: 900
        spacing: 14
        Text {
            id: title
            width: parent.width
            text: page.longTitle ? "The Lord of the Rings: The Rings of Power" : "Severance"
            color: Theme.textStrong
            font.pixelSize: Math.round(Ui.detailsTitleSize)
            font.weight: Font.Bold
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            lineHeight: 1.05
        }
        Text {
            id: meta
            text: "2022  \u00B7  Drama, Mystery  \u00B7  2 seasons"
            color: Theme.textDim
            font.pixelSize: Math.round(Ui.detailsMetaSize)
        }
        Row {
            spacing: 8
            Repeater {
                model: [["IMDb", "8.7"], ["Tomatoes", "97%"], ["Metacritic", "83"]]
                Rectangle {
                    required property var modelData
                    width: chipT.implicitWidth + 20; height: 34; radius: 6; color: "#1FFFFFFF"
                    Text { id: chipT; anchors.centerIn: parent; text: parent.modelData[0] + "  " + parent.modelData[1]; color: Theme.textDim; font.pixelSize: 14 }
                }
            }
        }
        Column {
            id: descBlock
            width: parent.width
            spacing: 6
            Text {
                text: "Episode 4  \u00B7  The You You Are"
                color: Theme.accent
                font.pixelSize: Math.round(Ui.detailsDescSize * 15 / 17)
                font.weight: Font.DemiBold
            }
            Text {
                width: parent.width
                text: "Mark is called into Wellness. Helly tries a new way out, and Irving finds something in the break room that he was not meant to see."
                color: Theme.text
                font.pixelSize: Math.round(Ui.detailsDescSize)
                lineHeight: 1.35
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }
        }
        Row {
            spacing: 12
            Rectangle { width: 240; height: 56; radius: 28; color: Theme.textStrong
                Text { anchors.centerIn: parent; text: "\u25B6  Resume"; color: Theme.bg; font.pixelSize: 20; font.weight: Font.DemiBold } }
            Repeater { model: ["+", "\u2665", "\u2026"]
                Rectangle { required property string modelData; width: 56; height: 56; radius: 28; color: Theme.surfaceHi
                    Text { anchors.centerIn: parent; text: parent.modelData; color: Theme.text; font.pixelSize: 22 } } }
        }
        Item { width: 1; height: 8 }
        Column {
            spacing: 12
            Row {
                spacing: 10
                Text { id: castHead; text: "Cast & crew"; color: Theme.textStrong; font.pixelSize: 22; font.weight: Font.DemiBold }
                Text { anchors.baseline: castHead.baseline; text: "1 / 24"; color: Theme.textFaint; font.pixelSize: 18 }
            }
            Row {
                id: castRow
                spacing: 16
                Repeater {
                    model: Math.round(Ui.castCount)
                    Column {
                        required property int index
                        width: page.castCell
                        spacing: 8
                        Rectangle {
                            id: ph
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: page.castPhoto + 8; height: width; radius: width / 2
                            color: parent.index === 0 ? Theme.textStrong : "transparent"
                            Rectangle { anchors.centerIn: parent; width: page.castPhoto; height: width; radius: width / 2; color: Theme.surfaceHi }
                            Component.onCompleted: if (parent.index === 0) page.firstPhotoItem = ph
                        }
                        Text {
                            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                            text: ["Ben Stiller", "Adam Scott", "Britt Lower", "Zach Cherry", "John Turturro", "Tramell Tillman", "Patricia Arquette", "Christopher Walken", "Dichen Lachman"][parent.index % 9]
                            color: Theme.text; font.pixelSize: 18
                        }
                        Text {
                            width: parent.width; horizontalAlignment: Text.AlignHCenter
                            text: parent.index === 0 ? "Director" : "Actor"; color: Theme.textFaint; font.pixelSize: 15
                        }
                    }
                }
            }
        }
    }
    property Item firstPhotoItem: null
    Item { id: firstPhoto; visible: false }   // stands in until the first photo exists
    readonly property Item firstPhotoMark: firstPhotoItem ? firstPhotoItem : firstPhoto

    Column {
        x: 96
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 56
        spacing: 18
        Row {
            id: tabs
            spacing: 32
            Text { text: "Season 1"; color: Theme.accent; font.pixelSize: Math.round(Ui.seasonTitleSize); font.weight: Font.DemiBold }
            Text { text: "Season 2"; color: Theme.textDim; font.pixelSize: Math.round(Ui.seasonTitleSize) }
            Text { text: "|"; color: "#33FFFFFF"; font.pixelSize: Math.round(Ui.seasonTitleSize) }
            Text { text: "More like this"; color: Theme.textDim; font.pixelSize: Math.round(Ui.seasonTitleSize) }
        }
        Row {
            id: episodes
            spacing: 20
            Repeater {
                model: 8
                Rectangle { width: Math.round(256 * Ui.episodeScale); height: Math.round(144 * Ui.episodeScale); radius: 8; color: Theme.surface }
            }
        }
    }
}
