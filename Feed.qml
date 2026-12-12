import QtQuick
import Quickshell
import Quickshell.Io
import "Model.js" as Model

// Where the panel's figures come from, and the service's switch.
//
// `timeless-acct feed` runs while the panel is open and no longer: it writes
// a line of JSON for each reading and takes one for what to look at. The
// service is looked at apart from it, since the bar icon shows it always.
Item {
  id: root
  visible: false

  property string command: "timeless-acct"
  property string unit: "timeless-acct.service"
  property int refreshSec: 2
  property int checkSec: 30
  property bool wanted: false

  // --- the reading -----------------------------------------------------------

  property var reading: null
  property var timeline: null
  // Why there is none: "", "missing" (no such program), "old" (it has no
  // feed), or "stopped".
  property string trouble: ""

  // What was asked for, so that a feed started again is asked the same.
  property string tab: "processes"
  property string sort: "cpu"
  property string filter: ""
  property string within: ""
  property int window: 3600

  readonly property bool live: !reading || reading.live
  readonly property var store: reading ? reading.store : ({})

  function ask(what) {
    if (feed.running) feed.write(JSON.stringify(what) + "\n")
  }

  function showTab(name) { tab = name; ask({ tab: name }) }
  function sortBy(name) { sort = name; ask({ sort: name }) }
  function look(text) { filter = text; ask({ filter: text }) }
  function showWindow(seconds) { window = seconds; ask({ window: seconds }) }
  // null is now.
  function goTo(at) { ask({ at: at }) }
  function shift(seconds) { ask({ shift: seconds }) }
  function step(samples) { ask({ step: samples }) }
  function enterUnit(name) {
    within = name
    filter = ""
    tab = "processes"
    ask({ unit: name })
  }
  function leaveUnit() { within = ""; tab = "units"; ask({ unit: null, tab: "units" }) }

  onWantedChanged: {
    if (wanted) {
      filter = ""
      within = ""
      trouble = ""
      restart.stop()
      feed.running = true
      check()
    } else {
      restart.stop()
      feed.running = false
      reading = null
      timeline = null
    }
  }

  Process {
    id: feed
    // Through a shell only to tell a program that is not there (127) from
    // one that failed. What is run is an argument, and not part of the script.
    command: ["sh", "-c", 'command -v "$1" >/dev/null || exit 127; exec "$1" feed --rows 100 --refresh "$2"', "sh",
              root.command.replace(/^~(?=\/)/, Quickshell.env("HOME")), String(root.refreshSec)]
    stdinEnabled: true
    onStarted: root.ask({ tab: root.tab, sort: root.sort, window: root.window })
    stdout: SplitParser {
      onRead: function(line) {
        var said = Model.parseLine(line)
        if (!said || !root.wanted) return
        if (said.type === "refused") { console.warn("timeless-acct feed refused:", said.error); return }
        if (said.timeline) root.timeline = said.timeline
        root.reading = said
        root.trouble = ""
      }
    }
    onExited: function(code) {
      if (!root.wanted) return
      // 2 is how the command line says it was not understood.
      root.trouble = code === 127 ? "missing" : code === 2 ? "old" : "stopped"
      if (root.trouble === "stopped") restart.restart()
    }
  }

  Timer {
    id: restart
    interval: 3000
    onTriggered: if (root.wanted) feed.running = true
  }

  // --- the service -------------------------------------------------------------

  property var service: Model.parseService("")
  // What the switch was last thrown to, until the service has got there.
  property var wish: null
  // Set here and not read from the process, which says that it runs a moment
  // after it was told to: long enough to be told twice.
  property bool asking: false
  readonly property bool changing: asking || service.changing
  readonly property bool switchedOn: wish !== null ? wish : service.active
  // A collector run by hand records too, with the service stopped.
  readonly property bool recording: service.active || store.recording === true
  property string failure: ""

  function check() { if (!status.running) status.running = true }

  function toggleRecording() {
    if (changing || !service.installed) return
    failure = ""
    wish = !service.active
    control.command = ["systemctl", wish ? "start" : "stop", unit]
    asking = true
    control.running = true
  }

  // Asks for the password itself, through the shell's polkit agent.
  Process {
    id: control
    stderr: StdioCollector { id: complaint }
    onExited: function(code) {
      if (code !== 0) root.failure = complaint.text.trim().split("\n")[0].slice(0, 200) || "systemctl: " + code
      root.asking = false
      root.check()
    }
  }

  Process {
    id: status
    command: ["systemctl", "show", "--property=LoadState,ActiveState", root.unit]
    stdout: StdioCollector {
      onStreamFinished: {
        root.service = Model.parseService(text)
        if (!root.changing) root.wish = null
      }
    }
  }

  Timer {
    interval: (root.service.changing ? 1 : root.checkSec) * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.check()
  }
}
