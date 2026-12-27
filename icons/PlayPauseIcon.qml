import QtQuick

// Play triangle when paused, two rounded bars when playing.
// Drawn on a 24x24 grid and scaled to whatever size it is given.
Canvas {
    id: control
    property color color: "#FFFFFF"
    property bool paused: false       // true = show the play triangle
    implicitWidth: 24
    implicitHeight: 24

    onColorChanged: requestPaint()
    onPausedChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        const s = Math.min(width, height) / 24
        ctx.save()
        ctx.translate((width - 24 * s) / 2, (height - 24 * s) / 2)
        ctx.scale(s, s)
        ctx.fillStyle = control.color
        ctx.strokeStyle = control.color
        ctx.lineJoin = "round"
        ctx.lineCap = "round"
        ctx.lineWidth = 2

        if (paused) {
            ctx.beginPath()
            ctx.moveTo(8, 5)
            ctx.lineTo(19, 12)
            ctx.lineTo(8, 19)
            ctx.closePath()
            ctx.fill()
            ctx.stroke()
        } else {
            ctx.lineWidth = 4
            ctx.beginPath()
            ctx.moveTo(8.5, 6); ctx.lineTo(8.5, 18)
            ctx.moveTo(15.5, 6); ctx.lineTo(15.5, 18)
            ctx.stroke()
        }
        ctx.restore()
    }
}
