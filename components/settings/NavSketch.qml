import QtQuick
import "../Theme.js" as Theme
import FrandsenTV.Ui 1.0

// The top bar as the sketches draw it: same height, pills, text size and tab position as NavigationBar.
Item {
    id: nav
    property int current: 0
    readonly property real k: Ui.navScale
    width: parent ? parent.width : 1920
    height: Math.round(84 * k)

    readonly property var names: ["Home", "TV Shows", "Movies", "Apps", "Games"]
    readonly property int rightW: 330 * k
    readonly property int free: width - 64 - 64 - tabs.width - rightW

    Row {
        id: tabs
        x: 64 - Math.round(18 * nav.k) + Math.max(0, Math.round(Ui.navTabsPos / 100 * nav.free))
        anchors.verticalCenter: parent.verticalCenter
        spacing: Math.round(8 * nav.k)
        Repeater {
            model: nav.names
            Rectangle {
                required property int index
                required property string modelData
                height: Math.round(40 * nav.k)
                width: label.implicitWidth + 2 * Math.round(18 * nav.k)
                radius: height / 2
                color: index === nav.current ? "#26FFFFFF" : "transparent"
                Text {
                    id: label
                    anchors.centerIn: parent
                    text: parent.modelData
                    color: parent.index === nav.current ? Theme.textStrong : Theme.textDim
                    font.pixelSize: Math.round(Ui.navTextSize)
                    font.weight: parent.index === nav.current ? Font.DemiBold : Font.Normal
                }
            }
        }
    }
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 64
        anchors.verticalCenter: parent.verticalCenter
        spacing: Math.round(14 * nav.k)
        Text { text: "Edit rows"; color: Theme.textDim; font.pixelSize: Math.round(Ui.navTextSize); anchors.verticalCenter: parent.verticalCenter }
        Text { text: "+"; color: Theme.textDim; font.pixelSize: Math.round(Ui.navTextSize * 1.4); anchors.verticalCenter: parent.verticalCenter }
        Text { text: "\u2699"; color: Theme.textDim; font.pixelSize: Math.round(Ui.navTextSize * 1.3); anchors.verticalCenter: parent.verticalCenter }
    }
}
