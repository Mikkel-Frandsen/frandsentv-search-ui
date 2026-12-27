import QtQuick

// Check mark (watched episode, picked sort option).
// Drawn on a 24x24 grid and scaled to whatever size it is given.
Canvas {
    id: control
    property color color: "#FFFFFF"
    property real stroke: 2.5          // line width on the 24x24 grid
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
        ctx.lineJoin = "round"
        ctx.lineCap = "round"
        ctx.lineWidth = control.stroke

        ctx.beginPath()
        ctx.moveTo(5, 12.5)
        ctx.lineTo(10, 17.5)
        ctx.lineTo(19, 7)
        ctx.stroke()
        ctx.restore()
    }
}
