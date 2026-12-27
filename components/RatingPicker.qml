
import QtQuick
import "Theme.js" as Theme

// 1-10 rating picker for the remote. Used by MovieDetails (A) and QuickMenu (C).
//   Left/Right: move   OK: accepted(value)   Back/Esc/Up: canceled()
// Call start(currentRating) to show it with focus on the current rating (or 7).
FocusScope {
    id: root

    property int value: 7
    property int size: 44                 // circle diameter in px

    signal accepted(int value)
    signal canceled()

    implicitWidth: row.implicitWidth
    implicitHeight: Math.round(size * 1.2)

    function start(current) {
        value = current > 0 ? current : 7
        forceActiveFocus(Qt.TabFocusReason)
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: Math.round(root.size * 0.18)

        Repeater {
            model: 10
            delegate: Rectangle {
                id: dot
                required property int index
                readonly property int n: index + 1
                readonly property bool current: n === root.value
                readonly property bool filled: n <= root.value

                width: root.size
                height: root.size
                radius: width / 2
                color: current ? Theme.accent : filled ? "#3A2E1C" : Theme.surface
                border.width: current && root.activeFocus ? 3 : 0
                border.color: Theme.textStrong
                scale: current && root.activeFocus ? 1.15 : 1.0
                Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: dot.n
                    font.pixelSize: Math.round(root.size * 0.4)
                    font.weight: Font.DemiBold
                    color: dot.current ? Theme.bg : dot.filled ? Theme.accent : Theme.textDim
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: { root.value = dot.n; root.accepted(dot.n) }
                }
            }
        }
    }

    Keys.onLeftPressed:   root.value = Math.max(1, root.value - 1)
    Keys.onRightPressed:  root.value = Math.min(10, root.value + 1)
    Keys.onReturnPressed: root.accepted(root.value)
    Keys.onEnterPressed:  root.accepted(root.value)
    Keys.onBackPressed:   root.canceled()
    Keys.onEscapePressed: root.canceled()
    Keys.onUpPressed:     root.canceled()
    Keys.onDownPressed:   event => event.accepted = true   // keep focus here
}

