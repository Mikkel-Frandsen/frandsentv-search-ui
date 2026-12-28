import QtQuick
import "../Theme.js" as Theme

// Empty cards while the first answer is on its way, where the real ones will
// be. Takes its sizes from the SearchResults it stands in for.
Item {
    id: root

    required property var layout             // the SearchResults
    property bool grouped: false
    property bool people: false              // round cards (the People filter)

    clip: true
    // Fades in, so a quick answer doesn't flash grey boxes first
    opacity: visible ? 1 : 0
    Behavior on opacity { SequentialAnimation { PauseAnimation { duration: 120 } NumberAnimation { duration: 200 } } }

    Column {
        x: root.layout.leftMargin
        spacing: Math.round(4 * root.layout.u)
        SequentialAnimation on opacity {
            running: root.visible
            loops: Animation.Infinite
            NumberAnimation { to: 0.4; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.75; duration: 900; easing.type: Easing.InOutSine }
        }

        Repeater {
            model: root.grouped ? 3 : 2
            delegate: Column {
                id: block
                required property int index
                readonly property bool round: root.people || (root.grouped && index === 2)
                Item {
                    visible: root.grouped && block.index !== 1
                    width: 1
                    height: Math.round(root.layout.titlePx * 1.4)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(root.layout.titlePx * 5); height: Math.round(root.layout.titlePx * 0.8)
                        radius: 6
                        color: Theme.surfaceHi
                    }
                }
                Row {
                    topPadding: Theme.focusRing + 2
                    spacing: root.layout.gap
                    Repeater {
                        model: root.layout.columns
                        delegate: Item {
                            width: root.layout.cardWidth
                            height: Math.round(width * (block.round ? 0.8 : 1.6)) + Math.round(root.layout.textPx * 2.7)
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: block.round ? Math.round(parent.width * 0.8) : parent.width
                                height: block.round ? width : Math.round(parent.width * 1.5)
                                radius: block.round ? width / 2 : 8
                                color: Theme.surfaceHi
                            }
                        }
                    }
                }
            }
        }
    }
}
