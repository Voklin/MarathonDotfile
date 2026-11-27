pragma ComponentBehavior: Bound
import QtQuick
import "../tokens"

Rectangle {
    id: root

    property var values: []
    property color lineColor: Tokens.signal
    property color alertColor: Tokens.alert
    property real alertThreshold: 0.85
    property int maxPoints: 30
    property int gridRows: 4
    property int gridCols: 6
    property bool showGrid: true
    property bool showDot: true

    readonly property real latestValue: (values && values.length > 0)
        ? Math.max(0.0, Math.min(1.0, Number(values[values.length - 1]) || 0.0))
        : 0.0
    readonly property color effectiveColor: latestValue >= alertThreshold ? alertColor : lineColor

    implicitWidth: 180
    implicitHeight: 56
    color: Tokens.background
    border.width: Tokens.borderWidth
    border.color: Tokens.borderSubtle
    radius: Tokens.cornerRadius
    clip: true

    onValuesChanged: graphCanvas.requestPaint()
    onLineColorChanged: graphCanvas.requestPaint()
    onVisibleChanged: if (visible) graphCanvas.requestPaint()
    onWidthChanged: graphCanvas.requestPaint()
    onHeightChanged: graphCanvas.requestPaint()

    Canvas {
        id: graphCanvas
        anchors.fill: parent
        anchors.margins: 1

        onAvailableChanged: if (available) requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            var w = width
            var h = height
            ctx.clearRect(0, 0, w, h)
            if (w <= 2 || h <= 2) return

            // Windows Task Manager style tactical grid
            if (root.showGrid) {
                ctx.strokeStyle = Qt.rgba(root.effectiveColor.r, root.effectiveColor.g, root.effectiveColor.b, 0.14)
                ctx.lineWidth = 1
                ctx.beginPath()
                for (var r = 1; r < root.gridRows; ++r) {
                    var gy = Math.round((h * r) / root.gridRows) + 0.5
                    ctx.moveTo(0, gy)
                    ctx.lineTo(w, gy)
                }
                for (var c = 1; c < root.gridCols; ++c) {
                    var gx = Math.round((w * c) / root.gridCols) + 0.5
                    ctx.moveTo(gx, 0)
                    ctx.lineTo(gx, h)
                }
                ctx.stroke()
            }

            var raw = root.values || []
            if (raw.length === 0) return

            var count = Math.min(root.maxPoints, raw.length)
            var startIdx = raw.length - count
            var padTop = 4
            var padBottom = 4
            var plotH = Math.max(4, h - padTop - padBottom)
            var pts = []

            if (count === 1) {
                var vSingle = Math.max(0.0, Math.min(1.0, Number(raw[startIdx]) || 0.0))
                var ySingle = padTop + plotH * (1.0 - vSingle)
                pts.push({ x: 0, y: ySingle })
                pts.push({ x: w, y: ySingle })
            } else {
                var step = w / Math.max(1, root.maxPoints - 1)
                var xOffset = w - (count - 1) * step
                for (var i = 0; i < count; ++i) {
                    var v = Math.max(0.0, Math.min(1.0, Number(raw[startIdx + i]) || 0.0))
                    var x = xOffset + i * step
                    var y = padTop + plotH * (1.0 - v)
                    pts.push({ x: x, y: y })
                }
            }

            // Translucent area fill under the line
            var grad = ctx.createLinearGradient(0, 0, 0, h)
            grad.addColorStop(0, Qt.rgba(root.effectiveColor.r, root.effectiveColor.g, root.effectiveColor.b, 0.34))
            grad.addColorStop(1, Qt.rgba(root.effectiveColor.r, root.effectiveColor.g, root.effectiveColor.b, 0.05))
            ctx.fillStyle = grad
            ctx.beginPath()
            ctx.moveTo(pts[0].x, h)
            for (var p = 0; p < pts.length; ++p) {
                ctx.lineTo(pts[p].x, pts[p].y)
            }
            ctx.lineTo(pts[pts.length - 1].x, h)
            ctx.closePath()
            ctx.fill()

            // Crisp telemetry line
            ctx.strokeStyle = root.effectiveColor
            ctx.lineWidth = 2
            ctx.lineJoin = "round"
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.moveTo(pts[0].x, pts[0].y)
            for (var k = 1; k < pts.length; ++k) {
                ctx.lineTo(pts[k].x, pts[k].y)
            }
            ctx.stroke()

            // Current value marker dot
            if (root.showDot && pts.length > 0) {
                var last = pts[pts.length - 1]
                ctx.fillStyle = root.effectiveColor
                ctx.beginPath()
                ctx.arc(Math.min(w - 3, last.x), last.y, 2.5, 0, Math.PI * 2)
                ctx.fill()
            }
        }
    }
}
