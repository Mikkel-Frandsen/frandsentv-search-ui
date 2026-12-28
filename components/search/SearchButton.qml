import QtQuick
import "../Theme.js" as Theme

// Pill button for the search messages: grey, white with focus.
FocusScope {
    id: root
    property string text: ""
    property real textPx: 20
    signal clicked()

    implicitWidth: label.implicitWidth + Math.round(textPx * 2.4)
    implicitHeight: Math.max(44, Math.round(textPx * 2.3))

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.activeFocus ? Theme.textStrong : Theme.surfaceHi
        Behavior on color { ColorAnimation { duration: 90 } }
        Text {
            id: label
            anchors.centerIn: parent
            text: root.text
            color: root.activeFocus ? Theme.bg : Theme.text
            font.pixelSize: Math.round(root.textPx)
            font.weight: Font.DemiBold
        }
    }
    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked() }
    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) clicked() }
    Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked() }
    MouseArea { anchors.fill: parent; onClicked: root.clicked() }

    Accessible.role: Accessible.Button
    Accessible.name: root.text
    Accessible.focusable: true
    Accessible.focused: root.activeFocus
    Accessible.onPressAction: root.clicked()
}
