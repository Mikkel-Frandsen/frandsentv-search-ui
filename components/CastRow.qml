import QtQuick
import QtQuick.Effects
import "Theme.js" as Theme
import FrandsenTV.Ui 1.0
 
// "Cast & crew" row on the details page (sketch 24–25).
//
// people: what setPeople() receives, director/creator first:
//   [{ id, name, imgPath, role: "Director" }, { id, name, imgPath, character: "Jake" }, ...]
//
// - Fixed 150 px cells, 72 px round photo centred over name + role, long text elided.
// - 5 visible. Focus is a white ring (no scaling).
// - More than 5 people: focus stays in the first slot and the row rolls under it,
//   wrapping from the last person back to the first (PathView).
//   5 or fewer: nothing rolls, the ring moves (ListView), so the loop never shows duplicates.
// - Left/Right moves, OK emits personClicked. Up/Down are left to the parent.
FocusScope {
    id: castRow
 
    property var people: []
    readonly property int count: people.length
    readonly property int currentIndex: rolls ? pathView.currentIndex : listView.currentIndex
 
    // Settings > Details > Cast & crew
    readonly property int visibleCount: Math.max(1, Math.round(Ui.castCount))
    readonly property int cellW: Math.max(150, photo + 48)   // wider cells once photos outgrow them
    readonly property int gap: 16
    readonly property int photo: Math.round(Ui.castPhotoSize)
    readonly property int ring: 4
    readonly property int step: cellW + gap
    readonly property int cellH: photo + 2 * ring + 8 + 22 + 2 + 20
    readonly property bool rolls: count > visibleCount
 
    signal personClicked(var person)
 
    visible: count > 0
    implicitWidth: visibleCount * cellW + (visibleCount - 1) * gap
    implicitHeight: header.height + 12 + cellH
 
    // New title: back to the first person (the director)
    onPeopleChanged: {
        pathView.currentIndex = 0
        listView.currentIndex = 0
    }
 
    // ---- heading + counter ----------------------------------------------------
    Row {
        id: header
        spacing: 10
        Text {
            id: headTitle
            text: "Cast & crew"
            color: Theme.textStrong
            font.pixelSize: 22
            font.weight: Font.DemiBold
        }
        Text {
            anchors.baseline: headTitle.baseline
            text: (castRow.currentIndex + 1) + " / " + castRow.count
            color: Theme.textFaint
            font.pixelSize: 18
        }
    }
 
    // ---- one person -----------------------------------------------------------
    Component {
        id: cellDelegate
 
        Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool focused: castRow.activeFocus && index === castRow.currentIndex
            readonly property bool crew: !!modelData.role
            width: castRow.cellW
            height: castRow.cellH
 
            // White ring, drawn behind the photo; same size photo focused or not
            Rectangle {
                id: ringRect
                anchors.horizontalCenter: parent.horizontalCenter
                y: 0
                width: castRow.photo + 2 * castRow.ring
                height: width
                radius: width / 2
                color: Theme.textStrong
                visible: cell.focused
            }
 
            // Fallback: initials on a dark circle while the photo loads, or when there is none
            Rectangle {
                anchors.centerIn: ringRect
                width: castRow.photo
                height: width
                radius: width / 2
                color: Theme.surfaceHi
                visible: face.status !== Image.Ready
                Text {
                    anchors.centerIn: parent
                    text: (cell.modelData.name || "").split(" ").filter(w => w).slice(0, 2)
                        .map(w => w[0]).join("").toUpperCase()
                    color: Theme.textDim
                    font.pixelSize: 24
                    font.weight: Font.Bold
                }
            }
 
            // Round photo: the image masked by a circle
            Image {
                id: face
                width: castRow.photo
                height: width
                source: cell.modelData.imgPath ? Theme.img(cell.modelData.imgPath, "w185") : ""
                sourceSize.width: castRow.photo * 2
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }
            Rectangle {
                id: faceMask
                width: castRow.photo
                height: width
                radius: width / 2
                visible: false
                layer.enabled: true
            }
            MultiEffect {
                anchors.centerIn: ringRect
                width: castRow.photo
                height: width
                source: face
                maskEnabled: true
                maskSource: faceMask
                visible: face.status === Image.Ready
            }
 
            Text {
                id: nameText
                anchors.top: ringRect.bottom
                anchors.topMargin: 8
                width: parent.width
                text: cell.modelData.name || ""
                color: Theme.textStrong
                font.pixelSize: 17
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }
            Text {
                anchors.top: nameText.bottom
                anchors.topMargin: 2
                width: parent.width
                text: cell.crew ? cell.modelData.role : (cell.modelData.character || "")
                color: cell.crew ? Theme.accent : Theme.textDim
                font.pixelSize: 15
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }
 
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (castRow.rolls) pathView.currentIndex = cell.index
                    else listView.currentIndex = cell.index
                    castRow.personClicked(cell.modelData)
                }
            }
        }
    }
 
    // ---- the row ----------------------------------------------------------------
    Item {
        id: viewport
        anchors.top: header.bottom
        anchors.topMargin: 12
        width: castRow.implicitWidth
        height: castRow.cellH
        clip: true
 
        // More than 5 people: a carousel. Two extra hidden slots (one left, one right)
        // so cards slide in from either side instead of popping in.
        // NOTE: check on device that PathView spaces items exactly `step` apart on this
        // open path (path length = pathItemCount * step). If they drift, adjust endX.
        PathView {
            id: pathView
            anchors.fill: parent
            visible: castRow.rolls
            focus: castRow.rolls
            interactive: false
            model: castRow.rolls ? castRow.people : []
            delegate: cellDelegate
            pathItemCount: castRow.visibleCount + 2
            preferredHighlightBegin: 1 / pathItemCount
            preferredHighlightEnd: 1 / pathItemCount
            highlightRangeMode: PathView.StrictlyEnforceRange
            highlightMoveDuration: 180
            path: Path {
                startX: castRow.cellW / 2 - castRow.step
                startY: castRow.cellH / 2
                PathLine {
                    x: castRow.cellW / 2 - castRow.step + pathView.pathItemCount * castRow.step
                    y: castRow.cellH / 2
                }
            }
 
            Keys.onLeftPressed: decrementCurrentIndex()
            Keys.onRightPressed: incrementCurrentIndex()
            Keys.onReturnPressed: castRow.personClicked(castRow.people[currentIndex])
            Keys.onEnterPressed: castRow.personClicked(castRow.people[currentIndex])
        }
 
        // 5 or fewer: a plain row, the ring moves
        ListView {
            id: listView
            anchors.fill: parent
            visible: !castRow.rolls
            focus: !castRow.rolls
            interactive: false
            orientation: ListView.Horizontal
            spacing: castRow.gap
            model: castRow.rolls ? [] : castRow.people
            delegate: cellDelegate
            keyNavigationEnabled: true
            keyNavigationWraps: false
 
            Keys.onReturnPressed: if (currentIndex >= 0) castRow.personClicked(castRow.people[currentIndex])
            Keys.onEnterPressed: if (currentIndex >= 0) castRow.personClicked(castRow.people[currentIndex])
        }
    }
}
 
