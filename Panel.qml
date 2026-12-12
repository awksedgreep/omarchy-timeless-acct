import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root
  moduleName: "awksedgreep.timeless-acct"
  ipcTarget: "awksedgreep.timeless-acct"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Not named as the view's properties are: `source: source` there would be
  // the property itself.
  Commons.Translations { id: words; directory: Qt.resolvedUrl("i18n") }

  Feed {
    id: recorder
    command: String(root.setting("command", "timeless-acct"))
    unit: String(root.setting("service", "timeless-acct.service"))
    refreshSec: Math.max(1, Number(root.setting("refreshIntervalSec", 2)) || 2)
    checkSec: Math.max(5, Number(root.setting("checkIntervalSec", 30)) || 30)
    wanted: root.opened
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰋚"
    opacity: recorder.recording ? 1 : 0.55
    active: recorder.service.failed
    tooltipText: root.opened ? "" : words.t(recorder.service.failed ? "bar.failed" : recorder.recording ? "bar.recording" : "bar.stopped")
    onPressed: root.toggle()
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    // The password is asked for in a window of its own.
    yielding: recorder.changing
    contentWidth: panel.fittedContentWidth(Style.space(620))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: View {
      source: recorder
      strings: words
      foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
      urgent: root.bar ? root.bar.urgent : Commons.Color.urgent
      fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
      showCommands: root.setting("showCommands", false) === true
      onCloseRequested: if (!back()) root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
    }
  }
}
