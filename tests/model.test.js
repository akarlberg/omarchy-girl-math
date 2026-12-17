// Run with: node tests/model.test.js
const fs = require("fs")
const path = require("path")
const assert = require("assert")
const src = fs.readFileSync(path.join(__dirname, "..", "Model.js"), "utf8").replace(".pragma library", "")
const M = new Function(src + "; return { MODES, modeAt, initialInputs, parseAmount, parseTime, parseWhole, compute }")()

// Amounts in either notation.
assert.strictEqual(M.parseAmount("1299"), 1299)
assert.strictEqual(M.parseAmount("1299,50"), 1299.5)
assert.strictEqual(M.parseAmount("1.299,50"), 1299.5)
assert.strictEqual(M.parseAmount("1,299.50"), 1299.5)
assert.strictEqual(M.parseAmount("1.299"), 1299)
assert.strictEqual(M.parseAmount("1 299"), 1299)
for (const bad of ["", "-5", "abc", "1e9", "<img src=x>", "9".repeat(20)]) assert.ok(isNaN(M.parseAmount(bad)), bad)

// Times.
assert.strictEqual(M.parseTime("16:00"), 960)
assert.strictEqual(M.parseTime("4pm"), 960)
assert.strictEqual(M.parseTime("4:30 PM"), 990)
assert.strictEqual(M.parseTime("12am"), 0)
assert.strictEqual(M.parseTime("1630"), 990)
for (const bad of ["25", "13pm", "4:61", "noon", ""]) assert.ok(isNaN(M.parseTime(bad)), bad)

// 4 PM is 6 PM; 11 PM rolls into tomorrow.
let r = M.compute("time", ["16:00"])
assert.deepStrictEqual(r.real[0].value, { minutes: 18 * 60, dayOffset: 0 })
assert.deepStrictEqual(M.compute("time", ["23:00"]).real[0].value, { minutes: 60, dayOffset: 1 })

// Price × π, at least.
r = M.compute("price", ["100"])
assert.strictEqual(r.real[0].value, 314.16)

// 2 for 1: saved nothing, spent the price.
r = M.compute("bogo", ["400"])
assert.strictEqual(r.her[0].value, 400)
assert.deepStrictEqual(r.real.map(x => x.value), [0, 400])

// Sale: 30% off 2000 is 1400 spent, not 600 earned.
r = M.compute("sale", ["2000", "30"])
assert.deepStrictEqual(r.her.map(x => x.value), [600, 600])
assert.deepStrictEqual(r.real.map(x => x.value), [1400, -1400])
assert.strictEqual(M.compute("sale", ["2000", "130"]), null)

// Weekend from Friday afternoon: 3 days is half a Friday, Sat and Sun = 2.5.
// She counts Thursday and Monday too = 5.
r = M.compute("weekend", ["3"])
assert.strictEqual(r.her[0].value, 5)
assert.deepStrictEqual(r.her[1].value.map(d => [d.day, d.claimed, d.half]),
  [[4, true, false], [5, false, true], [6, false, false], [0, false, false], [1, true, false]])
assert.strictEqual(r.real[0].value, 2.5)
assert.strictEqual(r.real[1].value, 100)
assert.deepStrictEqual(r.quip.args, [{ kind: "day", value: 1 }])
assert.strictEqual(M.compute("weekend", ["0"]), null)
assert.strictEqual(M.compute("weekend", ["15"]), null)

// Every mode computes from its initial inputs; unknown modes and junk fail.
const init = M.initialInputs()
for (const mode of M.MODES) assert.ok(M.compute(mode.id, init[mode.id]), mode.id)
assert.strictEqual(M.compute("nope", ["1"]), null)
assert.strictEqual(M.compute("price", ["<b>1</b>"]), null)
assert.strictEqual(M.modeAt(99).id, "weekend")

// Every label and quip key exists in every catalog.
for (const lang of fs.readdirSync(path.join(__dirname, "..", "i18n"))) {
  const cat = JSON.parse(fs.readFileSync(path.join(__dirname, "..", "i18n", lang), "utf8"))
  for (const mode of M.MODES) {
    const out = M.compute(mode.id, init[mode.id])
    for (const k of [...out.her, ...out.real].map(x => x.label).concat(out.quip.key, "mode." + mode.id, mode.id + ".field"))
      assert.ok(k in cat, `${lang}: ${k}`)
  }
}

console.log("ok")
