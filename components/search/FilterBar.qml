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
            // The focus pill and the underline glide from chip to chip
            component Glider: Rectangle {
                property Item chip: null
                property real inset: 0
                parent: flick.contentItem
                x: chip ? row.x + chip.x + inset : 0
                width: chip ? chip.width - 2 * inset : 0
                radius: height / 2
                // Not before the first position is known, and not while resizing
                property bool glide: false
                Behavior on x { enabled: glide; NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                Behavior on width { enabled: glide; NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
            }
            Glider {
                z: -1
                chip: chips.count > root.cursor ? chips.itemAt(root.cursor) : null
                height: root.implicitHeight - 4
                color: Theme.textStrong
                glide: root.activeFocus && opacity === 1
                opacity: root.activeFocus ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }
            Glider {
                chip: chips.count > root.currentPos ? chips.itemAt(root.currentPos) : null
                inset: root.padX
                y: root.implicitHeight - height
                height: 3
                color: Theme.accent
                glide: root.visible
            }
            Repeater {
                id: chips
                model: root.filters
                delegate: Item {
                    id: chip
                    required property var modelData
                    required property int index
                    readonly property bool focused: root.activeFocus && index === root.cursor
                    readonly property bool selected: index === root.currentPos

                    width: Math.ceil(boldLabel.advanceWidth) + 2 * root.padX    // no jump when it turns bold
                    TextMetrics { id: boldLabel; text: chip.modelData.label; font.pixelSize: label.font.pixelSize; font.weight: Font.DemiBold }
                    height: root.implicitHeight

                    Rectangle {
                        width: parent.width
                        height: parent.height - 4
                        radius: height / 2
                        color: chipArea.containsMouse && !chip.focused ? Theme.surfaceHi : "transparent"
                        Behavior on color { ColorAnimation { duration: 90 } }
                        Text {
                            id: label
                            anchors.centerIn: parent
                            text: chip.modelData.label
                            color: chip.focused ? Theme.bg : chip.selected ? Theme.textStrong : Theme.textDim
                            Behavior on color { ColorAnimation { duration: 120 } }
                            font.pixelSize: Math.max(15, Math.round(25 * root.u))
                            font.weight: chip.selected ? Font.DemiBold : Font.Normal
                        }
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
