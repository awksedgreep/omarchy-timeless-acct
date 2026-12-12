// What can be worked out without a screen. Tested with node; see tests/.

var TABS = ["units", "processes", "jobs", "exits"]
var SORTS = ["cpu", "memory", "io", "name"]
// The stretches of time the timeline can show, as `feed` has them.
var WINDOWS = [600, 3600, 21600, 86400, 604800]
var MAX_ROWS = 100

function isNumber(value) {
  return typeof value === "number" && isFinite(value)
}

// A line from `timeless-acct feed`, or null for one that is not understood.
function parseLine(line) {
  var said
  try { said = JSON.parse(line) } catch (e) { return null }
  if (!said || typeof said !== "object" || said.v !== 1) return null
  if (said.type === "refused") return said
  if (said.type !== "reading" || !isNumber(said.at) || !Array.isArray(said.rows)) return null
  if (TABS.indexOf(said.tab) < 0) return null
  said.rows = said.rows.slice(0, MAX_ROWS)
  said.system = said.system || {}
  said.store = said.store || {}
  return said
}

// `systemctl show` of the service: whether there is one, and its state.
function parseService(text) {
  var of = {}
  String(text || "").split("\n").forEach(function(line) {
    var at = line.indexOf("=")
    if (at > 0) of[line.slice(0, at)] = line.slice(at + 1).trim()
  })
  var state = of.ActiveState || ""
  return {
    known: state !== "",
    installed: state !== "" && of.LoadState === "loaded",
    active: state === "active" || state === "reloading",
    changing: state === "activating" || state === "deactivating",
    failed: state === "failed"
  }
}

// A figure in three digits or so, with the unit apart from it, so that the
// number can be written as the language writes it.
function scaled(bytes) {
  if (!isNumber(bytes)) return null
  var units = ["B", "K", "M", "G", "T", "P"]
  var n = Math.max(0, bytes), i = 0
  while (n >= 1023.5 && i < units.length - 1) { n /= 1024; i++ }
  return { value: n, decimals: i === 0 || n >= 99.95 ? 0 : 1, unit: units[i] }
}

// A length of time in its two largest parts: [["h", 2], ["m", 5]].
function spanParts(seconds) {
  var s = Math.max(0, isNumber(seconds) ? seconds : 0)
  if (s < 1) return [["ms", Math.round(s * 1000)]]
  s = Math.round(s)
  var sizes = [["d", 86400], ["h", 3600], ["m", 60], ["s", 1]]
  for (var i = 0; i < sizes.length; i++) {
    if (s < sizes[i][1]) continue
    var parts = [[sizes[i][0], Math.floor(s / sizes[i][1])]]
    var rest = s % sizes[i][1]
    if (i + 1 < sizes.length && Math.floor(rest / sizes[i + 1][1]) > 0)
      parts.push([sizes[i + 1][0], Math.floor(rest / sizes[i + 1][1])])
    return parts
  }
  return [["s", 0]]
}

// What ran, without what it was run with: arguments may be secrets.
function commandName(command) {
  var first = String(command || "").trim().split(/\s+/)[0] || ""
  var name = first.split("/").pop()
  return name || first
}

// A unit without the user it is of and what kind it is, where that leaves
// something: `mark/app-Hyprland-chromium.scope` is `app-Hyprland-chromium`.
function unitName(unit) {
  var name = String(unit || "").split("/").pop()
  return name.replace(/\.(service|scope)$/, "") || String(unit || "")
}

// The highest of the figures in each column of the timeline; null where
// nothing was recorded. A figure is drawn until the next is due.
function columns(points, from, to, count, step) {
  var out = []
  for (var i = 0; i < count; i++) out.push(null)
  if (!(to > from) || count < 1) return out
  var width = (to - from) / count
  ;(points || []).forEach(function(point) {
    var first = Math.floor((point[0] - from) / width)
    var last = Math.max(first, Math.ceil((point[0] + (step || 0) - from) / width) - 1)
    for (var c = Math.max(0, first); c <= Math.min(count - 1, last); c++)
      out[c] = out[c] === null ? point[1] : Math.max(out[c], point[1])
  })
  return out
}

// What a busy timeline is drawn against: a quiet host's is not all floor,
// and is not made to look busy either.
function ceiling(columns) {
  var highest = columns.reduce(function(a, b) { return b === null ? a : Math.max(a, b) }, 0)
  return [10, 25, 50, 100].filter(function(c) { return highest <= c })[0] || Math.max(100, highest)
}

// The moment at a place on the timeline. Past what the store holds is now,
// which is null.
function momentAt(x, width, timeline, store) {
  if (!timeline || !(width > 0) || !isNumber(store.last)) return undefined
  var share = Math.max(0, Math.min(1, x / width))
  var at = timeline.from + share * (timeline.to - timeline.from)
  if (at > store.last) return null
  return Math.floor(Math.max(at, isNumber(store.first) ? store.first : at))
}

function placeOf(at, width, timeline) {
  if (!timeline || !isNumber(at)) return -1
  return (at - timeline.from) / (timeline.to - timeline.from) * width
}

function nextIn(list, value, by) {
  return list[(Math.max(0, list.indexOf(value)) + by + list.length) % list.length]
}

function windowStep(seconds, by) {
  var at = Math.max(0, WINDOWS.indexOf(seconds))
  return WINDOWS[Math.max(0, Math.min(WINDOWS.length - 1, at + by))]
}

// How far a key goes through time, in seconds.
function shiftOf(key) {
  var by = { ",": -60, ".": 60, "<": -600, ">": 600, "[": -3600, "]": 3600, "{": -86400, "}": 86400 }
  return by[key] || 0
}

if (typeof module !== "undefined") module.exports = {
  WINDOWS: WINDOWS, SORTS: SORTS, parseLine: parseLine, parseService: parseService, scaled: scaled,
  spanParts: spanParts, commandName: commandName, unitName: unitName, columns: columns, ceiling: ceiling,
  momentAt: momentAt, placeOf: placeOf, nextIn: nextIn, windowStep: windowStep, shiftOf: shiftOf
}
