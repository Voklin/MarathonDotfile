.pragma library

function luaQuote(val) {
    return "\"" + String(val === undefined || val === null ? "" : val)
        .replace(/\\/g, "\\\\")
        .replace(/"/g, "\\\"")
        .replace(/\r?\n/g, " ") + "\""
}

function luaKey(key) {
    var k = String(key)
    return /^[A-Za-z_][A-Za-z0-9_]*$/.test(k) ? k : ("[" + luaQuote(k) + "]")
}

function luaValue(val) {
    if (typeof val === "boolean") return val ? "true" : "false"
    if (typeof val === "number") return isFinite(val) ? String(val) : "0"
    if (val && typeof val === "object" && !Array.isArray(val)) return luaTable(val)
    return luaQuote(val)
}

function luaTable(obj) {
    var keys = Object.keys(obj || {})
    var parts = []
    for (var i = 0; i < keys.length; ++i) {
        var k = keys[i]
        if (obj[k] === undefined) continue
        parts.push(luaKey(k) + " = " + luaValue(obj[k]))
    }
    return "{ " + parts.join(", ") + " }"
}

function configEvalLua(opts) {
    return "hl.config(" + luaTable(opts) + ")"
}

function dispatchExpr(usingLua, action, arg) {
    var d = String(action || "").trim()
    var a = arg === undefined || arg === null ? "" : String(arg).trim()

    if (!usingLua) {
        if (d === "fullscreen") return "fullscreen " + (a !== "" ? a : "0")
        if (d === "dpms") return "dpms " + (a !== "" ? a : "toggle")
        return a !== "" ? (d + " " + a) : d
    }

    if (d === "exec") return "hl.dsp.exec_cmd(" + luaQuote(a) + ")"
    if (d === "global") return "hl.dsp.global(" + luaQuote(a) + ")"
    if (d === "workspace") return "hl.dsp.focus({ workspace = " + luaQuote(a) + " })"
    if (d === "movetoworkspace") return "hl.dsp.window.move({ workspace = " + luaQuote(a) + " })"
    if (d === "focuswindow") return "hl.dsp.focus({ window = " + luaQuote(a) + " })"
    if (d === "bringactivetotop") return "hl.dsp.window.bring_to_top()"
    if (d === "submap") return "hl.dsp.submap(" + luaQuote(a !== "" ? a : "reset") + ")"
    if (d === "togglefloating") {
        if (a !== "") return "hl.dsp.window.float({ action = \"toggle\", window = " + luaQuote(a) + " })"
        return "hl.dsp.window.float({ action = \"toggle\" })"
    }
    if (d === "fullscreen") {
        var mode = (a === "1" || a.indexOf("maximize") !== -1) ? "maximized" : "fullscreen"
        return "hl.dsp.window.fullscreen({ mode = " + luaQuote(mode) + ", action = \"toggle\" })"
    }
    if (d === "killactive" || d === "closewindow") {
        if (a !== "") return "hl.dsp.window.close({ window = " + luaQuote(a) + " })"
        return "hl.dsp.window.close()"
    }
    if (d === "exit") return "hl.dsp.exit()"
    if (d === "dpms") return "hl.dsp.dpms({ action = " + luaQuote(a !== "" ? a : "toggle") + " })"
    if (d === "togglesplit") return "hl.dsp.layout(\"togglesplit\")"
    if (d === "pseudo") return "hl.dsp.window.pseudo()"
    if (d === "pin") return "hl.dsp.window.pin()"
    if (d === "centerwindow") return "hl.dsp.window.center()"
    return "hl.dsp.no_op()"
}

function customKeybindLine(kb) {
    if (!kb) return ""
    var modsRaw = kb.mods === undefined || kb.mods === null ? "SUPER" : String(kb.mods).trim()
    var keyStr = String(kb.key || "").trim()
    var chordStr = modsRaw !== ""
        ? (modsRaw.split(/[\s+]+/).join(" + ") + (keyStr !== "" ? (" + " + keyStr) : ""))
        : keyStr
    var expr = dispatchExpr(true, kb.dispatcher, kb.arg)
    return "hl.bind(" + luaQuote(chordStr) + ", " + expr + ")"
}

function animationConfigLines(enabled, style, speed) {
    var st = String(style || "tactical")
    var spdNum = Number(speed || 1.0)
    if (!isFinite(spdNum) || spdNum <= 0) spdNum = 1.0
    var ds = Math.max(0.5, Math.min(10.0, Number((2.0 / Math.max(0.25, spdNum)).toFixed(1))))
    var bez = "marathonSnap"
    var lines = []
    if (!enabled) {
        lines.push("-- Compositor animations disabled via Settings Hub")
        return lines
    }
    if (st === "snappy") {
        bez = "marathonOverdrive"
        lines.push("hl.curve(\"marathonOverdrive\", { type = \"bezier\", points = { { 0.05, 0.9 }, { 0.1, 1.0 } } })")
    } else if (st === "linear") {
        bez = "marathonLinear"
        lines.push("hl.curve(\"marathonLinear\", { type = \"bezier\", points = { { 0.0, 0.0 }, { 1.0, 1.0 } } })")
    } else {
        bez = "marathonSnap"
        lines.push("hl.curve(\"marathonSnap\", { type = \"bezier\", points = { { 0.2, 0.0 }, { 0.0, 1.0 } } })")
    }
    lines.push("hl.animation({ leaf = \"windows\", enabled = true, speed = " + ds + ", bezier = " + luaQuote(bez) + ", style = \"slide\" })")
    lines.push("hl.animation({ leaf = \"windowsOut\", enabled = true, speed = " + ds + ", bezier = " + luaQuote(bez) + ", style = \"popin 92%\" })")
    lines.push("hl.animation({ leaf = \"border\", enabled = true, speed = " + ds + ", bezier = \"marathonLinear\" })")
    lines.push("hl.animation({ leaf = \"fade\", enabled = true, speed = " + ds + ", bezier = " + luaQuote(bez) + " })")
    lines.push("hl.animation({ leaf = \"workspaces\", enabled = true, speed = " + ds + ", bezier = " + luaQuote(bez) + ", style = \"slide\" })")
    lines.push("hl.animation({ leaf = \"layers\", enabled = true, speed = " + ds + ", bezier = " + luaQuote(bez) + ", style = \"fade\" })")
    return lines
}
