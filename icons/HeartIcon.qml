import QtQuick

Canvas {
    id: control

    property bool filled: false
    property color fillColor: "#e63946"
    property color strokeColor: "#e63946"
    property real strokeWidth: 2

    implicitWidth: 24
    implicitHeight: 24

    onFilledChanged: requestPaint()
    onFillColorChanged: requestPaint()
    onStrokeColorChanged: requestPaint()
    onStrokeWidthChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);

        const pad = strokeWidth;
        const availW = width - pad * 2;
        const availH = height - pad * 2;
        const scale = Math.min(availW / 32, availH / 29);

        const cx = width / 2;
        // Offset slightly upward because y ranges from -17 (tip) to +12 (lobes)
        const cy = height / 2 - 2.5 * scale;
        const steps = 180;

        ctx.beginPath();
        for (let i = 0; i <= steps; i++) {
            const t = (i / steps) * Math.PI * 2;
            const x = 16 * Math.pow(Math.sin(t), 3);
            const y = -(
                13 * Math.cos(t) -
                5 * Math.cos(2 * t) -
                2 * Math.cos(3 * t) -
                Math.cos(4 * t)
            );

            const px = cx + x * scale;
            const py = cy + y * scale;

            if (i === 0) {
                ctx.moveTo(px, py);
            } else {
                ctx.lineTo(px, py);
            }
        }
        ctx.closePath();

        if (filled) {
            ctx.fillStyle = fillColor;
            ctx.fill();
        }

        ctx.lineWidth = strokeWidth;
        ctx.strokeStyle = filled ? fillColor : strokeColor;
        ctx.lineJoin = "round";
        ctx.stroke();
    }
}
