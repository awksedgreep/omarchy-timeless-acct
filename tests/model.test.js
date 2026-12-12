const test = require("node:test")
const assert = require("node:assert/strict")
const Model = require("../Model.js")

const reading = { type: "reading", v: 1, at: 5, tab: "units", rows: [{}] }

test("a reading is taken, and what is not one is not", () => {
  assert.equal(Model.parseLine(JSON.stringify(reading)).rows.length, 1)
  assert.deepEqual(Model.parseLine(JSON.stringify(reading)).store, {})
  for (const bad of ["", "{", "null", "[]", "{}", JSON.stringify({ ...reading, v: 2 }),
    JSON.stringify({ ...reading, tab: "x" }), JSON.stringify({ ...reading, rows: null })])
    assert.equal(Model.parseLine(bad), null, bad)
  const many = { ...reading, rows: Array(1000).fill({}) }
  assert.equal(Model.parseLine(JSON.stringify(many)).rows.length, 100)
})

test("the service is told from one that is not there", () => {
  assert.equal(Model.parseService("").known, false)
  const gone = Model.parseService("LoadState=not-found\nActiveState=inactive\n")
  assert.deepEqual([gone.known, gone.installed, gone.active], [true, false, false])
  const on = Model.parseService("ActiveState=active\nLoadState=loaded")
  assert.deepEqual([on.installed, on.active, on.changing], [true, true, false])
  assert.equal(Model.parseService("LoadState=loaded\nActiveState=deactivating").changing, true)
})

test("sizes and lengths of time are short", () => {
  assert.deepEqual(Model.scaled(1536), { value: 1.5, decimals: 1, unit: "K" })
  assert.equal(Model.scaled(1024 * 1024 - 1).unit, "M")
  assert.equal(Model.scaled(null), null)
  assert.deepEqual(Model.spanParts(7500), [["h", 2], ["m", 5]])
  assert.deepEqual(Model.spanParts(3601), [["h", 1]])
  assert.deepEqual(Model.spanParts(0.004), [["ms", 4]])
})

test("a command's name has none of its arguments", () => {
  assert.equal(Model.commandName("/usr/bin/curl -H token:secret"), "curl")
  assert.equal(Model.commandName(""), "")
  assert.equal(Model.unitName("mark/app-Hyprland-chromium.scope"), "app-Hyprland-chromium")
  assert.equal(Model.unitName("user.slice"), "user.slice")
})

test("a column has the highest of its figures, and a gap has none", () => {
  assert.deepEqual(Model.columns([[0, 1], [5, 9], [30, 4]], 0, 40, 4, 10), [9, 9, null, 4])
  assert.deepEqual(Model.columns([], 0, 0, 2, 1), [null, null])
  assert.equal(Model.ceiling([null, 3]), 10)
  assert.equal(Model.ceiling([60]), 100)
})

test("a place on the timeline is a moment the store has, or now", () => {
  const timeline = { from: 1000, to: 2000 }, store = { first: 1200, last: 1900 }
  assert.equal(Model.momentAt(50, 100, timeline, store), 1500)
  assert.equal(Model.momentAt(-20, 100, timeline, store), 1200)
  assert.equal(Model.momentAt(95, 100, timeline, store), null)
  assert.equal(Model.momentAt(50, 100, timeline, {}), undefined)
  assert.equal(Model.placeOf(1500, 100, timeline), 50)
})

test("zooming stops at either end, and sorting goes round", () => {
  assert.equal(Model.windowStep(3600, -1), 600)
  assert.equal(Model.windowStep(600, -1), 600)
  assert.equal(Model.windowStep(604800, 1), 604800)
  assert.equal(Model.nextIn(Model.SORTS, "name", 1), "cpu")
  assert.equal(Model.shiftOf("["), -3600)
  assert.equal(Model.shiftOf("q"), 0)
})
