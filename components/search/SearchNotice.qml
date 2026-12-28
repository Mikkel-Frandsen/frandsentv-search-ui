import QtQuick
import QtQuick.Layouts
import "../Theme.js" as Theme

// One line above results that are still on screen when the newest search got no answer.
FocusScope {
    id: root

    property string text: ""
    property string action: ""
    property real u: 1                       // page scale, see SearchPage
    signal triggered()

    implicitHeight: visible ? line.implicitHeight : 0

    RowLayout {
        id: line
        width: parent.width
        spacing: Math.round(24 * root.u)
        Text {
            Layout.fillWidth: true
            text: root.text
            color: Theme.text
            font.pixelSize: Math.max(15, Math.round(23 * root.u))
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
        SearchButton {
            focus: true
            text: root.action
            textPx: Math.max(15, 23 * root.u)
            onClicked: root.triggered()
        }
    }
}
