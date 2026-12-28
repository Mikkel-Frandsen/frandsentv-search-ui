import QtQuick

// Stand-in for roomControl (room/RoomControl.h): one light and a purifier that take a moment to
// answer. Any email and code sign in, except the code 0.
QtObject {
    id: stub
    property var lights: [{ address: "AA", name: "Hue strip", known: false, on: true, percent: 60, busy: false, error: "" }]
    property var finder: ({ searching: false, pairing: "", error: "", found: [] })
    property var purifier: ({ available: true, added: false, name: "", mode: "", busy: false, error: "",
                              signIn: "", signInError: "", idsFile: "~/.config/frandsentv-room/philips-ids" })
    property var calls: []                  // what the panel asked for, for the tests

    function light(address, changes) { lights = lights.map(l => l.address === address ? Object.assign({}, l, changes) : l) }
    function find(changes) { finder = Object.assign({}, finder, changes) }
    function air(changes) { purifier = Object.assign({}, purifier, changes) }
    function asked(...call) { calls = calls.concat([call.join(" ")]) }

    // Runs `then` after a moment
    property Component timer: Component { Timer { property var then; running: true; onTriggered: { then(); destroy() } } }
    function later(ms, then) { timer.createObject(stub, { interval: ms, then: then }) }

    function open() {
        asked("open")
        for (const l of lights) light(l.address, { busy: true, error: "" })
        later(600, () => { for (const l of lights) light(l.address, { busy: false, known: true }) })
        if (purifier.added) { air({ error: "" }); later(900, () => air({ mode: purifier.mode || "off" })) }
    }
    function close() { asked("close"); stopFinding() }
    function setLight(address, on, percent) {
        asked("setLight", address, on, percent)
        light(address, { on: on, percent: percent })
    }
    function findLights() {
        asked("findLights")
        find({ searching: true, error: "", found: [] })
        later(700, () => { if (finder.searching && !lights.some(l => l.address === "BB")) find({ found: [{ address: "BB", name: "Hue bulb" }] }) })
    }
    function stopFinding() { find({ searching: false }) }
    function addLight(address) {
        asked("addLight", address)
        find({ searching: false, pairing: address })
        later(700, () => {
            find({ pairing: "", found: [] })
            lights = lights.concat([{ address: address, name: "Hue bulb", known: true, on: false, percent: 100, busy: false, error: "" }])
        })
    }
    function removeLight(address) { asked("removeLight", address); lights = lights.filter(l => l.address !== address) }

    function setPurifier(mode) {
        asked("setPurifier", mode)
        air({ mode: mode, busy: true, error: "" })
        later(1500, () => air({ busy: false }))
    }
    function sendCode(email) {
        asked("sendCode", email)
        air({ signIn: "sending", signInError: "" })
        later(500, () => air({ signIn: "code" }))
    }
    function signIn(code) {
        asked("signIn", code)
        air({ signIn: "checking", signInError: "" })
        later(500, () => code === "0" ? air({ signIn: "code", signInError: "Philips' cloud failed while checking the code. (Invalid code)" })
                                      : air({ signIn: "", added: true, name: "Bedroom air", mode: "off" }))
    }
    function cancelSignIn() { asked("cancelSignIn"); air({ signIn: "", signInError: "" }) }
    function removePurifier() { asked("removePurifier"); air({ added: false, name: "", mode: "" }) }
}
