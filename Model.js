.pragma library

// Pure calculator logic for Girl Math, kept apart from the QML so it can be
// tested with node. compute() returns rows the panel formats and translates:
//   { her: [row], real: [row], quip: { key, args: [value] } }
// where a row is { label, kind, value } and kind is one of
// money, time, minutes, days, percent, daylist, day.

var MAX_INPUT = 32
var MAX_AMOUNT = 1e12
var FRIDAY = 5 // Qt's dayName(): 0 = Sunday … 6 = Saturday

var MODES = [
  { id: "time",     icon: "󰅐", fields: [{ kind: "time", initial: "16:00" }] },
  { id: "ready",    icon: "󱎵", fields: [{ kind: "number", initial: "5", max: 1440 }] },
  { id: "price",    icon: "󰏿", fields: [{ kind: "amount", initial: "1000" }] },
  { id: "bogo",     icon: "󰓻", fields: [{ kind: "amount", initial: "400" }] },
  { id: "sale",     icon: "󰏰", fields: [{ kind: "amount", initial: "2000" }, { kind: "number", initial: "30", max: 100 }] },
  { id: "giftcard", icon: "󰊡", fields: [{ kind: "amount", initial: "500" }] },
  { id: "refund",   icon: "󰪜", fields: [{ kind: "amount", initial: "800" }] },
  { id: "weekend",  icon: "󰂒", fields: [{ kind: "number", initial: "3", max: 14 }] }
]

function modeAt(index) {
  var i = Math.max(0, Math.min(MODES.length - 1, Math.floor(Number(index) || 0)))
  return MODES[i]
}

function modeById(id) {
  for (var i = 0; i < MODES.length; i++) if (MODES[i].id === id) return MODES[i]
  return null
}

function initialInputs() {
  var out = {}
  for (var i = 0; i < MODES.length; i++) {
    out[MODES[i].id] = MODES[i].fields.map(function(f) { return f.initial })
  }
  return out
}

function clean(raw) {
  return String(raw === undefined || raw === null ? "" : raw).replace(/\s+/g, "").slice(0, MAX_INPUT)
}

// Accepts 1299, 1299.5, 1299,50, 1.299,50, 1,299.50 and 1 299. Returns NaN
// for anything else, and for negative or absurd amounts.
function parseAmount(raw) {
  var s = clean(raw)
  if (!/^\d[\d.,]*$/.test(s)) return NaN
  var lastDot = s.lastIndexOf("."), lastComma = s.lastIndexOf(",")
  var dec = -1
  if (lastDot >= 0 && lastComma >= 0) dec = Math.max(lastDot, lastComma)
  else {
    var sep = Math.max(lastDot, lastComma)
    var count = s.split(s.charAt(sep)).length - 1
    // A single separator with 1–2 digits after it is a decimal point; 3
    // digits after it (1.299) or several separators are thousands.
    if (sep >= 0 && count === 1 && s.length - sep - 1 <= 2) dec = sep
  }
  var intPart = (dec >= 0 ? s.slice(0, dec) : s).replace(/[.,]/g, "")
  var fracPart = dec >= 0 ? s.slice(dec + 1) : ""
  if (/[.,]/.test(fracPart)) return NaN
  var n = Number(intPart + (fracPart ? "." + fracPart : ""))
  if (!isFinite(n) || n < 0 || n > MAX_AMOUNT) return NaN
  return n
}

function parseWhole(raw, max) {
  var s = clean(raw)
  if (!/^\d{1,6}$/.test(s)) return NaN
  var n = Number(s)
  return n > max ? NaN : n
}

// 16, 16:00, 16.30, 1630, 4pm, 4:30 PM, 4a. Returns minutes since midnight
// or NaN.
function parseTime(raw) {
  var s = clean(raw).toLowerCase()
  var m = /^(\d{1,2})(?:[:.]?(\d{2}))?(am|pm|a|p)?$/.exec(s)
  if (!m) return NaN
  var h = Number(m[1]), min = m[2] ? Number(m[2]) : 0
  if (min > 59) return NaN
  if (m[3]) {
    if (h < 1 || h > 12) return NaN
    h = h % 12 + (m[3].charAt(0) === "p" ? 12 : 0)
  } else if (h > 23) return NaN
  return h * 60 + min
}

function row(label, kind, value) { return { label: label, kind: kind, value: value } }

function round2(n) { return Math.round(n * 100) / 100 }

function compute(modeId, inputs) {
  var mode = modeById(modeId)
  if (!mode) return null
  var raw = inputs || []
  var values = []
  for (var i = 0; i < mode.fields.length; i++) {
    var f = mode.fields[i]
    var v = f.kind === "time" ? parseTime(raw[i])
      : f.kind === "amount" ? parseAmount(raw[i])
      : parseWhole(raw[i], f.max)
    if (isNaN(v)) return null
    values.push(v)
  }
  var a = values[0], b = values[1]

  switch (modeId) {
  case "time":
    return {
      her: [row("time.her", "time", { minutes: a, dayOffset: 0 })],
      real: [row("time.real", "time", { minutes: (a + 120) % 1440, dayOffset: Math.floor((a + 120) / 1440) })],
      quip: { key: "time.quip", args: [] }
    }
  case "ready":
    return {
      her: [row("ready.her", "minutes", a)],
      real: [row("ready.real", "minutes", a * 9)],
      quip: { key: "ready.quip", args: [] }
    }
  case "price":
    return {
      her: [row("price.her", "money", a)],
      real: [row("price.real", "money", round2(a * Math.PI)), row("price.handbag", "money", round2(a * Math.PI * Math.PI))],
      quip: { key: "price.quip", args: [] }
    }
  case "bogo":
    return {
      her: [row("bogo.her", "money", a)],
      real: [row("bogo.saved", "money", 0), row("bogo.spent", "money", a)],
      quip: { key: "bogo.quip", args: [] }
    }
  case "sale":
    var off = round2(a * b / 100), spent = round2(a - off)
    return {
      her: [row("sale.her", "money", off), row("sale.herSpend", "money", off)],
      real: [row("sale.spent", "money", spent), row("sale.vsNot", "money", -spent)],
      quip: { key: "sale.quip", args: [] }
    }
  case "giftcard":
    return {
      her: [row("giftcard.her", "money", 0)],
      real: [row("giftcard.real", "money", a)],
      quip: { key: "giftcard.quip", args: [] }
    }
  case "refund":
    return {
      her: [row("refund.her", "money", a)],
      real: [row("refund.real", "money", 0), row("refund.back", "money", a)],
      quip: { key: "refund.quip", args: [] }
    }
  case "weekend":
    if (a < 1) return null
    // Leaving Friday afternoon, the first day is half a day. She also counts
    // Thursday (you were "mentally gone") and Monday (you're "tired").
    var real = a - 0.5, claimed = a + 2
    var strip = [{ day: (FRIDAY + 6) % 7, claimed: true, half: false }]
    for (var d = 0; d < a; d++) strip.push({ day: (FRIDAY + d) % 7, claimed: false, half: d === 0 })
    var back = (FRIDAY + a) % 7
    strip.push({ day: back, claimed: true, half: false })
    return {
      her: [row("weekend.her", "days", claimed), row("weekend.strip", "daylist", strip)],
      real: [row("weekend.real", "days", real), row("weekend.inflation", "percent", Math.round((claimed - real) / real * 100))],
      quip: { key: "weekend.quip", args: [{ kind: "day", value: back }] }
    }
  }
  return null
}
