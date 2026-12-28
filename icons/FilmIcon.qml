import QtQuick

// Strip of film: stands in for a missing poster.
// Drawn on a 24x24 grid and scaled to whatever size it is given.
Canvas {
    id: control
    property color color: "#FFFFFF"
    property real stroke: 1.5          // line width on the 24x24 grid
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
        ctx.roundedRect(3, 4, 18, 16, 2, 2)
        ctx.moveTo(7.5, 4);  ctx.lineTo(7.5, 20)
        ctx.moveTo(16.5, 4); ctx.lineTo(16.5, 20)
        ctx.moveTo(7.5, 12); ctx.lineTo(16.5, 12)
        for (const y of [8, 12, 16]) {
            ctx.moveTo(3, y);    ctx.lineTo(7.5, y)
            ctx.moveTo(16.5, y); ctx.lineTo(21, y)
        }
        ctx.stroke()
        ctx.restore()
    }
}
