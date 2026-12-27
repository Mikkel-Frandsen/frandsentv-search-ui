
import QtQuick
import QtQuick.Controls
import "Theme.js" as Theme

// "+" button and the "Add to manual row" popup.
// The popup has its own number pad, so the remote never leaves it:
//   arrows move, OK presses, digit keys on the remote type straight in,
//   Back closes. A real keyboard works too (digits, Backspace, Enter).
// Emits addRequested(categoryId, stremioId), stremioId = "movie:<id>" or "tv:<id>"
// (TMDB ids collide across types).
Item {
    id: root
    implicitWidth: 56
    implicitHeight: 56

    // The nav bar has its own "+" that calls openPopup(), so the round
    // floating button can be hidden with showButton: false.
    property bool showButton: true
    property string categoryId: "builtin:manually_added:home"

    signal addRequested(string categoryId, string stremioId)

    function openPopup() { popup.open() }

    // ---------- Round floating button ----------
    Rectangle {
        anchors.fill: parent
        visible: root.showButton
        readonly property bool lit: plusArea.containsMouse || plusFocus.activeFocus
        radius: width / 2
        color: lit ? Theme.textStrong : Theme.surfaceHi
        border.color: lit ? "transparent" : "#33FFFFFF"
        border.width: 1
        scale: lit ? Theme.focusScale : 1.0
        Behavior on scale { NumberAnimation { duration: Theme.anim } }
        Behavior on color { ColorAnimation { duration: Theme.anim } }

        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -2
            text: "+"
            color: parent.lit ? Theme.bg : Theme.text
            font.pixelSize: 32
            font.weight: Font.DemiBold
        }

        FocusScope {
            id: plusFocus
            anchors.fill: parent
            activeFocusOnTab: true
            Keys.onReturnPressed: popup.open()
            Keys.onEnterPressed:  popup.open()
        }

        MouseArea {
            id: plusArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: popup.open()
        }
    }

    // ---------- Popup ----------
    Popup {
        id: popup
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: 460
        modal: true
        focus: true
        padding: 28
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        property string idText: ""
        property bool isTv: false
        property bool shake: false
        readonly property int maxDigits: 9

        // Focus grid. rows have different widths, so Up/Down keep the
        // horizontal position (fraction of the row) rather than the index.
        //   0: Movie | TV show
        //   1-4: number pad
        //   5: Cancel | Add
        readonly property var pad: [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["clear", "0", "back"]]
        readonly property var rowSizes: [2, 3, 3, 3, 3, 2]
        property int curRow: 1
        property int curCol: 0

        function isAt(r, c) { return curRow === r && curCol === c }
        function moveH(d) { curCol = Math.max(0, Math.min(rowSizes[curRow] - 1, curCol + d)) }
        function moveV(d) {
            const r = curRow + d
            if (r < 0 || r >= rowSizes.length) return
            const x = (curCol + 0.5) / rowSizes[curRow]
            curCol = Math.min(rowSizes[r] - 1, Math.floor(x * rowSizes[r]))
            curRow = r
        }

        function typeDigit(d) {
            if (idText.length >= maxDigits) return
            if (idText.length === 0 && d === "0") return   // TMDB ids start at 1
            idText += d
        }
        function backspace() { idText = idText.slice(0, -1) }

        function press() {
            if (curRow === 0) {
                isTv = curCol === 1
            } else if (curRow <= 4) {
                const k = pad[curRow - 1][curCol]
                if (k === "back") backspace()
                else if (k === "clear") idText = ""
                else typeDigit(k)
            } else {
                if (curCol === 0) popup.close()
                else submit()
            }
        }

        function submit() {
            if (!idText.length) { shake = true; return }
            root.addRequested(root.categoryId, (isTv ? "tv:" : "movie:") + idText)
            idText = ""              // keep Movie / TV for adding several in a row
            popup.close()
        }

        onOpened: {
            curRow = 1
            curCol = 0
            grid.forceActiveFocus()
        }

        Overlay.modal: Rectangle { color: "#CC0F1014" }
        background: Rectangle {
            color: Theme.surface
            radius: 24
            border.color: "#1FFFFFFF"
            border.width: 1
        }
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 140 }
            NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: 140; easing.type: Easing.OutCubic }
        }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 } }

        contentItem: FocusScope {
            id: grid
            focus: true
            implicitWidth: content.implicitWidth
            implicitHeight: content.implicitHeight

            Keys.onLeftPressed:   popup.moveH(-1)
            Keys.onRightPressed:  popup.moveH(1)
            Keys.onUpPressed:     popup.moveV(-1)
            Keys.onDownPressed:   popup.moveV(1)
            Keys.onReturnPressed: popup.press()
            Keys.onEnterPressed:  popup.press()
            Keys.onBackPressed:   popup.close()
            Keys.onPressed: event => {
                if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9) {
                    popup.typeDigit(String(event.key - Qt.Key_0))
                    event.accepted = true
                } else if (event.key === Qt.Key_Backspace || event.key === Qt.Key_Delete) {
                    popup.backspace()
                    event.accepted = true
                }
            }

            Column {
                id: content
                width: parent.width
                spacing: 18

                // Title
                Column {
                    spacing: 6
                    Text {
                        text: "ADD TO ROW"
                        color: Theme.accent
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.letterSpacing: 2
                    }
                    Text {
                        text: "Manually added"
                        color: Theme.textStrong
                        font.pixelSize: 28
                        font.weight: Font.DemiBold
                    }
                }

                // Movie / TV show
                Row {
                    spacing: 10
                    Repeater {
                        model: ["Movie", "TV show"]
                        delegate: Pill {
                            required property int index
                            required property string modelData
                            width: 140
                            label: modelData
                            focused: popup.isAt(0, index)
                            selected: popup.isTv === (index === 1)
                            onClicked: { popup.curRow = 0; popup.curCol = index; popup.press() }
                        }
                    }
                }

                // The id
                Rectangle {
                    id: idBox
                    width: parent.width
                    height: 72
                    radius: 14
                    color: Theme.bg
                    border.color: popup.idText.length ? "#33FFFFFF" : "#1FFFFFFF"
                    border.width: 1

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 20
                        anchors.top: parent.top
                        anchors.topMargin: 10
                        text: "TMDB ID"
                        color: Theme.textFaint
                        font.pixelSize: 12
                        font.letterSpacing: 1.5
                    }
                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 20
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 8
                        spacing: 3
                        Text {
                            text: popup.idText.length ? popup.idText : "e.g. 603"
                            color: popup.idText.length ? Theme.textStrong : Theme.textFaint
                            font.pixelSize: 28
                            font.weight: popup.idText.length ? Font.DemiBold : Font.Normal
                            font.letterSpacing: popup.idText.length ? 2 : 0
                        }
                        Rectangle {
                            visible: popup.idText.length > 0
                            width: 2; height: 28
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.accent
                            SequentialAnimation on opacity {
                                loops: Animation.Infinite
                                running: popup.opened
                                NumberAnimation { to: 0; duration: 500 }
                                NumberAnimation { to: 1; duration: 500 }
                            }
                        }
                    }

                    // Nudge when Add is pressed with no id
                    SequentialAnimation {
                        running: popup.shake
                        onFinished: popup.shake = false
                        NumberAnimation { target: idBox; property: "x"; to: -8; duration: 50 }
                        NumberAnimation { target: idBox; property: "x"; to: 8; duration: 70 }
                        NumberAnimation { target: idBox; property: "x"; to: -4; duration: 60 }
                        NumberAnimation { target: idBox; property: "x"; to: 0; duration: 50 }
                    }
                }

                // Number pad
                Grid {
                    anchors.horizontalCenter: parent.horizontalCenter
                    columns: 3
                    spacing: 10
                    Repeater {
                        model: 12
                        delegate: Pill {
                            required property int index
                            readonly property int r: Math.floor(index / 3)
                            readonly property int c: index % 3
                            readonly property string key: popup.pad[r][c]
                            width: 124
                            height: 58
                            radius: 14
                            label: key === "back" ? "⌫" : key === "clear" ? "Clear" : key
                            fontSize: key.length === 1 ? 26 : 17
                            quiet: key.length > 1
                            focused: popup.isAt(r + 1, c)
                            onClicked: { popup.curRow = r + 1; popup.curCol = c; popup.press() }
                        }
                    }
                }

                // Cancel / Add
                Row {
                    anchors.right: parent.right
                    spacing: 12
                    Pill {
                        width: 130
                        label: "Cancel"
                        quiet: true
                        focused: popup.isAt(5, 0)
                        onClicked: popup.close()
                    }
                    Pill {
                        width: 130
                        label: "Add"
                        primary: true
                        dimmed: popup.idText.length === 0
                        focused: popup.isAt(5, 1)
                        onClicked: popup.submit()
                    }
                }


            }
        }
    }

    // Pill-shaped key: white when focused (like the nav bar and player controls),
    // accent outline when selected, warm tint for the primary action.
    component Pill: Rectangle {
        id: pill
        property string label: ""
        property bool focused: false
        property bool selected: false
        property bool primary: false
        property bool quiet: false
        property bool dimmed: false
        property int fontSize: 17
        signal clicked()

        height: 48
        radius: height / 2
        color: focused ? Theme.textStrong
            : selected || primary ? "#3A2E17"
                : quiet ? "transparent"
                    : Theme.surfaceHi
        border.color: focused ? "transparent"
            : selected ? Theme.accent
                : quiet ? "#33FFFFFF" : "transparent"
        border.width: selected && !focused ? 2 : 1
        opacity: dimmed && !focused ? 0.5 : 1
        scale: focused ? 1.06 : 1.0
        z: focused ? 1 : 0
        Behavior on scale { NumberAnimation { duration: 90 } }
        Behavior on color { ColorAnimation { duration: 90 } }

        Text {
            anchors.centerIn: parent
            text: pill.label
            color: pill.focused ? Theme.bg
                : pill.selected || pill.primary ? Theme.accent
                    : pill.quiet ? Theme.textDim : Theme.text
            font.pixelSize: pill.fontSize
            font.weight: pill.focused || pill.selected || pill.primary ? Font.DemiBold : Font.Normal
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.clicked()
        }
    }
}
