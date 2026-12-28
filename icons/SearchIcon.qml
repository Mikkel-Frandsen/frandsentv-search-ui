import QtQuick

// Magnifying glass, our own drawing.
// Drawn on a 24x24 grid and scaled to whatever size it is given.
Canvas {
    id: control
    property color color: "#FFFFFF"
    property real stroke: 2.2          // line width on the 24x24 grid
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
        ctx.lineWidth = control.stroke

        ctx.beginPath()
        ctx.arc(10.5, 10.5, 6.5, 0, 2 * Math.PI)
        ctx.stroke()
        ctx.beginPath()
        ctx.moveTo(15.5, 15.5)
        ctx.lineTo(20.5, 20.5)
        ctx.stroke()
        ctx.restore()
    }
}
