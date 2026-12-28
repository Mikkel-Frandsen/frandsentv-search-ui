import QtQuick
import "../Theme.js" as Theme

// Empty cards while the first answer is on its way, where the real ones will
// be. Takes its sizes from the SearchResults it stands in for.
Item {
    id: root

    required property var layout             // the SearchResults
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
            model: 3
            delegate: Row {
                topPadding: Theme.focusRing + 2
                spacing: root.layout.gap
                Repeater {
                    model: root.layout.columns
                    delegate: Item {
                        width: root.layout.cardWidth
                        height: Math.round(width * (root.people ? 0.8 : 1.6)) + Math.round(root.layout.textPx * 2.7)
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: root.people ? Math.round(parent.width * 0.8) : parent.width
                            height: root.people ? width : Math.round(parent.width * 1.5)
                            radius: root.people ? width / 2 : 8
                            color: Theme.surfaceHi
                        }
                    }
                }
            }
        }
    }
}
