import QtQuick

Canvas {
    id: control

    property bool filled: true
    property color fillColor: "#f4a261"
    property color strokeColor: "#f4a261"
    property real strokeWidth: 1.5
    property int points: 5
    property real innerRatio: 0.382

    implicitWidth: 18
    implicitHeight: 18

    onFilledChanged: requestPaint()
    onFillColorChanged: requestPaint()
    onStrokeColorChanged: requestPaint()
    onStrokeWidthChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);

        const outerR = Math.min(width, height) / 2 - strokeWidth;
        const innerR = outerR * innerRatio;
        const cx = width / 2;
        const cy = height / 2 + outerR * 0.05; // Optical vertical centering
        const totalVertices = points * 2;

        ctx.beginPath();
        for (let i = 0; i < totalVertices; i++) {
            const radius = (i % 2 === 0) ? outerR : innerR;
            const angle = (i * Math.PI / points) - Math.PI / 2;
            const px = cx + Math.cos(angle) * radius;
            const py = cy + Math.sin(angle) * radius;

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
