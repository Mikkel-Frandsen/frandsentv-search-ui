import QtQuick
import "../Theme.js" as Theme

// Last card of a shortened group: opens the filter that shows all of it.
FocusScope {
    id: root
    property string text: ""
    property real textPx: 16
    signal chosen()

    implicitHeight: Math.round(width * 1.5)

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: root.activeFocus ? Theme.textStrong : Theme.surface
        Behavior on color { ColorAnimation { duration: 90 } }
        Text {
            anchors.fill: parent
            anchors.margins: 8
            text: root.text
            color: root.activeFocus ? Theme.bg : Theme.text
            font.pixelSize: Math.round(root.textPx)
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.WordWrap
        }
    }
    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) root.chosen() }
    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) root.chosen() }
    MouseArea { anchors.fill: parent; onClicked: { root.forceActiveFocus(); root.chosen() } }

    Accessible.role: Accessible.Button
    Accessible.name: root.text
    Accessible.focusable: true
    Accessible.focused: root.activeFocus
    Accessible.onPressAction: root.chosen()
}
