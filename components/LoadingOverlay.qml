import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import "Theme.js" as Theme

// Full-screen "Loading…" shown between pressing Play and the stream arriving.
// It is modal and swallows every key and click, except Back/Esc, which cancels.
// Main.qml decides what a cancel means (it discards the stream when it arrives).
//
// Look (sketch A): the title's backdrop, blurred and dimmed, fills the screen;
// the title sits bottom-left like on the details page, with a thin accent bar
// sliding underneath while we wait.
//
// Cheap on purpose for the TV box: the backdrop is decoded small (384 px wide),
// blurred once at that size with MultiEffect, and the soft result is stretched
// to the screen. A blurred picture has no detail left to lose, so stretching
// it looks smooth, and the blur pass runs on ~70k pixels instead of 2M. It is
// only redone when the picture changes. The only thing that animates while
// waiting is one bar's x.
Popup {
    id: root

    property string title: ""
    property string art: ""                 // backdrop URL ("" = plain background)
    property int timeoutMs: 30000           // after this, say so instead of spinning forever
    property int slowMs: 10000              // after this, admit it's taking a while

    signal cancelled()

    // item: the movie/show being played (optional), used for the backdrop
    function start(name, item) {
        title = name || (item && item.title) || ""
        // Same URLs the home cards use, so the file is already downloaded (no wait, no extra request)
        art = item ? (Theme.img(Theme.backdropOf(item), "w780") || Theme.img(item.poster, "w342")) : ""
        timedOut = false
        noStreams = false
        slow = false
        waiting = true
        open()
        timer.restart()
        slowTimer.restart()
    }
    function finish() {                     // stream arrived: close without "cancelled"
        waiting = false                     // let go of focus right now, the player takes it next
        timer.stop()
        slowTimer.stop()
        close()
    }

    // The core answered, but there is nothing to play. Stays up (stops the
    // spinner, says so) until Back closes it, like the timeout.
    function fail() {
        console.log("FAILED OVERLAY")
        noStreams = true
        timer.stop()
        slowTimer.stop()
    }

    property bool timedOut: false
    property bool noStreams: false
    readonly property bool stopped: timedOut || noStreams   // given up: no bar, "Back to go back"
    property bool slow: false
    property bool waiting: false            // between start() and finish()/cancel; guards the focus grab

    parent: Overlay.overlay
    x: 0; y: 0
    width: parent ? parent.width : 0
    height: parent ? parent.height : 0
    modal: true
    focus: true
    padding: 0
    closePolicy: Popup.NoAutoClose          // only Back/Esc (below) or finish() close it

    onOpened: content.forceActiveFocus()
    onClosed: { waiting = false; timer.stop(); slowTimer.stop() }

    Timer {
        id: timer
        interval: root.timeoutMs
        onTriggered: root.timedOut = true
    }
    Timer {
        id: slowTimer
        interval: root.slowMs
        onTriggered: root.slow = true
    }

    // Our own background covers everything; skip the default dimmer underneath
    Overlay.modal: Item {}

    // Fade in only. No exit transition on purpose: the popup must be gone (and
    // its focus released) the moment finish() returns, or it fights the player
    // for the remote while it fades.
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic } }

    background: Rectangle {
        color: Theme.bg

        // Blurred backdrop, built at low resolution (never drawn directly)
        Item {
            id: small
            width: 384; height: 216
            visible: false
            layer.enabled: true              // the blurred result, as one small texture

            Image {
                id: artImage
                anchors.fill: parent
                source: root.art
                sourceSize.width: 384
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false               // only feeds the blur
            }
            MultiEffect {
                anchors.fill: parent
                source: artImage
                autoPaddingEnabled: false    // stay 384x216; edges are cropped below
                blurEnabled: true
                blur: 1.0
                blurMax: 40
                saturation: 0.15             // a little richer, it gets dimmed a lot
            }
        }
        // ...stretched to the screen. Scaled up 15% so the blur's soft edges fall off-screen.
        ShaderEffectSource {
            anchors.centerIn: parent
            width: parent.width * 1.15
            height: parent.height * 1.15
            sourceItem: small
            smooth: true
            opacity: artImage.status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 300 } }
        }

        // Scrim: darkest bottom-left where the text is
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0;  color: "#E60F1014" }
                GradientStop { position: 0.45; color: "#990F1014" }
                GradientStop { position: 1.0;  color: "#260F1014" }
            }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.45; color: "#000F1014" }
                GradientStop { position: 1.0;  color: Theme.bg }
            }
        }
    }

    contentItem: Item {
        id: content
        focus: true

        // The details popup finishes closing after this opens and hands focus back
        // to its card; take it back so Back keeps working while we wait.
        onActiveFocusChanged: if (!activeFocus && root.waiting) Qt.callLater(() => { if (root.waiting) content.forceActiveFocus() })

        // Back/Esc cancels; every other key stops here so nothing reaches the page
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Back || event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace) {
                root.waiting = false
                root.close()
                root.cancelled()
            }
            event.accepted = true
        }

        // Same left margin as the details page
        readonly property int margin: Math.round(width * 0.05)

        Column {
            anchors.left: parent.left
            anchors.leftMargin: content.margin
            anchors.right: parent.right
            anchors.rightMargin: content.margin
            anchors.bottom: hint.top
            anchors.bottomMargin: Math.round(content.height * 0.08)
            spacing: 14

            // Small accent label: what's happening
            Text {
                text: root.noStreams ? "NO STREAMS FOUND" : root.timedOut ? "NOT RESPONDING" : "STARTING"
                color: root.stopped ? "#E5484D" : Theme.accent
                font.pixelSize: 15
                font.bold: true
                font.letterSpacing: 2
            }

            Text {
                width: parent.width * 0.7
                text: root.title || "Loading"
                color: Theme.textStrong
                font.pixelSize: 56
                font.bold: true
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }

            // Indeterminate progress: a short accent segment sliding along a faint track
            Item {
                width: Math.min(420, parent.width * 0.4)
                height: 4
                visible: !root.stopped

                Rectangle { anchors.fill: parent; radius: 2; color: "#26FFFFFF" }
                Item {
                    id: track
                    anchors.fill: parent
                    clip: true
                    Rectangle {
                        id: seg
                        width: track.width * 0.3
                        height: track.height
                        radius: 2
                        color: Theme.accent
                        NumberAnimation on x {
                            from: -seg.width; to: track.width
                            duration: 1300
                            easing.type: Easing.InOutQuad
                            loops: Animation.Infinite
                            running: root.visible && !root.stopped
                        }
                    }
                }
            }

            Text {
                width: parent.width * 0.6
                text: root.noStreams ? "There's nothing to play for this title right now. Try again later."
                    : root.timedOut ? "No answer after " + Math.round(root.timeoutMs / 1000) + " seconds. The core may be busy or offline."
                        : root.slow ? "Still looking for a stream…"
                            : "Finding a stream…"
                color: Theme.textDim
                font.pixelSize: 20
                wrapMode: Text.WordWrap
            }
        }

        // "[Back] to cancel" key hint, bottom-left
        Row {
            id: hint
            anchors.left: parent.left
            anchors.leftMargin: content.margin
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(content.height * 0.07)
            spacing: 10

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: backKey.implicitWidth + 20; height: 30; radius: 15
                color: root.stopped ? Theme.textStrong : Theme.surfaceHi
                Text {
                    id: backKey
                    anchors.centerIn: parent
                    text: "Back"
                    color: root.stopped ? Theme.bg : Theme.text
                    font.pixelSize: 14
                    font.bold: true
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.stopped ? "to go back" : "to cancel"
                color: Theme.textFaint
                font.pixelSize: 16
            }
        }
    }
}
