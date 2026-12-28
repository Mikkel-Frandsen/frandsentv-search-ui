
import QtQuick
import QtQuick.Controls
import "Theme.js" as Theme

// On-screen keyboard for the TV remote.
// Arrows move, Enter presses the key, Back/Escape cancels.
// A real keyboard also works while it's open (letters, Backspace, Enter).
//
//   OnScreenKeyboard { id: keyboard; onAccepted: text => myValue = text }
//   keyboard.openWith(myValue, "Row name")
Popup {
    id: kb

    property string text: ""
    property string title: ""
    property string placeholder: ""
    property int maxLength: 60
    property bool shift: false          // one-shot: next letter is uppercase
    signal accepted(string text)
    signal exitUp()                     // Up on the top row

    // For a page that shows the text itself and keeps its content in view (SearchPage)
    property bool showField: true
    property string hint: "Enter types · Back cancels · Done saves"
    property int hintSize: 14
    property real keyScale: 1.0
    readonly property real panelHeight: panel.height + 2 * panel.anchors.bottomMargin

    // Cursor position in the key grid
    property int curRow: 1
    property int curCol: 0

    function openWith(initial, heading) {
        text = initial || ""
        title = heading || ""
        shift = text.length === 0       // capitalise the first letter
        curRow = 1
        curCol = 0
        open()
    }

    // Every row is 11 units wide so Up/Down can keep the column by position.
    // A plain string is a character key; objects are special keys (w = width in units).
    readonly property var layout: [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "."],
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "å"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l", "æ", "ø"],
        [{ k: "shift", l: "⇧", w: 1.5 }, "z", "x", "c", "v", "b", "n", "m", "-",
            { k: "back", l: "⌫", w: 1.5 }],
        [{ k: "space", l: "Space", w: 6 }, { k: "clear", l: "Clear", w: 2 },
            { k: "done", l: "Done", w: 3 }]
    ]
    readonly property var keys: layout.map(row => row.map(
            k => typeof k === "string" ? { k: "char", l: k, w: 1 } : k))

    readonly property int unit: Math.round(70 * keyScale)      // px per width unit
    readonly property int keyH: Math.round(58 * keyScale)
    readonly property int gap: Math.max(3, Math.round(6 * keyScale))

    // Centre of a key, and the key in another row under a given position (in units)
    function centerOf(r, c) {
        let x = 0
        for (let i = 0; i < c; ++i) x += keys[r][i].w
        return x + keys[r][c].w / 2
    }
    function colAt(r, x) {
        let acc = 0
        for (let i = 0; i < keys[r].length; ++i) {
            acc += keys[r][i].w
            if (x < acc) return i
        }
        return keys[r].length - 1
    }
    function moveVertical(dir) {
        const r = curRow + dir
        if (r < 0) { exitUp(); return }
        if (r >= keys.length) return
        curCol = colAt(r, centerOf(curRow, curCol))
        curRow = r
    }

    function insert(s) {
        if (text.length >= maxLength) return
        text += s
    }
    function press(r, c) {
        const key = keys[r][c]
        switch (key.k) {
            case "char":
                insert(shift ? key.l.toUpperCase() : key.l)
                shift = false
                break
            case "shift": shift = !shift; break
            case "back":  text = text.slice(0, -1); break
            case "space": insert(" "); break
            case "clear": text = ""; shift = true; break
            case "done":
                kb.accepted(text.trim())
                kb.close()
                break
        }
    }

    parent: Overlay.overlay
    x: 0
    y: 0
    width: parent ? parent.width : 1280
    height: parent ? parent.height : 720
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape
    padding: 0
    onOpened: keyArea.forceActiveFocus()

    Overlay.modal: Rectangle { color: "#CC0F1014" }
    background: Item {}
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 120 } }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 } }

    contentItem: Item {
        id: keyArea
        focus: true

        Keys.onLeftPressed: kb.curCol = Math.max(0, kb.curCol - 1)
        Keys.onRightPressed: kb.curCol = Math.min(kb.keys[kb.curRow].length - 1, kb.curCol + 1)
        Keys.onUpPressed: kb.moveVertical(-1)
        Keys.onDownPressed: kb.moveVertical(1)
        Keys.onReturnPressed: kb.press(kb.curRow, kb.curCol)
        Keys.onEnterPressed: kb.press(kb.curRow, kb.curCol)
        Keys.onBackPressed: kb.close()
        // Physical keyboard: type straight into the field
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Backspace) {
                kb.text = kb.text.slice(0, -1)
                event.accepted = true
            } else if (event.text.length === 1 && event.text >= " " && event.key !== Qt.Key_Space) {
                kb.insert(event.text)
                kb.shift = false
                event.accepted = true
            } else if (event.key === Qt.Key_Space) {
                kb.insert(" ")
                event.accepted = true
            }
        }

        Column {
            id: panel
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: kb.showField ? 48 : Math.round(24 * kb.keyScale)
            spacing: Math.round(18 * kb.keyScale)

            Text {
                text: kb.title
                visible: kb.title.length > 0
                color: Theme.textDim
                font.pixelSize: 18
            }

            // The text being typed, with a blinking cursor
            Rectangle {
                visible: kb.showField
                width: 11 * kb.unit - kb.gap
                height: 60
                radius: 10
                color: "#14161B"
                border.color: Theme.textStrong
                border.width: 2

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text {
                        text: kb.text.length ? kb.text : kb.placeholder
                        color: kb.text.length ? Theme.textStrong : Theme.textFaint
                        font.pixelSize: 26
                        width: Math.min(implicitWidth, 11 * kb.unit - 60)
                        elide: Text.ElideLeft
                    }
                    Rectangle {
                        width: 2; height: 30
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.accent
                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            running: kb.opened
                            NumberAnimation { to: 0; duration: 500 }
                            NumberAnimation { to: 1; duration: 500 }
                        }
                    }
                }
            }

            Column {
                spacing: kb.gap
                Repeater {
                    model: kb.keys.length
                    delegate: Row {
                        id: keyRow
                        required property int index
                        spacing: kb.gap
                        Repeater {
                            model: kb.keys[keyRow.index]
                            delegate: Rectangle {
                                id: keyRect
                                required property int index
                                required property var modelData
                                readonly property bool isCurrent: kb.curRow === keyRow.index && kb.curCol === index
                                readonly property bool isShiftOn: modelData.k === "shift" && kb.shift
                                width: modelData.w * kb.unit - kb.gap
                                height: kb.keyH
                                radius: 10
                                color: isCurrent ? Theme.textStrong
                                    : modelData.k === "done" ? "#3A2E17"
                                        : isShiftOn ? Theme.accent
                                            : Theme.surfaceHi
                                scale: isCurrent ? 1.08 : 1.0
                                z: isCurrent ? 1 : 0
                                Behavior on scale { NumberAnimation { duration: 90 } }
                                Text {
                                    anchors.centerIn: parent
                                    text: keyRect.modelData.k === "char" && kb.shift
                                        ? keyRect.modelData.l.toUpperCase() : keyRect.modelData.l
                                    color: keyRect.isCurrent || keyRect.isShiftOn ? Theme.bg
                                        : keyRect.modelData.k === "done" ? Theme.accent : Theme.text
                                    font.pixelSize: Math.round((keyRect.modelData.k === "char" ? 24 : 18) * kb.keyScale)
                                    font.weight: keyRect.isCurrent ? Font.DemiBold : Font.Normal
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        kb.curRow = keyRow.index
                                        kb.curCol = keyRect.index
                                        kb.press(keyRow.index, keyRect.index)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Text {
                text: kb.hint
                color: Theme.textFaint
                font.pixelSize: kb.hintSize
            }
        }
    }
}

