import QtQuick

// "Skip forward" icon: a filled triangle with a bar after it.
// Drawn on a 24x24 grid and scaled to whatever size it is given.
Canvas {
    id: control
    property color color: "#0F1014"
    property bool bar: true
    implicitWidth: 24
    implicitHeight: 24

    onColorChanged: requestPaint()
    onBarChanged: requestPaint()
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

        ctx.beginPath()
        ctx.moveTo(6, 5)
        ctx.lineTo(16, 12)
        ctx.lineTo(6, 19)
        ctx.closePath()
        ctx.fill()
        ctx.stroke()

        if (bar) {
            ctx.beginPath()
            ctx.moveTo(19, 5.5)
            ctx.lineTo(19, 18.5)
            ctx.stroke()
        }
        ctx.restore()
    }
}
