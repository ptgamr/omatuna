import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui
import "components"
import "Model.js" as Model

Panel {
  id: root
  moduleName: "io.github.ptgamr.omatuna"
  ipcTarget: "io.github.ptgamr.omatuna"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root

  readonly property string helperPath: decodeURIComponent(
    String(Qt.resolvedUrl("helpers/tuner.py")).replace(/^file:\/\//, ""))
  readonly property string contentFontFamily: Style.font.family
  readonly property color contentForeground: Color.popups.text
  readonly property color contentAccent: Color.accent
  readonly property color mutedForeground: Util.alpha(Color.popups.text, 0.56)

  readonly property bool autoMode: setting("auto", true) !== false
  readonly property int selectedIndex: Model.normalizedStringIndex(setting("stringIndex", 0), 0)
  property var pitchTracker: Model.newPitchTracker()
  property var pitchSmoother: Model.newPitchSmoother()
  property var tuneLock: Model.newTuneLock()
  // Session-scoped, not persisted: a tuning pass belongs to one sitting.
  property var tuningProgress: Model.newTuningProgress()
  // Reported by the capture helper's ready message so every time-based
  // threshold stays correct if the helper's window/hop is ever retuned.
  property real frameMs: Model.defaultFrameMs()
  property real rawFrequency: 0
  property real frequency: 0
  property real inputLevel: 0
  readonly property real inputActivity: Model.inputActivity(inputLevel)
  property real clarity: 0
  property bool listening: false
  property bool expectedStop: false
  property bool restartPending: false
  property string errorMessage: ""
  readonly property var current: Model.measurement(frequency, selectedIndex, autoMode)
  readonly property string statusText: Model.statusText(current, listening, errorMessage)
  readonly property bool locked: tuneLock.locked === true
  readonly property int tunedCount: Model.tunedCount(tuningProgress)
  readonly property bool allTuned: Model.allTuned(tuningProgress)
  readonly property string statusMode: errorMessage !== "" ? "MICROPHONE"
    : (allTuned ? "ALL STRINGS TUNED"
      : (locked ? "IN TUNE"
        : (current.inTune ? "HOLD IT"
          : (current.hasSignal ? "ADJUST" : "READY"))))
  readonly property string statusDetail: errorMessage !== "" ? "CLICK TO RETRY"
    : (allTuned ? "C  START OVER"
      : current.hasSignal
      ? current.note + current.octave + "  ·  "
        + (current.cents > 0 ? "+" : "") + current.cents.toFixed(0) + " CENTS"
      : (autoMode ? "AUTO DETECT" : "STRING " + (selectedIndex + 1)))
  readonly property string progressText: root.tunedCount + " / 6 TUNED"
  readonly property string debugStatus: JSON.stringify({
    opened: root.opened,
    listening: root.listening,
    auto: root.autoMode,
    rawFrequency: root.rawFrequency,
    frequency: root.frequency,
    note: root.current.note,
    octave: root.current.octave,
    stringIndex: root.current.hasSignal ? root.current.index : -1,
    cents: Math.round(root.current.cents * 10) / 10,
    locked: root.locked,
    tuned: root.tuningProgress.tuned,
    frameMs: Math.round(root.frameMs * 10) / 10,
    pendingIndex: Number(root.pitchTracker.pendingIndex),
    pendingMs: Math.round(Number(root.pitchTracker.pendingMs)),
    pendingMissedMs: Math.round(Number(root.pitchTracker.pendingMissedMs)),
    missedMs: Math.round(Number(root.pitchTracker.missedMs)),
    gauge: {
      hasSignal: pitchGauge.hasSignal,
      visible: pitchGauge.visible,
      width: Math.round(pitchGauge.width),
      height: Math.round(pitchGauge.height),
      markerOpacity: Math.round(pitchGauge.debugMarkerOpacity * 100) / 100,
      markerX: Math.round(pitchGauge.debugMarkerX),
      historyPoints: pitchGauge.debugHistoryPoints,
      timerRunning: pitchGauge.debugTimerRunning
    }
  })

  function open() {
    root.controller.show()
    root.clearProgress()
    Qt.callLater(root.startListening)
  }

  function close() {
    root.stopListening()
    root.controller.hide()
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open()
  }

  function switchPanel(direction) {
    if (root.bar && typeof root.bar.switchPanelFrom === "function")
      return root.bar.switchPanelFrom(root.barIdentity, direction)
    return false
  }

  function persistSettings(values) {
    var entry = { id: root.moduleName }
    for (var existing in root.settings)
      if (existing !== "id") entry[existing] = root.settings[existing]
    for (var key in values) entry[key] = values[key]
    root.settings = entry
    if (root.hostWidget && "settings" in root.hostWidget)
      root.hostWidget.settings = entry
    if (root.bar && root.bar.shell
        && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  function toggleAuto() {
    root.resetPitchTracking()
    persistSettings({ auto: !root.autoMode, stringIndex: root.selectedIndex })
  }

  function selectString(index) {
    var normalized = Model.normalizedStringIndex(index, root.selectedIndex)
    // Choosing a string means you intend to work on it, so its previous
    // result is stale. If it is still in tune it re-confirms within a second.
    root.tuningProgress = Model.clearTuned(root.tuningProgress, normalized)
    root.resetPitchTracking()
    persistSettings({ auto: false, stringIndex: normalized })
  }

  function clearProgress() {
    advanceTimer.stop()
    root.tuningProgress = Model.newTuningProgress()
    root.resetPitchTracking()
  }

  // Called once, on the frame a hold turns into a confirmed result.
  function completeString(index) {
    root.tuningProgress = Model.markTuned(root.tuningProgress, index)
    if (root.autoMode) return
    // In manual mode nothing else would move you along, so hand over the next
    // unfinished string — after a beat, so the confirmation is seen first.
    if (Model.nextUntunedIndex(root.tuningProgress, index) >= 0)
      advanceTimer.restart()
  }

  function advanceToNextString() {
    var next = Model.nextUntunedIndex(root.tuningProgress, root.selectedIndex)
    if (next >= 0) root.selectString(next)
  }

  function stepString(delta) {
    var next = (root.selectedIndex + delta + 6) % 6
    selectString(next)
  }

  function resetPitchTracking() {
    root.pitchTracker = Model.newPitchTracker()
    root.pitchSmoother = Model.newPitchSmoother()
    root.tuneLock = Model.newTuneLock()
    root.rawFrequency = 0
    root.frequency = 0
    root.clarity = 0
  }

  function startListening() {
    if (captureProcess.running) {
      if (root.expectedStop || !root.listening) root.restartPending = true
      return
    }
    root.restartPending = false
    root.expectedStop = false
    root.frameMs = Model.defaultFrameMs()
    root.resetPitchTracking()
    root.inputLevel = 0
    root.errorMessage = ""
    root.listening = true
    captureProcess.command = [
      "python3", root.helperPath, "listen", "--rate", "48000",
      "--window-samples", "4096", "--hop-samples", "2048"
    ]
    captureProcess.running = true
  }

  function stopListening() {
    advanceTimer.stop()
    root.restartPending = false
    root.listening = false
    root.resetPitchTracking()
    root.inputLevel = 0
    if (captureProcess.running) {
      root.expectedStop = true
      captureProcess.running = false
    }
  }

  function handleCaptureLine(line) {
    if (root.expectedStop || !root.opened) return
    var payload = Model.parseCaptureLine(line)
    if (!payload) return
    if (payload.state === "error") {
      root.errorMessage = payload.message || "Microphone capture failed"
      root.listening = false
      root.resetPitchTracking()
      return
    }
    if (payload.intervalMs > 0) root.frameMs = payload.intervalMs
    root.listening = true
    root.rawFrequency = payload.frequency
    root.inputLevel = payload.level
    root.clarity = payload.clarity
    root.pitchTracker = Model.trackOpenString(
      root.pitchTracker,
      payload.frequency,
      root.autoMode ? -1 : root.selectedIndex,
      root.frameMs)
    root.pitchSmoother = Model.smoothFrequency(
      root.pitchSmoother, root.pitchTracker.frequency, root.frameMs)
    root.frequency = root.pitchSmoother.frequency
    var wasLocked = root.locked
    root.tuneLock = Model.trackTuneLock(
      root.tuneLock,
      Model.measurement(root.frequency, root.selectedIndex, root.autoMode),
      root.frameMs)
    if (root.tuneLock.locked && !wasLocked)
      root.completeString(root.tuneLock.index)
  }

  Timer {
    id: advanceTimer
    interval: 900
    repeat: false
    onTriggered: root.advanceToNextString()
  }

  Process {
    id: captureProcess
    stdout: SplitParser {
      onRead: function(line) { root.handleCaptureLine(line) }
    }
    stderr: StdioCollector {
      id: captureStderr
      waitForEnd: true
    }
    onExited: function(exitCode) {
      var shouldRestart = root.restartPending && root.opened
      root.restartPending = false
      if (root.expectedStop) {
        root.expectedStop = false
        if (shouldRestart) Qt.callLater(root.startListening)
        return
      }
      root.listening = false
      root.resetPitchTracking()
      if (exitCode !== 0 && root.errorMessage === "") {
        var detail = String(captureStderr.text || "").trim()
        root.errorMessage = detail !== "" ? detail.split("\n").slice(-1)[0].slice(-240)
                                               : "Microphone capture stopped"
      }
      if (shouldRestart) Qt.callLater(root.startListening)
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    centerOnBar: true
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(500))
    contentHeight: panel.fittedContentHeight(tunerColumn.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onMoveRequested: function(dx, dy) {
        if (dx !== 0) root.stepString(dx)
        if (dy !== 0) root.stepString(dy)
      }
      onActivateRequested: root.toggleAuto()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(text) {
        if (text === "a" || text === "A") root.toggleAuto()
        else if (/^[1-6]$/.test(text)) root.selectString(parseInt(text) - 1)
        else if (text === "r" || text === "R") root.startListening()
        else if (text === "c" || text === "C") root.clearProgress()
      }

      Flickable {
        id: tunerScroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: tunerColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        Column {
          id: tunerColumn
          width: tunerScroll.width
          spacing: 0

          Item {
            width: parent.width
            height: Style.space(94)

            Column {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(20)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(3)

              Text {
                text: "GUITAR TUNER"
                textFormat: Text.PlainText
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.heading
                font.bold: true
                font.letterSpacing: 1.1
              }

              Text {
                text: "6-STRING  ·  STANDARD"
                textFormat: Text.PlainText
                color: root.contentAccent
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
                font.letterSpacing: 0.8
              }

              Text {
                text: "E2   A2   D3   G3   B3   E4"
                textFormat: Text.PlainText
                color: root.mutedForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
              }
            }

            Row {
              anchors.right: parent.right
              anchors.rightMargin: Style.space(16)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(10)

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.progressText
                textFormat: Text.PlainText
                color: root.allTuned
                  ? Style.selectedStateColor(root.contentForeground, root.contentAccent)
                  : root.mutedForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
                font.letterSpacing: 0.8
                font.bold: root.allTuned
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "AUTO"
                textFormat: Text.PlainText
                color: root.autoMode ? root.contentForeground : root.mutedForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
                font.letterSpacing: 0.8
              }

              ToggleSwitch {
                checked: root.autoMode
                foreground: root.contentForeground
                accent: root.contentAccent
                trackHeight: Style.space(22)
                onToggled: root.toggleAuto()
              }
            }

            Rectangle {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              anchors.leftMargin: Style.space(20)
              anchors.rightMargin: Style.space(20)
              height: 1
              color: Util.alpha(root.contentForeground, 0.12)
            }
          }

          PitchGauge {
            id: pitchGauge
            width: parent.width
            height: Style.space(240)
            cents: root.current.gaugeCents
            hasSignal: root.current.hasSignal
            inTune: root.current.inTune
            closeness: root.current.closeness
            lockProgress: Number(root.tuneLock.progress)
            locked: root.locked
            stringIndex: root.current.hasSignal ? root.current.index : -1
            note: root.current.note
            octave: root.current.octave
            frequency: root.current.frequency
            activity: root.inputActivity
            accent: root.contentAccent
            urgent: Color.urgent
            foreground: root.contentForeground
            muted: root.mutedForeground
            fontFamily: root.contentFontFamily
          }

          Item {
            width: parent.width
            height: Style.space(74)

            BorderSurface {
              id: statusSurface
              anchors.fill: parent
              anchors.leftMargin: Style.space(20)
              anchors.rightMargin: Style.space(20)
              anchors.topMargin: Style.space(7)
              anchors.bottomMargin: Style.space(9)
              radius: Style.cornerRadius
              color: root.locked
                ? Style.selectedFillFor(root.contentForeground, root.contentAccent)
                : Style.normalFillFor(root.contentForeground, root.contentAccent)
              borderSpec: Border.controlSpec(
                root.locked ? "selected" : "normal",
                root.errorMessage !== "" ? Color.urgent : root.contentForeground,
                root.errorMessage !== "" ? Color.urgent : root.contentAccent,
                Color.urgent)

              Column {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(14)
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(1, parent.width - statusDetailColumn.width - Style.space(48))
                spacing: Style.space(2)

                Text {
                  text: root.statusMode
                  textFormat: Text.PlainText
                  color: root.errorMessage !== "" ? Color.urgent
                    : (root.locked
                      ? Style.selectedStateColor(root.contentForeground, root.contentAccent)
                      : root.contentAccent)
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  font.letterSpacing: 0.9
                }

                Text {
                  width: parent.width
                  text: root.statusText
                  textFormat: Text.PlainText
                  color: root.errorMessage !== "" ? Color.urgent : root.contentForeground
                  elide: Text.ElideRight
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.body
                }
              }

              Column {
                id: statusDetailColumn
                anchors.right: parent.right
                anchors.rightMargin: Style.space(14)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(5)

                Text {
                  anchors.right: parent.right
                  text: root.statusDetail
                  textFormat: Text.PlainText
                  color: root.mutedForeground
                  font.family: root.contentFontFamily
                  font.pixelSize: Style.font.caption
                  font.letterSpacing: 0.4
                }

                Item {
                  width: Style.space(92)
                  height: Style.space(3)

                  Rectangle {
                    anchors.fill: parent
                    color: Style.normalFillFor(root.contentForeground, root.contentAccent)
                    radius: Style.cornerRadius > 0 ? height / 2 : 0
                  }

                  Rectangle {
                    width: parent.width * root.inputActivity
                    height: parent.height
                    color: root.contentAccent
                    radius: Style.cornerRadius > 0 ? height / 2 : 0
                  }
                }
              }

              MouseArea {
                anchors.fill: parent
                enabled: root.errorMessage !== ""
                hoverEnabled: enabled
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.startListening()
              }
            }
          }

          Headstock {
            width: parent.width - Style.space(40)
            height: Style.space(380)
            anchors.horizontalCenter: parent.horizontalCenter
            activeIndex: root.current.hasSignal ? root.current.index : -1
            selectedIndex: root.selectedIndex
            autoMode: root.autoMode
            tuned: root.tuningProgress.tuned
            accent: root.contentAccent
            foreground: root.contentForeground
            onStringPressed: function(index) { root.selectString(index) }
          }

          Item {
            width: parent.width
            height: Style.space(44)

            Rectangle {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.leftMargin: Style.space(20)
              anchors.rightMargin: Style.space(20)
              height: 1
              color: Util.alpha(root.contentForeground, 0.10)
            }

            Text {
              anchors.centerIn: parent
              text: "A  AUTO     1–6  STRING     C  RESET     R  RETRY     ESC  CLOSE"
              textFormat: Text.PlainText
              color: root.mutedForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.font.caption
              font.letterSpacing: 0.5
            }
          }
        }
      }
    }
  }
}
