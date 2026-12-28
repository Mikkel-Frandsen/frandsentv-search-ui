import QtQuick
import "../Theme.js" as Theme

// The filters as one row of chips, like the ones on the person page: white pill
// = focus, accent underline = in use. Left/Right moves, OK picks. Focus arrives
// on the filter in use. In a narrow window the row scrolls sideways.
FocusScope {
    id: root

    property var filters: []                 // [{ key, label }]
    property string current: ""
    property real u: 1                       // page scale, see SearchPage
    property int margin: 0                   // room left and right, inside the scrolling area
    signal picked(string key)

    readonly property int currentPos: Math.max(0, filters.findIndex(f => f.key === current))
    property int cursor: currentPos

    readonly property int padX: Math.min(margin, Math.round(implicitHeight * 0.4))      // left and right of a label
    implicitHeight: Math.max(42, Math.round(56 * u)) + 4        // + the underline

    onActiveFocusChanged: if (activeFocus) cursor = currentPos
    onCursorChanged: Qt.callLater(reveal)

    function moveTo(i) { cursor = Math.max(0, Math.min(filters.length - 1, i)) }
    function pick() { picked(filters[cursor].key) }
    function reveal() {
        const chip = chips.itemAt(cursor)
        if (!chip) return
        const left = chip.x, right = chip.x + chip.width + 2 * (margin - padX)
        const x = Math.min(left, Math.max(flick.contentX, right - flick.width))
        flick.contentX = Math.max(0, Math.min(x, flick.contentWidth - flick.width))
    }

    Keys.onLeftPressed: moveTo(cursor - 1)
    Keys.onRightPressed: moveTo(cursor + 1)
    Keys.onReturnPressed: pick()
    Keys.onEnterPressed: pick()
    Keys.onSpacePressed: pick()

    Accessible.role: Accessible.PageTabList
    Accessible.name: "Filter"

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: row.width + 2 * (root.margin - root.padX)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentWidth > width
        Behavior on contentX { enabled: !flick.moving; NumberAnimation { duration: Theme.anim } }

        Row {
            id: row
            // The first label lines up with the page; its pill sticks out, like in NavigationBar
            x: root.margin - root.padX
            spacing: Math.round(10 * root.u)
            Repeater {
                id: chips
                model: root.filters
                delegate: Item {
                    id: chip
                    required property var modelData
                    required property int index
                    readonly property bool focused: root.activeFocus && index === root.cursor
                    readonly property bool selected: index === root.currentPos

                    width: label.implicitWidth + 2 * root.padX
                    height: root.implicitHeight

                    Rectangle {
                        width: parent.width
                        height: parent.height - 4
                        radius: height / 2
                        color: chip.focused ? Theme.textStrong : chipArea.containsMouse ? Theme.surfaceHi : "transparent"
                        Behavior on color { ColorAnimation { duration: 90 } }
                        Text {
                            id: label
                            anchors.centerIn: parent
                            text: chip.modelData.label
                            color: chip.focused ? Theme.bg : chip.selected ? Theme.textStrong : Theme.textDim
                            font.pixelSize: Math.max(15, Math.round(25 * root.u))
                            font.weight: chip.selected ? Font.DemiBold : Font.Normal
                        }
                    }
                    Rectangle {
                        visible: chip.selected
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: label.implicitWidth
                        height: 3
                        radius: 1.5
                        color: Theme.accent
                    }
                    MouseArea {
                        id: chipArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { root.forceActiveFocus(); root.cursor = chip.index; root.pick() }
                    }

                    Accessible.role: Accessible.PageTab
                    Accessible.name: chip.modelData.label
                    Accessible.selectable: true
                    Accessible.selected: chip.selected
                    Accessible.focusable: true
                    Accessible.focused: chip.focused
                    Accessible.onPressAction: { root.cursor = chip.index; root.pick() }
                }
            }
        }
    }
}
