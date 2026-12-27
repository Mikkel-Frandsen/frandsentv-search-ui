
import QtQuick

// Bookmark icon for the watchlist, drawn like StarIcon / HeartIcon.
//   checked: false = outline bookmark with a "+"   (not in watchlist)
//   checked: true  = filled bookmark with a "✓"    (in watchlist)
Canvas {
    id: control

    property bool checked: false
    property color fillColor: "#f4a261"     // bookmark fill when checked
    property color strokeColor: "#f4a261"   // outline + "+" when not checked
    property color markColor: "#0F1014"     // the ✓ drawn on the filled bookmark
    property real strokeWidth: 1.5

    implicitWidth: 18
    implicitHeight: 18

    onCheckedChanged: requestPaint()
    onFillColorChanged: requestPaint()
    onStrokeColorChanged: requestPaint()
    onMarkColorChanged: requestPaint()
    onStrokeWidthChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);

        const s  = strokeWidth;
        const h  = height - 2 * s;
        const w  = Math.min(width - 2 * s, h * 0.78);   // bookmark is a bit narrower than tall
        const x0 = (width - w) / 2;
        const y0 = s;
        const r  = Math.min(w, h) * 0.14;               // rounded top corners
        const notch = h * 0.24;                         // depth of the V at the bottom

        // Bookmark outline: rounded top, V-notch bottom
        ctx.beginPath();
        ctx.moveTo(x0, y0 + r);
        ctx.quadraticCurveTo(x0, y0, x0 + r, y0);
        ctx.lineTo(x0 + w - r, y0);
        ctx.quadraticCurveTo(x0 + w, y0, x0 + w, y0 + r);
        ctx.lineTo(x0 + w, y0 + h);
        ctx.lineTo(x0 + w / 2, y0 + h - notch);
        ctx.lineTo(x0, y0 + h);
        ctx.closePath();

        ctx.lineJoin = "round";
        ctx.lineCap = "round";
        ctx.lineWidth = s;

        if (checked) {
            ctx.fillStyle = fillColor;
            ctx.fill();
            ctx.strokeStyle = fillColor;
            ctx.stroke();
        } else {
            ctx.strokeStyle = strokeColor;
            ctx.stroke();
        }

        // Mark inside, centred in the part above the notch
        const cx = x0 + w / 2;
        const cy = y0 + (h - notch) * 0.5;
        const m  = w * 0.24;                            // half-size of the mark
        ctx.beginPath();
        ctx.lineWidth = Math.max(1.2, s * 1.1);
        if (checked) {
            // ✓
            ctx.moveTo(cx - m, cy);
            ctx.lineTo(cx - m * 0.25, cy + m * 0.75);
            ctx.lineTo(cx + m, cy - m * 0.7);
            ctx.strokeStyle = markColor;
        } else {
            // +
            ctx.moveTo(cx - m, cy);
            ctx.lineTo(cx + m, cy);
            ctx.moveTo(cx, cy - m);
            ctx.lineTo(cx, cy + m);
            ctx.strokeStyle = strokeColor;
        }
        ctx.stroke();
    }
}

