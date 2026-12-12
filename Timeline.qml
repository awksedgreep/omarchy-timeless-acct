import QtQuick
import qs.Commons
import "Model.js" as Model

// How busy the host was over a stretch of time, what went wrong in it, and
// the moment looked at. Pressed or dragged along, it goes to that moment.
Item {
  id: root

  property var timeline: null
  property var store: ({})
  // The moment looked at; null is now.
  property var at: null
  property color foreground
  property color accent
  property color urgent

  signal picked(var at)

  // The stretch stays where it is under a pointer that is dragging along it.
  property var held: null
  property real heldX: -1
  readonly property var shown: held || timeline
  readonly property int barWidth: Math.max(2, Style.space(3))
  readonly property int count: Math.max(1, Math.floor(width / barWidth))
  readonly property var bars: shown ? Model.columns(shown.points, shown.from, shown.to, count, shown.step) : []
  readonly property real highest: Model.ceiling(bars)
  readonly property int markHeight: Style.space(6)

  implicitHeight: Style.space(64)

  onBarsChanged: canvas.requestPaint()
  onForegroundChanged: canvas.requestPaint()
  onUrgentChanged: canvas.requestPaint()

  Canvas {
    id: canvas
    anchors.fill: parent
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var floor = height - root.markHeight
      ctx.fillStyle = Util.alpha(root.foreground, 0.12)
      ctx.fillRect(0, floor - 1, width, 1)
      ctx.fillStyle = Util.alpha(root.foreground, 0.5)
      for (var i = 0; i < root.bars.length; i++) {
        if (root.bars[i] === null) continue
        var tall = Math.max(1, Math.round(root.bars[i] / root.highest * (floor - 1)))
        ctx.fillRect(i * root.barWidth, floor - tall, root.barWidth - 1, tall)
      }
      if (!root.shown) return
      // Killed first, so that a fault in the same place is drawn over it.
      var marks = root.shown.incidents || []
      for (var fault = 0; fault < 2; fault++) {
        ctx.fillStyle = fault ? root.urgent : Util.alpha(root.foreground, 0.35)
        for (var m = 0; m < marks.length; m++) {
          if (!!marks[m][1] !== !!fault) continue
          ctx.fillRect(Math.round(Model.placeOf(marks[m][0], width, root.shown)) - 1, floor + 2, 3, root.markHeight - 2)
        }
      }
    }
  }

  Rectangle {
    readonly property real place: root.heldX >= 0 ? root.heldX : Model.placeOf(root.at, root.width, root.shown)
    visible: place >= 0 && place <= root.width
    x: Math.round(Math.min(root.width - width, Math.max(0, place - width / 2)))
    width: Math.max(2, Style.space(2))
    height: parent.height
    color: root.accent
  }

  MouseArea {
    anchors.fill: parent
    enabled: !!root.timeline
    cursorShape: Qt.PointingHandCursor
    preventStealing: true
    function pick(x) {
      var to = Model.momentAt(x, width, root.held, root.store)
      if (to === undefined) return
      root.heldX = Math.max(0, Math.min(width, x))
      root.picked(to)
    }
    function letGo() { root.held = null; root.heldX = -1 }
    onPressed: function(mouse) { root.held = root.timeline; pick(mouse.x) }
    onPositionChanged: function(mouse) { if (root.held) pick(mouse.x) }
    onReleased: letGo()
    onCanceled: letGo()
  }
}
