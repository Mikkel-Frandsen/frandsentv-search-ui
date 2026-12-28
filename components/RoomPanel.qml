import QtQuick
import QtQuick.Controls
import "Theme.js" as Theme

// Lights and air purifier, from the bulb in the top bar.
//
// Remote: Up/Down picks a row. On a light, Left/Right dims and OK turns it on or off. On the
//         purifier, Left/Right picks Off / Sleep / Medium / Turbo and OK sets it. Back closes, or goes
//         back to the first list.
//
// `control` does the work (RoomControl, room/RoomControl.h). It connects when the panel opens and
// lets go when it closes, so the phone can reach the light again.
Popup {
    id: root

    property var control: null

    property string view: "main"             // "main" | "find" | "remove" | "ids"
    property string sure: ""                 // row in "remove" that OK was pressed on once
    property int modeCursor: 1               // focused choice on the purifier's row

    readonly property var lights: control ? control.lights : []
    readonly property var finder: control ? control.finder : ({ found: [] })
    readonly property var purifier: control ? control.purifier : ({})
    readonly property var modes: [{ id: "off", label: "Off" }, { id: "sleep", label: "Sleep" },
                                  { id: "medium", label: "Medium" }, { id: "turbo", label: "Turbo" }]
    readonly property var steps: [1, 5, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100]
    readonly property real s: parent ? parent.height / 1080 : 1

    // Rows by key, so a change in a light's state doesn't rebuild the list or move the focus
    property var keys: []
    readonly property var wantedKeys: {
        if (view === "find") return finder.found.map(l => "found:" + l.address)
        if (view === "remove") return lights.map(l => "remove:" + l.address).concat(purifier.added ? ["remove:purifier"] : [])
        if (view === "ids") return []
        return lights.map(l => "light:" + l.address)
            .concat(purifier.added ? ["purifier", "addLight"] : ["addLight", "addPurifier"])
            .concat(purifier.signIn === "code" ? ["newCode"] : [])
            .concat(lights.length || purifier.added ? ["remove"] : [])
    }
    onWantedKeysChanged: {
        if (JSON.stringify(keys) === JSON.stringify(wantedKeys)) return
        // Stay on the same row if it is still there. Adding the purifier turns one row into another.
        const index = list.currentIndex
        const key = keys[index] === "addPurifier" && purifier.added ? "purifier" : keys[index]
        keys = wantedKeys
        list.currentIndex = keys.includes(key) ? keys.indexOf(key) : Math.max(0, Math.min(index, keys.length - 1))
    }

    function lightOf(key) {
        const address = key.slice(key.indexOf(":") + 1)
        return lights.find(l => l.address === address) || finder.found.find(l => l.address === address) || ({})
    }
    function show(name) {
        view = name
        sure = ""
        list.currentIndex = 0
    }

    function label(key) {
        switch (key.split(":")[0]) {
        case "light":
        case "found":     return lightOf(key).name || "Hue light"
        case "remove":    return key === "remove" ? "Remove a device"
                               : (key === "remove:purifier" ? purifier.name : lightOf(key).name) || ""
        case "addLight":  return lights.length ? "Add another light" : "Add a light"
        case "purifier":  return purifier.name || "Air purifier"
        case "newCode":   return "Start the sign-in again"
        case "addPurifier":
            switch (purifier.signIn) {
            case "sending":  return "Sending the code\u2026"
            case "code":     return "Type the emailed code"
            case "checking": return "Signing in\u2026"
            default:         return "Add the air purifier"
            }
        }
        return ""
    }
    // Text at the right edge, for rows without controls of their own
    function note(key) {
        if (key.startsWith("light:")) {
            const l = lightOf(key)
            if (l.error) return "OK tries again"
            if (!l.known) return "Connecting\u2026"
            return l.on ? l.percent + "%" : "Off"
        }
        if (key.startsWith("found:")) return finder.pairing && key === "found:" + finder.pairing ? "Pairing\u2026" : ""
        if (key.startsWith("remove:")) return sure === key ? "OK again removes it" : ""
        if (key === "purifier") return purifier.error ? "OK tries again" : purifier.mode === "" ? "Connecting\u2026" : ""
        return ""
    }
    function problem(key) {
        if (key.startsWith("light:")) return lightOf(key).error || ""
        if (key === "purifier") return purifier.error || ""
        if (key === "addPurifier") return purifier.signInError || ""
        return ""
    }
    readonly property string help: {
        if (view === "ids")
            return "The purifier needs the IDs of Philips\u2019 own app. Save them as one line in this file, then restart FrandsenTV:\n\n"
                 + (purifier.idsFile || "") + "\n\nIt is the same text as the PHILIPS_IDS secret of the night app."
        if (view !== "find") return ""
        if (finder.pairing) return "Pairing with the light\u2026"
        if (finder.error) return finder.error + "\n\nOK searches again."
        return "Looking for Hue lights\u2026\n\nTurn the light on. If it is in the Hue app, open Settings > Voice Assistants > "
             + "Amazon Alexa there, tap Make Discoverable, and add it here right away."
    }
    readonly property string hint: {
        const key = keys[list.currentIndex] || ""
        if (key.startsWith("light:")) return "\u25C0 \u25B6 dims  \u00B7  OK turns it on or off"
        if (key === "purifier") return "\u25C0 \u25B6 picks  \u00B7  OK sets it"
        return "OK selects  \u00B7  Back returns"
    }

    // ---- keys ---------------------------------------------------------------------------
    function activate(key) {
        if (view === "find" && finder.error) { control.findLights(); return }
        if (!key) return
        if (key.startsWith("light:")) {
            const l = lightOf(key)
            if (l.error) control.open()
            else if (l.known) control.setLight(l.address, !l.on, l.percent)
        } else if (key.startsWith("found:")) {
            if (!finder.pairing) control.addLight(lightOf(key).address)
        } else if (key.startsWith("remove:")) {
            if (sure !== key) { sure = key; return }
            sure = ""
            if (key === "remove:purifier") control.removePurifier()
            else control.removeLight(lightOf(key).address)
            if (!lights.length && !purifier.added) show("main")
        } else if (key === "purifier") {
            if (purifier.error) control.open()
            else control.setPurifier(modes[modeCursor].id)
        } else if (key === "addLight") {
            show("find")
            control.findLights()
        } else if (key === "addPurifier") {
            if (!purifier.available) show("ids")
            else if (purifier.signIn === "code") askCode()
            else if (!purifier.signIn) askEmail()
        } else if (key === "newCode") {
            control.cancelSignIn()
            askEmail()
        } else if (key === "remove") {
            show("remove")
        }
    }
    function sideways(key, direction) {
        if (key === "purifier") {
            modeCursor = Math.max(0, Math.min(modes.length - 1, modeCursor + direction))
        } else if (key.startsWith("light:")) {
            const l = lightOf(key)
            if (!l.known) return
            if (!l.on) {                     // Right turns it on as it was, not brighter
                if (direction > 0) control.setLight(l.address, true, l.percent)
                return
            }
            const next = direction > 0 ? steps.find(p => p > l.percent) : steps.filter(p => p < l.percent).pop()
            if (next) control.setLight(l.address, true, next)
        }
    }
    function goBack() {
        if (view === "main") { close(); return }
        if (view === "find") control.stopFinding()
        show("main")
    }

    // ---- signing in to Philips ------------------------------------------------------------
    property string asking: ""               // what the keyboard is open for: "email" | "code"
    function askEmail() {
        asking = "email"
        keyboard.email = true
        keyboard.placeholder = "name@example.com"
        keyboard.openWith("", "Email address of your Philips account")
    }
    function askCode() {
        asking = "code"
        keyboard.email = false
        keyboard.placeholder = "Code"
        keyboard.openWith("", "Type the code that Philips emailed you")
    }
    readonly property string signIn: purifier.signIn || ""
    onSignInChanged: if (opened && signIn === "code" && !purifier.signInError) askCode()

    // What the purifier does is also where Left/Right start from
    readonly property string mode: purifier.mode || ""
    onModeChanged: {
        const index = modes.findIndex(m => m.id === mode)
        if (index >= 0) modeCursor = index
    }
    // A light that was just added: show it
    readonly property int lightCount: lights.length
    onLightCountChanged: if (view === "find") { show("main"); list.currentIndex = Math.max(0, lightCount - 1) }

    onAboutToShow: show("main")
    onOpened: {
        control.open()
        list.forceActiveFocus(Qt.TabFocusReason)
    }
    onAboutToHide: control.close()

    // ---- popup ----------------------------------------------------------------------------
    parent: Overlay.overlay
    width: Math.min(760 * s, parent ? parent.width - 32 : 760)
    x: parent ? parent.width - width - Math.min(64, (parent.width - width) / 2) : 0
    y: 100 * s
    padding: 28 * s
    modal: true
    focus: true
    closePolicy: Popup.CloseOnPressOutside

    Overlay.modal: Rectangle { color: "#8C07080A" }
    background: Rectangle { color: "#16181D"; radius: 18; border.color: "#2C2F37"; border.width: 1 }
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 140 } }
    exit:  Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 } }

    contentItem: Column {
        spacing: 16 * root.s

        Text {
            text: root.view === "find" ? "Add a light" : root.view === "remove" ? "Remove a device"
                : root.view === "ids" ? "Add the air purifier" : "Lights & air"
            color: Theme.textStrong
            font.pixelSize: 34 * root.s
            font.weight: Font.Bold
        }
        Text {
            width: parent.width
            visible: text.length > 0
            text: root.help
            wrapMode: Text.Wrap
            color: Theme.text
            font.pixelSize: 23 * root.s
            lineHeight: 1.2
        }

        ListView {
            id: list
            width: parent.width
            height: contentHeight
            interactive: false
            keyNavigationEnabled: true
            spacing: 6 * root.s
            model: root.keys
            onCurrentIndexChanged: root.sure = ""

            readonly property string key: root.keys[currentIndex] || ""
            Keys.onReturnPressed: root.activate(key)
            Keys.onEnterPressed:  root.activate(key)
            Keys.onLeftPressed:   root.sideways(key, -1)
            Keys.onRightPressed:  root.sideways(key, 1)
            Keys.onBackPressed:   root.goBack()
            Keys.onEscapePressed: root.goBack()

            delegate: Rectangle {
                id: row
                required property string modelData
                required property int index
                readonly property string key: modelData
                readonly property bool current: ListView.isCurrentItem && list.activeFocus
                readonly property bool isLight: key.startsWith("light:")
                readonly property var light: isLight ? root.lightOf(key) : ({})
                readonly property string problem: root.problem(key)
                readonly property bool showBar: isLight && !!light.known && !problem
                readonly property bool showModes: key === "purifier" && !problem && root.mode !== ""
                readonly property color ink: current ? Theme.bg : Theme.text
                readonly property color faintInk: current ? "#555555" : Theme.textDim

                width: list.width
                height: body.height + 34 * root.s
                radius: 12
                color: current ? Theme.textStrong : "transparent"

                MouseArea {
                    anchors.fill: parent
                    onClicked: { list.currentIndex = row.index; root.activate(row.key) }
                }

                Column {
                    id: body
                    x: 20 * root.s
                    width: parent.width - 2 * x
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8 * root.s

                    Item {
                        width: parent.width
                        height: 44 * root.s

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - side.width - 20 * root.s
                            text: root.label(row.key)
                            elide: Text.ElideRight
                            color: row.ink
                            font.pixelSize: 25 * root.s
                        }
                        Row {
                            id: side
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 16 * root.s

                            // Brightness
                            Rectangle {
                                visible: row.showBar
                                anchors.verticalCenter: parent.verticalCenter
                                width: 260 * root.s; height: 10 * root.s; radius: height / 2
                                color: row.current ? "#33000000" : "#33FFFFFF"
                                Rectangle {
                                    visible: !!row.light.on
                                    width: Math.max(parent.height, parent.width * (row.light.percent || 0) / 100)
                                    height: parent.height; radius: height / 2
                                    color: Theme.accent
                                    Behavior on width { NumberAnimation { duration: 120 } }
                                }
                            }
                            Item {
                                visible: noteText.text.length > 0
                                anchors.verticalCenter: parent.verticalCenter
                                width: row.showBar ? 64 * root.s : noteText.implicitWidth
                                height: noteText.implicitHeight
                                Text {
                                    id: noteText
                                    anchors.right: parent.right
                                    text: root.note(row.key)
                                    color: row.faintInk
                                    font.pixelSize: 23 * root.s
                                }
                            }

                            // Off / Sleep / Medium / Turbo. Underlined: what it does now. Filled: what OK would set.
                            Repeater {
                                model: row.showModes ? root.modes : []
                                Rectangle {
                                    id: chip
                                    required property var modelData
                                    required property int index
                                    readonly property bool isSet: root.mode === modelData.id
                                    readonly property bool isPicked: row.current && root.modeCursor === index
                                    width: chipText.implicitWidth + 36 * root.s
                                    height: 44 * root.s
                                    radius: height / 2
                                    color: isPicked ? Theme.bg : row.current ? "#1A000000" : "#1FFFFFFF"
                                    Text {
                                        id: chipText
                                        anchors.centerIn: parent
                                        text: chip.modelData.label
                                        color: chip.isPicked ? Theme.textStrong : row.ink
                                        font.pixelSize: 22 * root.s
                                        font.weight: chip.isSet ? Font.DemiBold : Font.Normal
                                    }
                                    Rectangle {
                                        visible: chip.isSet
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 5 * root.s
                                        width: chipText.implicitWidth; height: 3 * root.s
                                        color: Theme.accent
                                        // Fades until the purifier has confirmed
                                        SequentialAnimation on opacity {
                                            running: chip.isSet && !!root.purifier.busy
                                            loops: Animation.Infinite
                                            alwaysRunToEnd: true
                                            NumberAnimation { to: 0.25; duration: 450 }
                                            NumberAnimation { to: 1; duration: 450 }
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            list.currentIndex = row.index
                                            root.modeCursor = chip.index
                                            root.activate(row.key)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        visible: text.length > 0
                        text: row.problem
                        wrapMode: Text.Wrap
                        color: row.current ? "#A1260D" : "#FF8A80"
                        font.pixelSize: 21 * root.s
                    }
                }
            }
        }

        Text {
            text: root.view === "ids" || (root.view === "find" && !root.keys.length) ? "Back returns" : root.hint
            color: Theme.textFaint
            font.pixelSize: 19 * root.s
        }
    }

    OnScreenKeyboard {
        id: keyboard
        onAccepted: text => {
            if (!text) return
            if (root.asking === "email") root.control.sendCode(text)
            else root.control.signIn(text)
        }
        onClosed: list.forceActiveFocus(Qt.TabFocusReason)
    }
}
