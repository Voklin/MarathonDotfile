.pragma library

function paintEmblemIcon(ctx, w, h, motif, sig, bg, mutedCol, textCol) {
    if (!ctx || w <= 2 || h <= 2) return
    ctx.reset()
    ctx.clearRect(0, 0, w, h)
    var cx = w * 0.5
    var cy = h * 0.5
    var r = Math.max(2, Math.min(w, h) * 0.44)

    ctx.strokeStyle = sig
    ctx.fillStyle = sig
    ctx.lineWidth = Math.max(1.4, w * 0.05)

    if (motif === "cruciform") {
        var arm = r * 0.36
        var span = r * 1.65
        ctx.fillRect(cx - arm * 0.5, cy - span * 0.5, arm, span)
        ctx.fillRect(cx - span * 0.5, cy - arm * 0.5, span, arm)
        ctx.fillStyle = bg
        var cut = arm * 1.35
        ctx.fillRect(cx - cut * 0.5, cy - cut * 0.5, cut, cut)
        ctx.fillStyle = sig
        var core = arm * 0.65
        ctx.fillRect(cx - core * 0.5, cy - core * 0.5, core, core)
    } else if (motif === "skull") {
        var u = r / 5.0
        ctx.strokeStyle = mutedCol
        ctx.lineWidth = Math.max(1, w * 0.035)
        ctx.beginPath()
        ctx.arc(cx, cy, r * 0.96, 0, Math.PI * 2)
        ctx.stroke()

        ctx.fillStyle = textCol
        ctx.fillRect(cx - 3.2 * u, cy - 3.0 * u, 6.4 * u, 3.8 * u)
        ctx.fillRect(cx - 2.4 * u, cy - 3.8 * u, 4.8 * u, 0.9 * u)
        ctx.fillRect(cx - 2.0 * u, cy + 0.8 * u, 4.0 * u, 2.2 * u)
        ctx.strokeStyle = bg
        ctx.lineWidth = Math.max(1.4, u * 0.72)
        var ex = 1.45 * u
        var ey = -0.95 * u
        var es = 0.78 * u
        ctx.beginPath()
        ctx.moveTo(cx - ex - es, cy + ey - es); ctx.lineTo(cx - ex + es, cy + ey + es)
        ctx.moveTo(cx - ex + es, cy + ey - es); ctx.lineTo(cx - ex - es, cy + ey + es)
        ctx.moveTo(cx + ex - es, cy + ey - es); ctx.lineTo(cx + ex + es, cy + ey + es)
        ctx.moveTo(cx + ex + es, cy + ey - es); ctx.lineTo(cx + ex - es, cy + ey + es)
        ctx.stroke()
        ctx.fillStyle = sig
        for (var t = -1; t <= 1; ++t) {
            ctx.fillRect(cx + t * 1.15 * u - 0.32 * u, cy + 1.8 * u, 0.64 * u, 1.15 * u)
        }
    } else if (motif === "frequency") {
        ctx.lineWidth = Math.max(1.4, w * 0.06)
        ctx.strokeStyle = sig
        ctx.strokeRect(cx - r * 0.78, cy - r * 0.78, r * 1.56, r * 1.56)
        ctx.strokeStyle = textCol
        ctx.strokeRect(cx - r * 0.48, cy - r * 0.48, r * 0.96, r * 0.96)
        ctx.fillStyle = sig
        ctx.fillRect(cx - r * 0.2, cy - r * 0.2, r * 0.4, r * 0.4)
        ctx.fillStyle = bg
        ctx.fillRect(cx - r * 0.85, cy - r * 0.14, r * 0.35, r * 0.28)
        ctx.fillRect(cx + r * 0.50, cy - r * 0.14, r * 0.35, r * 0.28)
    } else if (motif === "barcode") {
        var bars = [
            { x: -0.78, w: 0.18, h: 1.50, accent: false },
            { x: -0.46, w: 0.10, h: 1.50, accent: true },
            { x: -0.22, w: 0.26, h: 1.50, accent: false },
            { x: 0.18, w: 0.14, h: 1.10, accent: true },
            { x: 0.46, w: 0.28, h: 1.50, accent: false }
        ]
        for (var bi = 0; bi < bars.length; ++bi) {
            var b = bars[bi]
            ctx.fillStyle = b.accent ? sig : textCol
            ctx.fillRect(cx + b.x * r, cy - (b.h * 0.5) * r, b.w * r, b.h * r)
        }
    } else if (motif === "radar") {
        ctx.strokeStyle = mutedCol
        ctx.lineWidth = Math.max(1.0, w * 0.04)
        ctx.beginPath()
        ctx.arc(cx, cy, r * 0.84, 0, Math.PI * 2)
        ctx.stroke()
        ctx.strokeStyle = sig
        ctx.lineWidth = Math.max(1.5, w * 0.06)
        ctx.beginPath()
        ctx.arc(cx, cy, r * 0.52, -Math.PI * 0.75, Math.PI * 0.25)
        ctx.stroke()
        ctx.strokeStyle = textCol
        ctx.lineWidth = Math.max(1.0, w * 0.035)
        ctx.beginPath()
        ctx.moveTo(cx - r * 0.92, cy); ctx.lineTo(cx + r * 0.92, cy)
        ctx.moveTo(cx, cy - r * 0.92); ctx.lineTo(cx, cy + r * 0.92)
        ctx.stroke()
        ctx.fillStyle = sig
        ctx.fillRect(cx - r * 0.16, cy - r * 0.16, r * 0.32, r * 0.32)
    } else {
        var d = r * 0.84
        var inner = r * 0.22
        ctx.fillStyle = sig
        var dirs = [[0, -1], [1, 0], [0, 1], [-1, 0]]
        for (var di = 0; di < 4; ++di) {
            var dx = dirs[di][0]
            var dy = dirs[di][1]
            var px = -dy
            var py = dx
            ctx.beginPath()
            ctx.moveTo(cx + dx * inner, cy + dy * inner)
            ctx.lineTo(cx + dx * d + px * d * 0.42, cy + dy * d + py * d * 0.42)
            ctx.lineTo(cx + dx * (d * 0.68), cy + dy * (d * 0.68))
            ctx.lineTo(cx + dx * d - px * d * 0.42, cy + dy * d - py * d * 0.42)
            ctx.closePath()
            ctx.fill()
        }
        ctx.fillStyle = textCol
        ctx.fillRect(cx - r * 0.14, cy - r * 0.14, r * 0.28, r * 0.28)
    }
}

function paintNameplateBanner(ctx, w, h, motif, sigCol, sigSoft, sigMid, lineSub, lineStrong) {
    if (!ctx || w <= 2 || h <= 2) return
    ctx.reset()
    ctx.clearRect(0, 0, w, h)

    var grad = ctx.createLinearGradient(w * 0.25, 0, w, 0)
    grad.addColorStop(0.0, "rgba(0,0,0,0)")
    grad.addColorStop(0.65, "rgba(0,0,0,0)")
    grad.addColorStop(1.0, sigSoft)
    ctx.fillStyle = grad
    ctx.fillRect(0, 0, w, h)

    var rx = w - 18
    if (motif === "cruciform") {
        ctx.fillStyle = sigMid
        ctx.fillRect(w * 0.68, 0, w * 0.32, 3)
        ctx.strokeStyle = lineStrong
        ctx.lineWidth = 1
        ctx.beginPath()
        ctx.moveTo(w - 58, 0); ctx.lineTo(w - 58, h)
        ctx.moveTo(w - 96, h * 0.5); ctx.lineTo(w - 14, h * 0.5)
        ctx.stroke()
        ctx.fillStyle = sigSoft
        ctx.fillRect(w - 42, h * 0.5 - 10, 20, 20)
        ctx.fillStyle = sigMid
        ctx.fillRect(w - 35, h * 0.5 - 3, 6, 6)
    } else if (motif === "skull") {
        ctx.fillStyle = lineSub
        for (var sy = 6; sy < h; sy += 6) {
            ctx.fillRect(w * 0.58, sy, w * 0.42, 1)
        }
        ctx.fillStyle = sigMid
        ctx.fillRect(w - 28, 12, 12, 3)
        ctx.fillRect(w - 28, h - 15, 12, 3)
        ctx.fillStyle = sigSoft
        ctx.fillRect(w - 58, 14, 22, h - 28)
    } else if (motif === "frequency") {
        ctx.strokeStyle = sigMid
        ctx.lineWidth = 1.4
        ctx.beginPath()
        var startX = Math.max(w * 0.56, 175)
        var midY = h * 0.54
        for (var fx = startX; fx < rx; fx += 8) {
            var amp = ((Math.round(fx / 8) % 2 === 0) ? 1 : -1) * Math.min(18, 4 + (fx - startX) * 0.14)
            if (fx === startX) ctx.moveTo(fx, midY)
            else ctx.lineTo(fx, midY + amp)
        }
        ctx.stroke()
    } else if (motif === "barcode") {
        var widths = [3, 6, 2, 8, 3, 2, 5, 10, 3, 4, 2, 7]
        var bx = rx
        for (var wi = 0; wi < widths.length && bx > w * 0.56; ++wi) {
            var bw = widths[wi]
            bx -= (bw + 4)
            ctx.fillStyle = (wi % 3 === 0) ? sigMid : lineStrong
            ctx.fillRect(bx, 10, bw, h - 20)
        }
    } else if (motif === "radar") {
        ctx.strokeStyle = sigMid
        ctx.lineWidth = 1.2
        for (var rr = 18; rr <= 68; rr += 16) {
            ctx.beginPath()
            ctx.arc(w - 22, h * 0.5, rr, Math.PI * 0.65, Math.PI * 1.35)
            ctx.stroke()
        }
        ctx.strokeStyle = lineSub
        ctx.beginPath()
        ctx.moveTo(w * 0.55, h * 0.5); ctx.lineTo(w, h * 0.5)
        ctx.stroke()
    } else {
        ctx.fillStyle = sigSoft
        for (var ci = 0; ci < 5; ++ci) {
            var cx0 = w - 26 - ci * 18
            ctx.fillRect(cx0, 0, 8, h * 0.35)
            ctx.fillRect(cx0 - 6, h * 0.65, 8, h * 0.35)
        }
    }
}
