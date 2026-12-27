import QtQuick
import "../Theme.js" as Theme
import FrandsenTV.Ui 1.0

// Sketch of PersonPage, drawn from the same Ui values. 1920x1080, shown scaled.
Item {
    id: page
    width: 1920; height: 1080
    clip: true
    property bool longTitle: false
    readonly property var marks: ({
        longTitle: name, personPhotoSize: photo, personNameSize: name, personRoleSize: role,
        personChipScale: chips, personColumns: grid, personCardTitleSize: firstTitleMark
    })
    readonly property int photoPx: Math.round(Ui.personPhotoSize)
    readonly property real ck: Ui.personChipScale
    readonly property int cols: Math.round(Ui.personColumns)
    readonly property int gap: 20
    readonly property int posterW: Math.floor((width - 2 * 96 - (cols - 1) * gap) / cols)

    Rectangle { anchors.fill: parent; color: Theme.bg }
    Rectangle {
        x: parent.width * 0.55; y: -parent.height * 0.3
        width: parent.width * 0.6; height: width; radius: width / 2; opacity: 0.16
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.accent }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Item {
        id: header
        x: 96; y: Math.round(page.height * 0.065)
        width: page.width - 192
        height: Math.max(page.photoPx, info.implicitHeight)
        Rectangle { id: photo; width: page.photoPx; height: width; radius: width / 2; color: Theme.surfaceHi
            anchors.verticalCenter: parent.verticalCenter }
        Column {
            id: info
            anchors.left: photo.right; anchors.leftMargin: 36
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Text { id: role; text: "DIRECTOR  \u00B7  WRITER"; color: Theme.accent; font.pixelSize: Math.round(Ui.personRoleSize); font.weight: Font.DemiBold; font.letterSpacing: 3 }
            Text {
                id: name
                width: parent.width
                text: page.longTitle ? "Alejandro Gonz\u00E1lez I\u00F1\u00E1rritu Hern\u00E1ndez de la Fuente" : "Denis Villeneuve"
                color: Theme.textStrong; font.pixelSize: Math.round(Ui.personNameSize); font.weight: Font.Bold
                elide: Text.ElideRight     // the real page keeps the name on one line
            }
        }
    }

    Row {
        id: chips
        x: 96
        anchors.top: header.bottom; anchors.topMargin: 52
        spacing: 6
        Repeater {
            model: [["All", 22], ["Movies", 18], ["TV", 4], ["|", -1], ["Directing", 12], ["Writing", 6], ["|", -1], ["Sort: Popular", -2]]
            Item {
                required property var modelData
                required property int index
                readonly property bool sep: modelData[1] === -1
                width: sep ? 30 : chipRow.implicitWidth + Math.round(36 * page.ck)
                height: Math.round(46 * page.ck)
                Rectangle { visible: parent.sep; anchors.centerIn: parent; width: 2; height: Math.round(28 * page.ck); color: "#2EFFFFFF" }
                Rectangle { visible: !parent.sep; anchors.fill: parent; radius: height / 2
                    color: parent.index === 0 ? Theme.textStrong : parent.modelData[1] === -2 ? "#1FFFFFFF" : "transparent" }
                Row {
                    id: chipRow
                    visible: !parent.sep
                    anchors.centerIn: parent
                    spacing: 8
                    Text { id: ct; text: parent.parent.modelData[0]; font.pixelSize: Math.round(19 * page.ck)
                        color: parent.parent.index === 0 ? Theme.bg : Theme.textStrong }
                    Text { visible: parent.parent.modelData[1] >= 0; anchors.baseline: ct.baseline
                        text: parent.parent.modelData[1]; font.pixelSize: Math.round(16 * page.ck)
                        color: parent.parent.index === 0 ? Theme.bg : Theme.textFaint }
                }
            }
        }
    }

    Grid {
        id: grid
        x: 96
        anchors.top: chips.bottom; anchors.topMargin: 40
        columns: page.cols
        columnSpacing: page.gap
        rowSpacing: 28
        Repeater {
            model: page.cols * 2
            Column {
                required property int index
                spacing: 4
                Rectangle { width: page.posterW; height: Math.round(page.posterW * 1.5); radius: 8; color: Theme.surface
                    border.color: parent.index === 0 ? Theme.textStrong : "transparent"; border.width: 4 }
                Text {
                    width: page.posterW; elide: Text.ElideRight
                    text: ["Dune: Part Two", "Arrival", "Sicario", "Prisoners", "Blade Runner 2049", "Enemy", "Incendies", "Polytechnique", "Maelstr\u00F6m", "Dune"][parent.index % 10]
                    color: Theme.text; font.pixelSize: Math.round(Ui.personCardTitleSize); font.weight: Font.DemiBold
                    Component.onCompleted: if (parent.index === 0) page.firstTitle = this
                }
                Text { text: "2024  \u00B7  \u2605 8.3"; color: Theme.textDim; font.pixelSize: Math.round(Ui.personCardTitleSize * 15 / 17) }
            }
        }
    }
    property Item firstTitle: null
    readonly property Item firstTitleMark: firstTitle ? firstTitle : grid
}
