import QtQuick
import "../Theme.js" as Theme
import FrandsenTV.Ui 1.0

// Sketch of EntertainmentPage, drawn from the same Ui values. 1920x1080, shown scaled.
Item {
    id: page
    width: 1920; height: 1080
    clip: true
    property bool longTitle: false
    readonly property var marks: ({
        heroGap: gapMark, heroLabelSize: label, titleSize: title, heroMetaSize: meta,
        descSize: desc, heroShowDesc: desc.visible ? desc : title, longTitle: title,
        rowTitleSize: row1Title, cardScale: row1, cardGap: row1,
        top10Country: top10, top10HomeSeries: top10, top10HomeMovies: top10,
        navScale: nav, navTextSize: nav, navTabsPos: nav
    })

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.35; color: Theme.bg }
            GradientStop { position: 1.0;  color: "#1D2430" }
        }
    }
    NavSketch { id: nav; current: 0 }

    Item { id: gapMark; x: 64; y: nav.height; width: 600; height: Math.max(4, Ui.heroGap) }

    Column {
        id: hero
        x: 64
        y: Math.round(84 * Ui.navScale) + Math.round(Ui.heroGap)
        width: Math.min(Theme.fs(560), page.width * 0.45)
        spacing: 12
        Text {
            id: label
            text: "CONTINUE WATCHING"
            color: Theme.accent
            font.pixelSize: Math.round(Ui.heroLabelSize)
            font.weight: Font.DemiBold
            font.letterSpacing: 1.6
        }
        Text {
            id: title
            width: parent.width
            text: page.longTitle ? "The Lord of the Rings: The Rings of Power" : "Severance"
            color: Theme.textStrong
            font.pixelSize: Math.round(Ui.titleSize)
            font.weight: Font.Bold
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            lineHeight: 1.05
        }
        Text {
            id: meta
            text: "2022  \u00B7  Drama  \u00B7  2 seasons"
            color: Theme.textDim
            font.pixelSize: Math.round(Ui.heroMetaSize)
        }
        Text {
            id: desc
            visible: Number(Ui.heroShowDesc) > 0.5
            width: parent.width
            text: "Mark leads a team of office workers whose memories have been surgically divided between their work and personal lives."
            color: Theme.text
            font.pixelSize: Math.round(Ui.descSize)
            lineHeight: 1.35
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            elide: Text.ElideRight
        }
    }

    // Rows start half way down, like the real page
    Column {
        x: 64
        y: Math.round(page.height * 0.50) + 8
        spacing: 26
        Column {
            spacing: 14
            Text { id: row1Title; text: "Continue watching"; color: Theme.textStrong; font.pixelSize: Math.round(Ui.rowTitleSize); font.weight: Font.DemiBold }
            Row {
                id: row1
                spacing: Math.round(Ui.cardGap)
                Repeater {
                    model: 7
                    Rectangle {
                        required property int index
                        width: Math.round(256 * Ui.cardScale); height: Math.round(144 * Ui.cardScale)
                        radius: 8; color: Theme.surface
                        border.color: index === 0 ? Theme.textStrong : "transparent"; border.width: Theme.focusRing
                    }
                }
            }
        }
        Column {
            id: top10
            spacing: 14
            Text {
                text: "TOP 10 IN " + (Number(Ui.top10Country) > 0.5 ? "THE USA" : "DENMARK")
                    + "  \u00B7  " + ((Number(Ui.top10HomeSeries) > 0.5 && Number(Ui.top10HomeMovies) > 0.5) ? "Series \u00B7 Movies"
                        : Number(Ui.top10HomeSeries) > 0.5 ? "Series" : Number(Ui.top10HomeMovies) > 0.5 ? "Movies" : "off on Home")
                color: Theme.textStrong; font.pixelSize: Math.round(Ui.rowTitleSize); font.weight: Font.DemiBold
            }
            Row {
                spacing: Math.round(Ui.cardGap)
                Repeater {
                    model: 10
                    Rectangle {
                        width: Math.round(160 * Ui.cardScale); height: Math.round(240 * Ui.cardScale)
                        radius: 8; color: Theme.surface
                    }
                }
            }
        }
    }
}
