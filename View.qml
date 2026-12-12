import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// The panel: the moment looked at, the timeline, and the rows of one view.
PanelKeyCatcher {
  id: root

  required property var source
  required property var strings
  property color foreground: Commons.Color.foreground
  property color urgent: Commons.Color.urgent
  property string fontFamily: Style.font.family
  property bool showCommands: false

  readonly property color accent: Commons.Color.accent
  readonly property color dim: Util.alpha(foreground, 0.62)
  readonly property var reading: source.reading
  readonly property var system: reading ? reading.system : ({})
  readonly property var rows: reading ? reading.rows : []
  // The view the rows are of, which is the one before for a moment after
  // another is asked for.
  readonly property string tab: reading ? reading.tab : source.tab
  readonly property bool live: source.live
  property int rowIndex: 0
  property bool cursorActive: false

  readonly property int rowHeight: Style.space(24)
  implicitHeight: column.implicitHeight
  blocked: search.activeFocus

  // --- words and figures -------------------------------------------------------

  function number(value, decimals) {
    return Model.isNumber(value) ? Commons.I18n.formatNumber(value, decimals || 0) : "–"
  }
  function percent(value) { return Model.isNumber(value) ? strings.t("percent").arg(number(value, 1)) : "–" }
  function bytes(value) {
    var s = Model.scaled(value)
    return s ? number(s.value, s.decimals) + " " + s.unit : "–"
  }
  // Two rates together, of which one may not be known.
  function rate(a, b) {
    if (!Model.isNumber(a) && !Model.isNumber(b)) return "–"
    return strings.t("perSecond").arg(bytes((a || 0) + (b || 0)))
  }
  function span(seconds) {
    return Model.spanParts(seconds).map(function(part) {
      return strings.t("span." + part[0]).arg(number(part[1]))
    }).join(" ")
  }
  function clock(at, format) {
    return Qt.locale(Commons.I18n.formatLocale).toString(new Date(at * 1000), format)
  }
  function command(row) { return showCommands ? String(row.command || "") : Model.commandName(row.command) || String(row.comm || "") }

  readonly property string moment: !reading || live ? strings.t("now") : clock(reading.at, "ddd d MMM HH:mm:ss")
  readonly property string meta: {
    if (source.changing) return strings.t(source.switchedOn ? "meta.starting" : "meta.stopping")
    var recording = strings.t(source.recording ? "meta.recording" : "meta.stopped")
    return reading && !live ? strings.t("meta.ago").arg(span(reading.now - reading.at)).arg(recording) : recording
  }
  // What stands in the way, most important first. The last two are what
  // timeless-acct says itself.
  readonly property string notice: {
    if (source.failure !== "") return source.failure
    if (source.trouble !== "") return strings.t("trouble." + source.trouble).arg(source.command)
    if (!reading) return ""
    if (reading.error) return String(reading.error)
    if (reading.message) return String(reading.message)
    if (source.store.missing) return String(source.store.missing)
    return ""
  }
  readonly property string nothing: {
    if (!reading) return source.trouble === "" ? strings.t("reading") : ""
    if (rows.length > 0) return ""
    if (reading.empty) return strings.t("empty.moment")
    if (reading.filter) return strings.t("empty.filter")
    return strings.t("empty." + tab)
  }

  // --- moving about ------------------------------------------------------------

  function clampRow() { rowIndex = Math.max(0, Math.min(rowIndex, rows.length - 1)) }
  function moveRow(by) {
    if (!cursorActive) cursorActive = true
    else rowIndex += by
    clampRow()
    list.positionViewAtIndex(rowIndex, ListView.Contain)
  }
  function showTab(name) {
    rowIndex = 0
    // Every unit's processes, when they are asked for by name.
    if (source.within !== "") { source.within = ""; source.ask({ unit: null }) }
    source.showTab(name)
  }
  function openRow(index) {
    var row = rows[index]
    if (!row) return
    if (tab === "units") { rowIndex = 0; source.enterUnit(row.name) }
    // The sample after it, which is the first that has it in it.
    else if (tab === "exits") source.goTo(Math.ceil(row.at))
    else if (tab === "jobs") source.goTo(Math.ceil(row.started))
  }
  // One thing back, if there is one to go back from.
  function back() {
    if (source.filter !== "") { search.text = ""; source.look(""); return true }
    if (source.within !== "") { rowIndex = 0; source.leaveUnit(); return true }
    if (!live) { source.goTo(null); return true }
    return false
  }

  onRowsChanged: clampRow()
  onMoveRequested: function(dx, dy) {
    if (dy !== 0) moveRow(dy)
    else source.step(dx)
  }
  onActivateRequested: if (cursorActive) openRow(rowIndex)
  onTextKey: function(key) {
    if (Model.shiftOf(key) !== 0) source.shift(Model.shiftOf(key))
    else if (key >= "1" && key <= "4") showTab(Model.TABS[Number(key) - 1])
    else if (key === "n") source.goTo(null)
    else if (key === "s") source.sortBy(Model.nextIn(Model.SORTS, source.sort, 1))
    else if (key === "r") source.toggleRecording()
    else if (key === "/") search.forceActiveFocus()
    else if (key === "-") source.showWindow(Model.windowStep(source.window, 1))
    else if (key === "+" || key === "=") source.showWindow(Model.windowStep(source.window, -1))
  }

  // What others chose the name of is never taken for markup.
  component Label: Text {
    textFormat: Text.PlainText
    color: root.foreground
    font.family: root.fontFamily
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }

  component Figure: Column {
    property string name
    property string value
    spacing: Style.space(1)
    Label { text: parent.name; color: root.dim; font.pixelSize: Style.font.caption }
    Label { text: parent.value }
  }

  Column {
    id: column
    width: parent.width
    spacing: Style.space(10)

    Item {
      id: header
      width: parent.width
      implicitHeight: hero.implicitHeight

      PanelHero {
        id: hero
        width: parent.width
        title: "Timeless"
        detail: root.moment
        meta: root.meta
        foreground: root.foreground
        fontFamily: root.fontFamily
        iconOpacity: root.source.recording ? 1 : 0.5
        iconComponent: Component {
          Label { text: "󰋚"; font.pixelSize: Style.font.display }
        }
        trailingControl: Component {
          ToggleSwitch {
            id: power
            visible: root.source.service.installed
            checked: root.source.switchedOn
            busy: root.source.changing
            foreground: root.foreground
            onToggled: root.source.toggleRecording()
            PanelToolTip {
              visible: power.containsMouse
              text: root.strings.t(root.source.switchedOn ? "switch.stop" : "switch.start")
              fontFamily: root.fontFamily
            }
          }
        }
      }
    }

    Label {
      visible: text !== ""
      width: parent.width
      text: root.notice
      color: root.source.failure !== "" || root.source.trouble !== "" ? root.urgent : root.dim
      font.pixelSize: Style.font.bodySmall
      wrapMode: Text.WordWrap
      maximumLineCount: 3
    }

    Row {
      id: figures
      width: parent.width
      // Memory is two figures, and has room for both.
      readonly property real cell: width / 6.8
      Figure { width: figures.cell; name: root.strings.t("figure.cpu"); value: root.percent(root.system.cpu) }
      Figure {
        width: figures.cell * 1.8
        name: root.strings.t("figure.memory")
        value: root.strings.t("of").arg(root.bytes(root.system.mem_used)).arg(root.bytes(root.system.mem_total))
      }
      Figure { width: figures.cell; name: root.strings.t("figure.load"); value: root.number(root.system.load ? root.system.load[0] : null, 2) }
      Figure { width: figures.cell; name: root.strings.t("figure.disk"); value: root.rate(root.system.io_read, root.system.io_write) }
      Figure { width: figures.cell; name: root.strings.t("figure.network"); value: root.rate(root.system.net_rx, root.system.net_tx) }
      Figure { width: figures.cell; name: root.strings.t("figure.tasks"); value: root.number(root.system.tasks) }
    }

    Column {
      width: parent.width
      spacing: Style.space(2)
      visible: !!root.source.timeline
      // Time runs from left to right in every language.
      LayoutMirroring.enabled: false
      LayoutMirroring.childrenInherit: true

      Timeline {
        id: timeline
        width: parent.width
        timeline: root.source.timeline
        store: root.source.store
        at: root.reading && !root.live ? root.reading.at : null
        foreground: root.foreground
        accent: root.accent
        urgent: root.urgent
        onPicked: function(at) { root.source.goTo(at) }
      }

      Item {
        width: parent.width
        implicitHeight: from.implicitHeight
        readonly property string format: root.source.window > 86400 ? "d MMM" : root.source.window > 21600 ? "ddd HH:mm" : "HH:mm"
        Label {
          id: from
          text: timeline.shown ? root.clock(timeline.shown.from, parent.format) : ""
          color: root.dim; font.pixelSize: Style.font.caption
        }
        Label {
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.strings.t("timeline.scale").arg(root.span(root.source.window)).arg(root.number(timeline.highest))
          color: root.dim; font.pixelSize: Style.font.caption
        }
        Label {
          anchors.right: parent.right
          text: timeline.shown ? root.clock(timeline.shown.to, parent.format) : ""
          color: root.dim; font.pixelSize: Style.font.caption
        }
      }
    }

    Item {
      width: parent.width
      implicitHeight: tabs.implicitHeight

      ButtonGroup {
        id: tabs
        focusable: false
        foreground: root.foreground
        fontFamily: root.fontFamily
        fontSize: Style.font.bodySmall
        value: root.source.tab
        options: Model.TABS.map(function(name) { return { value: name, label: root.strings.t("tab." + name) } })
        onChanged: function(name) { root.showTab(name) }
      }

      TextField {
        id: search
        anchors.left: tabs.right
        anchors.leftMargin: Style.space(10)
        anchors.right: nowButton.visible ? nowButton.left : parent.right
        anchors.rightMargin: nowButton.visible ? Style.space(6) : 0
        anchors.verticalCenter: parent.verticalCenter
        foreground: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        maximumLength: 100
        placeholderText: root.strings.t("search")
        onTextEdited: typed.restart()
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Escape) {
            typed.stop()
            text = ""
            root.source.look("")
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Down) {
            if (typed.running) { typed.stop(); root.source.look(text) }
          } else return
          root.forceActiveFocus()
          event.accepted = true
        }
        Timer { id: typed; interval: 200; onTriggered: root.source.look(search.text) }
      }

      PanelActionButton {
        id: nowButton
        visible: !root.live
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        iconText: "󰒭"
        bordered: true
        foreground: root.foreground
        fontFamily: root.fontFamily
        tooltipText: root.strings.t("backToNow")
        onClicked: root.source.goTo(null)
      }
    }

    Label {
      visible: root.source.within !== ""
      width: parent.width
      text: root.strings.t("within").arg(Model.unitName(root.source.within))
      color: root.dim
      font.pixelSize: Style.font.bodySmall
    }

    // The columns of a view: what is in them, how wide, and what sorts by
    // them. The first takes what the others leave.
    readonly property var layout: ({
      units: [["unit", 0, "name"], ["cpu", 64, "cpu"], ["memory", 72, "memory"], ["io", 84, "io"], ["processes", 56, ""]],
      processes: [["process", 0, "name"], ["pid", 64, ""], ["user", 76, ""], ["cpu", 64, "cpu"], ["memory", 72, "memory"], ["io", 84, "io"]],
      jobs: [["job", 0, ""], ["started", 72, ""], ["took", 76, ""], ["cpuTime", 76, ""], ["processes", 56, ""], ["failed", 56, ""]],
      exits: [["process", 0, ""], ["ended", 72, ""], ["pid", 64, ""], ["status", 80, ""], ["took", 76, ""], ["peak", 72, ""]]
    })[root.tab]
    readonly property real taken: layout.reduce(function(sum, c) { return sum + Style.space(c[1]) }, 0)

    function cell(row, name) {
      switch (name) {
      case "unit": return Model.unitName(row.name)
      case "process": return root.tab === "exits" ? root.command(row) : String(row.comm || "")
      case "job": return root.command(row)
      case "cpu": return root.percent(row.cpu)
      case "memory": return root.bytes(row.memory)
      case "io": return root.rate(row.read, row.write)
      case "processes": return root.number(row.processes)
      case "pid": return Model.isNumber(row.pid) ? String(row.pid) : "–"
      case "user": return String(row.user || "")
      case "started": return row.running ? root.strings.t("running") : root.clock(row.started, "HH:mm:ss")
      case "ended": return root.clock(row.at, "HH:mm:ss")
      case "took": return root.span(Model.isNumber(row.duration) ? row.duration : row.elapsed)
      case "cpuTime": return root.span(row.cpu_seconds)
      case "failed": return row.failed > 0 ? root.number(row.failed) : ""
      case "status": return String(row.status || "")
      case "peak": return root.bytes(row.peak_rss)
      }
      return ""
    }

    Column {
      width: parent.width
      spacing: Style.space(2)

      Row {
        leftPadding: Style.space(8)
        Repeater {
          model: column.layout
          Label {
            required property var modelData
            required property int index
            readonly property bool sorts: modelData[2] !== ""
            width: index === 0 ? column.width - column.taken - Style.space(16) : Style.space(modelData[1])
            horizontalAlignment: index === 0 ? Text.AlignLeft : Text.AlignRight
            leftPadding: index === 0 ? 0 : Style.space(8)
            text: root.strings.t("column." + modelData[0])
            color: sorts && root.source.sort === modelData[2] ? root.accent : root.dim
            font.pixelSize: Style.font.caption
            MouseArea {
              anchors.fill: parent
              enabled: parent.sorts
              cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
              onClicked: root.source.sortBy(parent.modelData[2])
            }
          }
        }
      }

      ListView {
        id: list
        width: parent.width
        // The same height whatever is in it, so that the panel does not
        // move under the pointer while time does.
        height: root.rowHeight * 14
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // A count, and not the rows: a reading every two seconds changes the
        // figures in the rows there are, and not where the list is scrolled.
        model: root.rows.length
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        delegate: CursorSurface {
          id: line
          required property int index
          readonly property var row: root.rows[index] || ({})
          readonly property bool opens: root.tab !== "processes"
          width: list.width
          height: root.rowHeight
          foreground: root.foreground
          hasCursor: root.cursorActive && root.rowIndex === index

          Row {
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: Style.space(8)
            Repeater {
              model: column.layout
              Label {
                required property var modelData
                required property int index
                width: index === 0 ? column.width - column.taken - Style.space(16) : Style.space(modelData[1])
                horizontalAlignment: index === 0 ? Text.AlignLeft : Text.AlignRight
                leftPadding: index === 0 ? 0 : Style.space(8)
                text: column.cell(line.row, modelData[0])
                color: (modelData[0] === "status" && line.row.level === "error") || modelData[0] === "failed" ? root.urgent
                  : index === 0 || modelData[2] === root.source.sort ? root.foreground : root.dim
                font.pixelSize: Style.font.bodySmall
              }
            }
          }

          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: line.opens ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPositionChanged: { root.cursorActive = true; root.rowIndex = line.index }
            onClicked: root.openRow(line.index)
          }
        }

        Label {
          anchors.centerIn: parent
          width: parent.width - Style.space(40)
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.WordWrap
          text: root.nothing
          color: root.dim
        }
      }
    }

    Label {
      width: parent.width
      text: root.strings.t("keys")
      color: root.dim
      font.pixelSize: Style.font.caption
    }
  }
}
