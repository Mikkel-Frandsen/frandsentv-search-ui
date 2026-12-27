import QtQuick
import "../Theme.js" as Theme
import FrandsenTV.Ui 1.0

// Sketch of AppsPage, drawn from the same Ui values. 1920x1080, shown scaled.
Item {
    id: page
    width: 1920; height: 1080
    clip: true
    property bool longTitle: false
    readonly property var marks: ({
        appsGap: gapMark, appsLabelSize: label, appsCountSize: count,
        appsCardScale: tiles, appsNameSize: info
    })
    readonly property real k: Ui.appsCardScale
    readonly property int tileW: Math.round(256 * k)
    readonly property int tileH: Math.round(144 * k)

    Rectangle { anchors.fill: parent; color: Theme.bg }
    NavSketch { id: nav; current: 3 }

    Item { id: gapMark; x: 64; y: nav.height; width: 400; height: Math.max(4, 32 + Ui.appsGap) }
    Column {
        id: heading
        x: 64; y: nav.height + 32 + Math.round(Ui.appsGap)
        spacing: 6
        Text { id: label; text: "APPS"; color: Theme.accent; font.pixelSize: Math.round(Ui.appsLabelSize); font.weight: Font.DemiBold; font.letterSpacing: 2 }
        Text { id: count; text: "3 apps"; color: Theme.textStrong; font.pixelSize: Math.round(Ui.appsCountSize); font.weight: Font.DemiBold }
    }
    Row {
        id: tiles
        x: 64
        anchors.top: heading.bottom; anchors.topMargin: 28
        spacing: Math.round(24 * page.k)
        Repeater {
            model: [["YouTube", "#C4302B"], ["JetPunk", "#2B6CB0"], ["Wordle", "#6AAA64"]]
            Rectangle {
                required property var modelData
                required property int index
                width: page.tileW; height: page.tileH; radius: 12; color: modelData[1]
                border.color: index === 0 ? Theme.textStrong : "transparent"; border.width: Theme.focusRing
                Text { anchors.left: parent.left; anchors.leftMargin: Math.round(24 * page.k)
                    anchors.bottom: parent.bottom; anchors.bottomMargin: Math.round(16 * page.k)
                    text: parent.modelData[0]; color: "white"; font.pixelSize: Math.round(26 * page.k); font.weight: Font.Bold }
            }
        }
    }
    Column {
        id: info
        x: 64
        anchors.top: tiles.bottom
        anchors.topMargin: Math.round(page.tileH * (Theme.focusScale - 1)) + 20
        spacing: 8
        Text { text: "YouTube"; color: Theme.textStrong; font.pixelSize: Math.round(Ui.appsNameSize); font.weight: Font.DemiBold }
        Text { text: "Videos, music and channels"; color: Theme.textDim; font.pixelSize: Math.round(Ui.appsNameSize * 14 / 20) }
        Text { text: "OK to open"; color: Theme.textFaint; font.pixelSize: Math.round(Ui.appsNameSize * 12 / 20) }
    }
}
