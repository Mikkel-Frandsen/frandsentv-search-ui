
import QtQuick
import QtQuick.Controls

// Focusable "+ Add row" pill: quiet at rest, white when focused (like the nav bar).
// Works with a remote (Enter/Return/OK) and with mouse clicks.
FocusScope {
    id: root

    property string text: "+  Add row"

    signal clicked()
    signal exitUp()

    implicitWidth: 220
    implicitHeight: 48

    Keys.onReturnPressed: root.clicked()
    Keys.onEnterPressed:  root.clicked()
    Keys.onSpacePressed:  root.clicked()
    Keys.onUpPressed:     root.exitUp()

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.activeFocus ? "#FFFFFF" : "#2A2D35"

        Text {
            anchors.centerIn: parent
            text: root.text
            color: root.activeFocus ? "#0F1014" : "#E6E6E6"
            font.pixelSize: 17
            font.weight: Font.DemiBold
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.forceActiveFocus()
                root.clicked()
            }
        }
    }
}

