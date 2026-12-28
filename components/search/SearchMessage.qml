import QtQuick
import "../Theme.js" as Theme
import "../../icons"

// Fills the results area when there are none to show: what is going on, and a
// button when there is something to do about it.
FocusScope {
    id: root

    property string title: ""
    property string detail: ""
    property string action: ""               // "" = no button
    property bool error: false
    property real u: 1                       // page scale, see SearchPage
    signal triggered()

    readonly property bool hasAction: visible && action !== ""

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 32, Math.round(900 * Math.max(root.u, 0.7)))
        spacing: Math.round(16 * root.u)

        SearchIcon {
            // Leaves when the on-screen keyboard makes the area low
            visible: root.height > 300 * root.u + 60
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(72 * Math.max(root.u, 0.7)); height: width
            stroke: 1.5
            color: root.error ? "#E5484D" : Theme.textFaint
        }
        Text {
            width: parent.width
            text: root.title
            color: Theme.textStrong
            font.pixelSize: Math.max(20, Math.round(38 * root.u))
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
        Text {
            width: parent.width
            text: root.detail
            visible: text !== ""
            color: Theme.textDim
            font.pixelSize: Math.max(15, Math.round(25 * root.u))
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
        }
        Item { width: 1; height: Math.round(4 * root.u); visible: button.visible }
        SearchButton {
            id: button
            focus: true
            visible: root.action !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.action
            textPx: Math.max(16, 25 * root.u)
            onClicked: root.triggered()
        }
    }
}
