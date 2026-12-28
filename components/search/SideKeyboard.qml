import QtQuick
import "../Theme.js" as Theme

// The keyboard next to the results: always on the page, so typing and browsing
// share one screen. Same keys and look as OnScreenKeyboard, which is a popup
// over the whole window and can't stand beside something.
//
// Arrows move, OK presses. Past an edge the matching exit signal is sent, and
// the key you were on is remembered for when you come back.
FocusScope {
    id: root

    property real u: 1                       // page scale, see SearchPage
    property int maxHeight: 10000            // the keys get lower to fit
    signal typed(string text)
    signal erased()
    signal cleared()
    signal exitUp()
    signal exitDown()
    signal exitRight(real y)                 // y: middle of the current key

    property int curRow: 0
    property int curCol: 0

    // Strings are characters; objects are special keys, w columns wide
    readonly property var keys: [
        ["a", "b", "c", "d", "e", "f"],
        ["g", "h", "i", "j", "k", "l"],
        ["m", "n", "o", "p", "q", "r"],
        ["s", "t", "u", "v", "w", "x"],
        ["y", "z", "æ", "ø", "å", "-"],
        ["1", "2", "3", "4", "5", "6"],
        ["7", "8", "9", "0", ".", "'"],
        [{ k: "space", l: "Space" }, { k: "back", l: "⌫" }, { k: "clear", l: "Clear" }]
    ].map(row => row.map(k => typeof k === "string" ? { k: "char", l: k, w: 1 } : Object.assign({ w: 2 }, k)))

    readonly property int gap: Math.max(4, Math.round(6 * u))
    readonly property int keyW: Math.max(40, Math.round(62 * u))
    readonly property int keyH: Math.max(24, Math.min(Math.max(38, Math.round(56 * u)),
        Math.floor((maxHeight + gap) / keys.length) - gap))

    implicitWidth: 6 * keyW + 5 * gap
    implicitHeight: keys.length * (keyH + gap) - gap

    // Dimmed while you browse, so it doesn't compete with the results
    opacity: activeFocus ? 1 : 0.6
    Behavior on opacity { NumberAnimation { duration: Theme.anim } }

    function moveH(d) {
        const c = curCol + d
        if (c >= keys[curRow].length) exitRight((curRow + 0.5) * (keyH + gap))
        else if (c >= 0) curCol = c
    }
    function moveV(d) {
        const r = curRow + d
        if (r < 0) { exitUp(); return }
        if (r >= keys.length) { exitDown(); return }
        const last = keys.length - 1         // three double keys under six single ones
        if (r === last && curRow !== last) curCol = Math.floor(curCol / 2)
        else if (curRow === last && r !== last) curCol = curCol * 2
        curRow = r
    }
    function press(r, c) {
        const key = keys[r][c]
        if (key.k === "char") typed(key.l)
        else if (key.k === "space") typed(" ")
        else if (key.k === "back") erased()
        else cleared()
    }
    function pressCurrent(event) {
        // Holding OK repeats only on the delete key
        if (!event.isAutoRepeat || keys[curRow][curCol].k === "back") press(curRow, curCol)
    }

    Keys.onLeftPressed: moveH(-1)
    Keys.onRightPressed: moveH(1)
    Keys.onUpPressed: moveV(-1)
    Keys.onDownPressed: moveV(1)
    Keys.onReturnPressed: event => pressCurrent(event)
    Keys.onEnterPressed: event => pressCurrent(event)
    Keys.onSpacePressed: typed(" ")          // a real keyboard

    Column {
        spacing: root.gap
        Repeater {
            model: root.keys
            delegate: Row {
                id: keyRow
                required property var modelData
                required property int index
                spacing: root.gap
                Repeater {
                    model: keyRow.modelData
                    delegate: Rectangle {
                        id: key
                        required property var modelData
                        required property int index
                        readonly property bool current: root.activeFocus && root.curRow === keyRow.index && root.curCol === index
                        width: modelData.w * root.keyW + (modelData.w - 1) * root.gap
                        height: root.keyH
                        radius: 10
                        color: current ? Theme.textStrong : keyArea.containsMouse ? "#3A3E48" : Theme.surfaceHi
                        scale: current ? 1.08 : 1.0
                        z: current ? 1 : 0
                        Behavior on scale { NumberAnimation { duration: 90 } }
                        Text {
                            anchors.centerIn: parent
                            text: key.modelData.l
                            color: key.current ? Theme.bg : Theme.text
                            font.pixelSize: Math.min(Math.round(root.keyH * 0.6), Math.max(16, Math.round(24 * root.u)))
                            font.weight: key.current ? Font.DemiBold : Font.Normal
                        }
                        MouseArea {
                            id: keyArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                root.forceActiveFocus()
                                root.curRow = keyRow.index
                                root.curCol = key.index
                                root.press(keyRow.index, key.index)
                            }
                        }
                        Accessible.role: Accessible.Button
                        Accessible.name: key.modelData.k === "back" ? "Delete" : key.modelData.l
                        Accessible.focusable: true
                        Accessible.focused: key.current
                        Accessible.onPressAction: root.press(keyRow.index, key.index)
                    }
                }
            }
        }
    }
}
