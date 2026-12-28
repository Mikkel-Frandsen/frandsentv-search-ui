import QtQuick
import "../Theme.js" as Theme
import "../../icons"

// The search field: icon, text, clear button.
// A real text field, so a physical keyboard, paste and input methods just work.
// Right at the end of the text goes to the clear button, Left comes back.
//
// Enter/OK does one of two things:
//   - after typing here with a real keyboard: submitted()
//   - otherwise (a remote has no letters): keyboardRequested()
FocusScope {
    id: root

    property string text: ""                 // owned by the page, changed through edited()
    property string placeholder: ""
    property bool editing: false             // the keyboard beside the results is typing into this field
    property real u: 1                       // page scale, see SearchPage
    property int maxLength: 60
    readonly property bool typedHere: input.typed

    signal edited(string text)
    signal cleared()
    signal submitted()
    signal keyboardRequested()

    implicitHeight: Math.max(48, Math.round(66 * u))

    onTextChanged: if (input.text !== text) input.text = text

    function focusInput() { input.forceActiveFocus() }
    function selectAll() { input.selectAll() }
    // Typing that started somewhere else on the page
    function append(s) {
        input.typed = true
        input.cursorPosition = input.length
        input.insert(input.length, s)
        root.edited(input.text)
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: "#14161B"
        border.width: input.activeFocus || root.editing ? Theme.focusRing : 1
        border.color: input.activeFocus || root.editing ? Theme.textStrong : "#33FFFFFF"
    }

    SearchIcon {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: Math.round(root.height * 0.36)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.round(root.height * 0.42); height: width
        color: input.activeFocus || root.editing ? Theme.textStrong : Theme.textDim
    }

    TextInput {
        id: input
        property bool typed: false           // the last input came from a real keyboard
        focus: true
        anchors.left: icon.right
        anchors.leftMargin: Math.round(root.height * 0.22)
        anchors.right: clearButton.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        color: Theme.textStrong
        selectionColor: Theme.accent
        selectedTextColor: Theme.bg
        selectByMouse: true
        maximumLength: root.maxLength
        font.pixelSize: Math.round(root.height * 0.4)
        inputMethodHints: Qt.ImhNoPredictiveText

        cursorDelegate: Rectangle {
            width: 2
            color: Theme.accent
            visible: input.activeFocus || root.editing
            SequentialAnimation on opacity {
                loops: Animation.Infinite
                running: input.activeFocus || root.editing
                NumberAnimation { to: 0; duration: 500 }
                NumberAnimation { to: 1; duration: 500 }
            }
        }

        onTextEdited: { typed = true; root.edited(text) }
        onActiveFocusChanged: if (!activeFocus) typed = false

        function enter() { if (typed && text.trim() !== "") root.submitted(); else root.keyboardRequested() }
        Keys.onReturnPressed: enter()
        Keys.onEnterPressed: enter()
        Keys.onRightPressed: event => {
            if (clearButton.visible && cursorPosition === length && !(event.modifiers & Qt.ShiftModifier))
                clearButton.forceActiveFocus()
            else event.accepted = false
        }

        Accessible.role: Accessible.EditableText
        Accessible.name: "Search"
        Accessible.description: root.placeholder
        Accessible.searchEdit: true
    }

    Text {
        anchors.left: input.left
        anchors.right: input.right
        anchors.verticalCenter: parent.verticalCenter
        leftPadding: 4
        visible: input.length === 0 && input.preeditText === ""
        text: root.placeholder
        color: Theme.textFaint
        font.pixelSize: input.font.pixelSize
        elide: Text.ElideRight
        Accessible.ignored: true
    }

    Rectangle {
        id: clearButton
        anchors.right: parent.right
        anchors.rightMargin: Math.round(root.height * 0.18)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.round(root.height * 0.64); height: width
        radius: width / 2
        visible: input.length > 0
        color: activeFocus ? Theme.textStrong : clearArea.containsMouse ? Theme.surfaceHi : "transparent"

        function press() { input.forceActiveFocus(); root.cleared() }
        Keys.onLeftPressed: input.forceActiveFocus()
        Keys.onReturnPressed: press()
        Keys.onEnterPressed: press()
        Keys.onSpacePressed: press()

        CloseIcon {
            anchors.centerIn: parent
            width: Math.round(parent.width * 0.6); height: width
            color: clearButton.activeFocus ? Theme.bg : Theme.textDim
        }
        MouseArea {
            id: clearArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: clearButton.press()
        }
        Accessible.role: Accessible.Button
        Accessible.name: "Clear search"
        Accessible.onPressAction: press()
    }

    // Clicking anywhere in the pill edits the text
    TapHandler {
        onTapped: point => { if (point.position.x < clearButton.x || !clearButton.visible) input.forceActiveFocus() }
    }
}
