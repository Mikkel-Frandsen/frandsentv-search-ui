import QtQuick

// Light bulb, our own drawing.
// Drawn on a 24x24 grid and scaled to whatever size it is given.
Canvas {
    id: control
    property color color: "#FFFFFF"
    property real stroke: 1.8          // line width on the 24x24 grid
    implicitWidth: 24
    implicitHeight: 24

    onColorChanged: requestPaint()
    onStrokeChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        const s = Math.min(width, height) / 24
        ctx.save()
        ctx.translate((width - 24 * s) / 2, (height - 24 * s) / 2)
        ctx.scale(s, s)
        ctx.strokeStyle = control.color
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        ctx.lineWidth = control.stroke

        // Glass: open at the bottom, running down into the neck
        ctx.beginPath()
        ctx.moveTo(9, 17)
        ctx.lineTo(8.8, 14.9)
        ctx.arc(12, 9.2, 6.4, 0.67 * Math.PI, 0.33 * Math.PI)
        ctx.lineTo(15, 17)
        ctx.closePath()
        ctx.stroke()
        // Socket
        ctx.beginPath()
        ctx.moveTo(10, 20.6)
        ctx.lineTo(14, 20.6)
        ctx.stroke()
        ctx.restore()
    }
}
