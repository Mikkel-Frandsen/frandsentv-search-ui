import QtQuick
import ".." as Components
import "../Theme.js" as Theme

// Settings > .env: the API keys. One row per key: what it is, the key (hidden but the last 4),
// whether it works, and Edit / Check / Show. "Check all" at the bottom.
//
// All the work is done by `manager` (CoreClient, which asks the core):
//   apiKeysChanged(keys)  (signal)   [{ key, label, hint?, masked? }]   sent after loadApiKeys()
//   manager.setApiKey(key, value)    save it
//   manager.checkApiKey(key)         start a check; answer with the signal below
//   signal apiKeyChecked(key, result, message)    result: "ok" | "rejected" | "unreachable"
// Without a manager the pane says so and does nothing else.
//
// Remote: Up/Down picks a key, Left/Right picks Edit / Check / Show, OK presses it.
// Up from the first key leaves the pane (exitUp). Edit opens the on-screen keyboard; Done saves
// and checks the key straight away.
FocusScope {
    id: pane

    property var manager: null
    signal exitUp()

    property var keys: []                   // filled by the apiKeysChanged(keys) signal
    property int current: 0                 // row; keys.length = "Check all"
    property int button: 0                  // 0 Edit, 1 Check, 2 Show
    property var status: ({})               // key -> { state, message, since }
    property var shown: ({})                // key -> true while "Show" is on
    property string editingKey: ""

    readonly property bool onCheckAll: current === keys.length

    function entry(k) { return keys.find(e => e.key === k) || null }
    function hasKey(e) { return !!(e && ((e.value && e.value.length) || (e.masked && e.masked.length))) }
    function buttonsFor(e) { return e && e.value ? ["Edit", "Check", shown[e.key] ? "Hide" : "Show"] : ["Edit", "Check"] }

    function setStatus(k, state, message) {
        const s = Object.assign({}, status)
        s[k] = { state: state, message: message || "", since: Date.now() }
        status = s
    }
    function check(k) {
        const e = entry(k)
        if (!manager || !e) return
        if (!hasKey(e)) { setStatus(k, "missing", ""); return }
        setStatus(k, "checking", "")
        manager.checkApiKey(k)
    }
    function checkAll() { for (const e of keys) check(e.key) }
    function edit(e) {
        editingKey = e.key
        keyboard.maxLength = 512
        keyboard.placeholder = "Type or paste the key"
        keyboard.openWith(e.value || "", e.label + " key")
    }
    function press() {
        if (onCheckAll) { checkAll(); return }
        const e = keys[current]
        if (!e) return
        const b = buttonsFor(e)[Math.min(button, buttonsFor(e).length - 1)]
        if (b === "Edit") edit(e)
        else if (b === "Check") check(e.key)
        else { const s = Object.assign({}, shown); s[e.key] = !s[e.key]; shown = s }
    }

    // What the row shows in place of the key
    function display(e) {
        if (e.value && shown[e.key]) return e.value
        if (e.value) return "\u2022".repeat(Math.min(16, Math.max(4, e.value.length - 4))) + e.value.slice(-4)
        if (e.masked) return e.masked
        return "Not set"
    }
    function stateOf(e) {
        const s = status[e.key]
        if (s) return s.state
        return hasKey(e) ? "unchecked" : "missing"
    }
    function stateText(e) {
        switch (stateOf(e)) {
        case "ok":          return "Works"
        case "rejected":    return "Key rejected"
        case "unreachable": return "Couldn\u2019t reach " + e.label
        case "checking":    return "Checking\u2026"
        case "missing":     return "Not set"
        default:            return "Not checked"
        }
    }
    function stateColor(e) {
        switch (stateOf(e)) {
        case "ok":          return "#3FB950"
        case "rejected":    return "#F85149"
        case "unreachable": return Theme.accent
        case "checking":    return Theme.textDim
        default:            return Theme.textFaint
        }
    }

    Connections {
        target: pane.manager
        ignoreUnknownSignals: true
        function onApiKeyChecked(key, result, message) { pane.setStatus(key, result, message) }
        // keys that are gone lose their result
        function onApiKeysChanged(keys) {
            pane.keys = keys
            pane.current = Math.min(pane.current, keys.length)
            const s = Object.assign({}, pane.status)
            for (const k in s) if (!pane.entry(k)) delete s[k]
            pane.status = s
        }
    }
    // No answer within 20 s counts as "couldn't reach"
    Timer {
        interval: 1000; repeat: true
        running: pane.visible && Object.keys(pane.status).some(k => pane.status[k].state === "checking")
        onTriggered: {
            for (const k in pane.status)
                if (pane.status[k].state === "checking" && Date.now() - pane.status[k].since > 20000)
                    pane.setStatus(k, "unreachable", "No answer within 20 seconds")
        }
    }

    Keys.onUpPressed: {
        if (current === 0) { exitUp(); return }
        current--
    }
    Keys.onDownPressed: current = Math.min(keys.length, current + 1)
    Keys.onLeftPressed: button = Math.max(0, button - 1)
    Keys.onRightPressed: if (!onCheckAll) button = Math.min(buttonsFor(keys[current]).length - 1, button + 1)
    Keys.onReturnPressed: press()
    Keys.onEnterPressed: press()

    // ---- no manager -----------------------------------------------------------------
    Text {
        visible: !pane.manager
        width: parent.width
        wrapMode: Text.WordWrap
        text: "API keys aren\u2019t connected yet. The app needs a settingsManager (see SETTINGSMANAGER-API.md)."
        color: Theme.textDim
        font.pixelSize: 24
    }

    // ---- rows -----------------------------------------------------------------------
    Column {
        id: list
        visible: !!pane.manager
        width: parent.width
        spacing: 8

        // column headings
        Item {
            width: parent.width; height: 34
            Text { x: 24; text: "SERVICE"; color: Theme.textFaint; font.pixelSize: 15; font.letterSpacing: 1.6; font.weight: Font.DemiBold }
            Text { x: 560; text: "KEY"; color: Theme.textFaint; font.pixelSize: 15; font.letterSpacing: 1.6; font.weight: Font.DemiBold }
            Text { x: 1040; text: "STATUS"; color: Theme.textFaint; font.pixelSize: 15; font.letterSpacing: 1.6; font.weight: Font.DemiBold }
        }

        Repeater {
            model: pane.keys
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool sel: pane.activeFocus && pane.current === index
                readonly property var btns: pane.buttonsFor(modelData)
                width: list.width
                height: 96
                radius: 14
                color: sel ? "#1FFFFFFF" : "transparent"
                border.width: sel ? 2 : 0
                border.color: "#55FFFFFF"

                Column {
                    x: 24; width: 510
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Text { width: parent.width; text: row.modelData.label; color: Theme.textStrong; font.pixelSize: 26; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    Text { width: parent.width; text: row.modelData.hint || row.modelData.key; color: Theme.textFaint; font.pixelSize: 17; elide: Text.ElideRight }
                }
                Text {
                    x: 560; width: 450
                    anchors.verticalCenter: parent.verticalCenter
                    text: pane.display(row.modelData)
                    color: pane.hasKey(row.modelData) ? Theme.text : Theme.textFaint
                    font.pixelSize: 22
                    font.family: "monospace"
                    elide: Text.ElideMiddle
                }
                Column {
                    x: 1040; width: 310
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Row {
                        spacing: 10
                        Rectangle {
                            width: 12; height: 12; radius: 6
                            anchors.verticalCenter: parent.verticalCenter
                            color: pane.stateColor(row.modelData)
                            SequentialAnimation on opacity {
                                running: pane.stateOf(row.modelData) === "checking"
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.25; duration: 450 }
                                NumberAnimation { to: 1; duration: 450 }
                                onRunningChanged: if (!running) parent.opacity = 1
                            }
                        }
                        Text { text: pane.stateText(row.modelData); color: pane.stateColor(row.modelData); font.pixelSize: 22; font.weight: Font.DemiBold }
                    }
                    Text {
                        width: parent.width
                        visible: text.length > 0
                        text: pane.status[row.modelData.key] ? pane.status[row.modelData.key].message : ""
                        color: Theme.textDim; font.pixelSize: 16
                        elide: Text.ElideRight
                    }
                }
                Row {
                    x: 1370                          // fixed, so Edit lines up on every row
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Repeater {
                        model: row.btns
                        Rectangle {
                            required property string modelData
                            required property int index
                            readonly property bool foc: row.sel && Math.min(pane.button, row.btns.length - 1) === index
                            width: Math.max(96, bl.implicitWidth + 40); height: 52; radius: 26
                            color: foc ? Theme.textStrong : "#26FFFFFF"
                            Text { id: bl; anchors.centerIn: parent; text: parent.modelData
                                   color: parent.foc ? Theme.bg : Theme.text; font.pixelSize: 20; font.weight: parent.foc ? Font.DemiBold : Font.Normal }
                            MouseArea { anchors.fill: parent; onClicked: { pane.current = row.index; pane.button = parent.index; pane.press() } }
                        }
                    }
                }
            }
        }

        Item { width: 1; height: 12 }
        Rectangle {
            readonly property bool sel: pane.activeFocus && pane.onCheckAll
            width: 260; height: 60; radius: 30
            color: sel ? Theme.textStrong : "#26FFFFFF"
            Text { anchors.centerIn: parent; text: "Check all"; color: parent.sel ? Theme.bg : Theme.text; font.pixelSize: 22; font.weight: Font.DemiBold }
            MouseArea { anchors.fill: parent; onClicked: { pane.current = pane.keys.length; pane.checkAll() } }
        }
        Text {
            text: "A key is saved when you press Done on the keyboard, and checked straight after."
            color: Theme.textFaint; font.pixelSize: 18
        }
    }

    Components.OnScreenKeyboard {
        id: keyboard
        onAccepted: text => {
            if (!pane.manager || !pane.editingKey) return
            pane.manager.setApiKey(pane.editingKey, text)
            // not check(): a brand new key isn't in `keys` yet, so check() would skip it
            if (text.trim().length) {
                pane.setStatus(pane.editingKey, "checking", "")
                pane.manager.checkApiKey(pane.editingKey)
            }
        }
        onClosed: pane.forceActiveFocus()
    }
}
