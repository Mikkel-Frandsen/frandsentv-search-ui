import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Theme.js" as Theme
import "../icons"
import FrandsenTV.Ui 1.0

// Quiet top bar that floats over the page's backdrop (sketch A).
// The bar handles Left/Right itself; the current tab gets a pill,
// and the pill turns white while the bar has focus.
FocusScope {
    id: root

    property int currentPage: 0
    property bool connectedToCore: false
    readonly property var pages: ["Home", "TV Shows", "Movies", "Apps", "Games"]
    readonly property int pageCount: pages.length

    // Left/Right move a cursor along the bar: the tabs, then "Edit rows" at the
    // end. The page follows the cursor once it rests on a tab for a moment, so
    // passing over Apps/Games on the way to "Edit rows" doesn't switch pages.
    // OK on a tab switches at once; OK on "Edit rows" opens Manage rows for
    // the page you're on (it also has "New row").
    property bool showEditRows: true
    // Search is left of the tabs, at -1: it opens over the page with OK, and resting
    // on it does nothing.
    property int cursor: 0                        // -1 = Search, 0..pageCount-1 = tabs, pageCount = Edit rows, pageCount+1 = "+", pageCount+2 = Settings, pageCount+3 = Room
    readonly property bool onSearch: cursor === -1
    readonly property bool onEditRows: cursor === pageCount
    readonly property bool onManualAdd: cursor === pageCount + 1
    readonly property bool onSettings: cursor === pageCount + 2
    readonly property bool onRoom: cursor === pageCount + 3
    property bool showRoom: false                 // only when the app has a roomControl

    // Settings > Nav bar size / Nav bar text size
    readonly property real k: Ui.navScale
    readonly property int textPx: Math.round(Ui.navTextSize)
    readonly property int pillH: Math.round(40 * k)

    signal pageSelected(int page)
    signal searchRequested()             // magnifying glass
    signal exitDown()
    signal editRowsRequested()
    signal manualAddRequested()          // "+": add a title to a manual row by id
    signal settingsRequested()           // gear: sizes of text, rows and this bar
    signal roomRequested()               // bulb: lights and air purifier

    height: Math.round(84 * k)

    onActiveFocusChanged: if (activeFocus) cursor = currentPage
    onCurrentPageChanged: if (!activeFocus) cursor = currentPage

    function moveTo(c) {
        const last = !showEditRows ? pageCount - 1 : showRoom ? pageCount + 3 : pageCount + 2
        cursor = Math.max(-1, Math.min(c, last))
        if (cursor >= 0 && cursor < pageCount) dwell.restart(); else dwell.stop()
    }
    function commit() {
        dwell.stop()
        if (cursor >= 0 && cursor < pageCount && cursor !== currentPage) pageSelected(cursor)
    }
    Timer { id: dwell; interval: 400; onTriggered: root.commit() }

    Keys.onLeftPressed:  moveTo(cursor - 1)
    Keys.onRightPressed: moveTo(cursor + 1)
    Keys.onDownPressed:  { commit(); exitDown() }
    function goHome() { cursor = 0; commit() }
    Keys.onBackPressed: goHome()
    Keys.onEscapePressed: goHome()
    // Back from the search page: on the button that opened it
    function focusSearch() {
        forceActiveFocus()
        cursor = -1
    }
    // Back from the room panel: on the button that opened it
    function focusRoom() {
        forceActiveFocus()
        cursor = pageCount + 3
    }
    function activate() {
        if (onSearch) searchRequested()
        else if (onEditRows) editRowsRequested()
        else if (onManualAdd) manualAddRequested()
        else if (onSettings) settingsRequested()
        else if (onRoom) roomRequested()
        else commit()
    }
    Keys.onReturnPressed: activate()
    Keys.onEnterPressed:  activate()

    // Darkens the top of the backdrop so the tabs stay readable
    Rectangle {
        anchors.fill: parent
        anchors.bottomMargin: -40
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#B30F1014" }
            GradientStop { position: 1.0; color: "#000F1014" }
        }
    }

    RowLayout {
        id: bar
        anchors.fill: parent
        // The magnifying glass lines up with the page text at 64 px (its pill sticks out to the left)
        anchors.leftMargin: 64 - Math.round((root.pillH - searchButton.iconSize) / 2)
        anchors.rightMargin: 64
        spacing: Math.round(8 * root.k)


        // Settings > Tab position: 0 = tabs on the left, 100 = pushed right up
        // against "Edit rows". The spacer takes that share of the free room.
        Item {
            visible: Ui.navTabsPos > 0            // hidden at 0, so it adds no spacing either
            Layout.preferredWidth: Math.max(0, Math.round(Ui.navTabsPos / 100
                * (bar.width - tabsRow.implicitWidth - rightGroup.implicitWidth - 3 * bar.spacing - 32)))
        }

        RowLayout {
            id: tabsRow
            spacing: bar.spacing

            Button {
                id: searchButton
                readonly property int iconSize: Math.round(root.textPx * 24 / 18)
                readonly property bool isFocused: root.onSearch && root.activeFocus
                flat: true
                focusPolicy: Qt.NoFocus
                padding: 0
                contentItem: Item {
                    SearchIcon {
                        anchors.centerIn: parent
                        width: searchButton.iconSize; height: width
                        color: searchButton.isFocused ? Theme.bg : Theme.textDim
                    }
                }
                background: Rectangle {
                    implicitWidth: root.pillH
                    implicitHeight: root.pillH
                    radius: height / 2
                    color: searchButton.isFocused ? Theme.textStrong : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
                onClicked: root.searchRequested()
                Accessible.name: "Search"
            }

            Repeater {
                model: root.pages

                delegate: Button {
                    id: tab
                    required property int index
                    required property string modelData

                    readonly property bool isCurrent: root.currentPage === index
                    readonly property bool isFocused: root.activeFocus && root.cursor === index

                    text: modelData
                    flat: true
                    focusPolicy: Qt.NoFocus      // keys are handled by the bar, not each button
                    padding: 0

                    contentItem: Text {
                        text: tab.text
                        leftPadding: Math.round(18 * root.k); rightPadding: Math.round(18 * root.k)
                        color: tab.isFocused ? Theme.bg : tab.isCurrent ? Theme.textStrong : Theme.textDim
                        font.pixelSize: root.textPx
                        font.weight: tab.isCurrent ? Font.DemiBold : Font.Normal
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                    }

                    background: Rectangle {
                        implicitHeight: root.pillH
                        radius: height / 2
                        color: tab.isFocused ? Theme.textStrong
                            : tab.isCurrent ? "#24FFFFFF" : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }

                    onClicked: root.pageSelected(index)
                }
            }
        }

        Item { Layout.fillWidth: true }

        RowLayout {
            id: rightGroup
            spacing: bar.spacing

            Button {
                id: editRows
                visible: root.showEditRows
                readonly property bool isFocused: root.onEditRows && root.activeFocus
                text: "Edit rows"
                flat: true
                focusPolicy: Qt.NoFocus
                padding: 0
                Layout.rightMargin: Math.round(16 * root.k)
                contentItem: Text {
                    text: "✎  " + editRows.text
                    leftPadding: Math.round(18 * root.k); rightPadding: Math.round(18 * root.k)
                    color: editRows.isFocused ? Theme.bg : Theme.textDim
                    font.pixelSize: Math.max(1, root.textPx - 1)
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    implicitHeight: root.pillH
                    radius: height / 2
                    color: editRows.isFocused ? Theme.textStrong : "transparent"
                    border.color: editRows.isFocused ? "transparent" : "#33FFFFFF"
                    border.width: 1
                }
                onClicked: root.editRowsRequested()
            }

            Button {
                id: manualAdd
                visible: root.showEditRows
                readonly property bool isFocused: root.onManualAdd && root.activeFocus
                text: "+"
                flat: true
                focusPolicy: Qt.NoFocus
                padding: 0
                Layout.rightMargin: Math.round(16 * root.k)
                contentItem: Text {
                    text: manualAdd.text
                    color: manualAdd.isFocused ? Theme.bg : Theme.textDim
                    font.pixelSize: Math.round(root.textPx * 22 / 18)
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    implicitWidth: root.pillH
                    implicitHeight: root.pillH
                    radius: height / 2
                    color: manualAdd.isFocused ? Theme.textStrong : "transparent"
                    border.color: manualAdd.isFocused ? "transparent" : "#33FFFFFF"
                    border.width: 1
                }
                onClicked: root.manualAddRequested()
            }

            Button {
                id: settingsButton
                visible: root.showEditRows
                readonly property bool isFocused: root.onSettings && root.activeFocus
                text: "⚙"
                flat: true
                focusPolicy: Qt.NoFocus
                padding: 0
                Layout.rightMargin: Math.round(16 * root.k)
                contentItem: Text {
                    text: settingsButton.text
                    color: settingsButton.isFocused ? Theme.bg : Theme.textDim
                    font.pixelSize: Math.round(root.textPx * 22 / 18)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    implicitWidth: root.pillH
                    implicitHeight: root.pillH
                    radius: height / 2
                    color: settingsButton.isFocused ? Theme.textStrong : "transparent"
                    border.color: settingsButton.isFocused ? "transparent" : "#33FFFFFF"
                    border.width: 1
                }
                onClicked: root.settingsRequested()
            }

            Button {
                id: roomButton
                visible: root.showEditRows && root.showRoom
                readonly property bool isFocused: root.onRoom && root.activeFocus
                flat: true
                focusPolicy: Qt.NoFocus
                padding: 0
                Layout.rightMargin: Math.round(16 * root.k)
                contentItem: Item {
                    BulbIcon {
                        anchors.centerIn: parent
                        width: Math.round(root.textPx * 24 / 18); height: width
                        color: roomButton.isFocused ? Theme.bg : Theme.textDim
                    }
                }
                background: Rectangle {
                    implicitWidth: root.pillH
                    implicitHeight: root.pillH
                    radius: height / 2
                    color: roomButton.isFocused ? Theme.textStrong : "transparent"
                    border.color: roomButton.isFocused ? "transparent" : "#33FFFFFF"
                    border.width: 1
                }
                onClicked: root.roomRequested()
                Accessible.name: "Lights and air purifier"
            }

            // Core status: a small dot instead of the old "CORE: ONLINE" text
            Rectangle {
                width: Math.round(8 * root.k); height: width; radius: width / 2
                color: root.connectedToCore ? "#3DBE8B" : "#E5484D"
            }

            Text {
                id: clock
                Layout.leftMargin: Math.round(10 * root.k)
                color: Theme.textDim
                font.pixelSize: root.textPx
                text: Qt.formatTime(new Date(), "HH:mm")
                Timer {
                    interval: 10000; running: true; repeat: true
                    onTriggered: clock.text = Qt.formatTime(new Date(), "HH:mm")
                }
            }
        }
    }
}
