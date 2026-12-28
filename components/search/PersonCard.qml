import QtQuick
import QtQuick.Effects
import "../Theme.js" as Theme

// A person in the results: round photo with the name under it, focus as a white
// ring without scaling, like the cast row on the details page (CastRow).
// Beside posters the card is as tall as they are, with the name in line with the titles.
FocusScope {
    id: root

    property var person: ({})
    property real textPx: 16
    property bool besidePosters: false
    signal chosen()

    readonly property int ring: Theme.focusRing + 1
    readonly property int photo: besidePosters ? width - 2 * ring : Math.round(width * 0.8)
    readonly property int artHeight: besidePosters ? Math.round(width * 1.5) : photo + 2 * ring      // the photo's share of the card

    implicitHeight: artHeight + 8 + Math.ceil(textPx * 2.7)

    Rectangle {
        id: ringRect
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round((root.artHeight - height) / 2)
        width: root.photo + 2 * root.ring
        height: width
        radius: width / 2
        color: Theme.textStrong
        opacity: root.activeFocus ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
    }

    // Initials while the photo loads, or when there is none
    Rectangle {
        anchors.centerIn: ringRect
        width: root.photo
        height: width
        radius: width / 2
        color: Theme.surfaceHi
        visible: face.status !== Image.Ready
        Text {
            anchors.centerIn: parent
            text: root.person.title.split(" ").filter(w => w).slice(0, 2).map(w => w[0]).join("").toUpperCase()
            color: Theme.textDim
            font.pixelSize: Math.round(root.photo * 0.32)
            font.weight: Font.Bold
        }
    }

    Image {
        id: face
        width: root.photo
        height: width
        source: Theme.img(root.person.image, "w185")
        sourceSize.width: root.photo * 2
        fillMode: Image.PreserveAspectCrop
        verticalAlignment: Image.AlignTop       // portraits: keep the face, not the shoulders
        asynchronous: true
        visible: false
    }
    Rectangle { id: faceMask; width: root.photo; height: width; radius: width / 2; visible: false; layer.enabled: true }
    MultiEffect {
        anchors.centerIn: ringRect
        width: root.photo
        height: width
        source: face
        maskEnabled: true
        maskSource: faceMask
        visible: face.status === Image.Ready
        opacity: root.activeFocus ? 1.0 : 0.85
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
    }

    Text {
        y: root.artHeight + 8
        width: parent.width
        text: root.person.title
        color: root.activeFocus ? Theme.textStrong : Theme.text
        font.pixelSize: Math.round(root.textPx)
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
    }

    // Same rule as MediaCard: a press only counts if it started on this card
    property bool pressed: false
    onActiveFocusChanged: pressed = false
    Keys.onPressed: event => {
        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return
        event.accepted = true
        if (!event.isAutoRepeat) pressed = true
    }
    Keys.onReleased: event => {
        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return
        event.accepted = true
        if (event.isAutoRepeat || !pressed) return
        pressed = false
        root.chosen()
    }
    MouseArea {
        anchors.fill: parent
        onClicked: { root.forceActiveFocus(); root.chosen() }
    }

    Accessible.role: Accessible.Button
    Accessible.name: root.person.title + ", person"
    Accessible.focusable: true
    Accessible.focused: root.activeFocus
    Accessible.onPressAction: root.chosen()
}
