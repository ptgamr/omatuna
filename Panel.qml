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
  readonly property string contentFontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color contentForeground: bar ? bar.foreground : Color.foreground
  readonly property color brandAccent: "#18d6ad"
  readonly property color panelBackground: Qt.darker(Color.popups.background, 1.04)
  readonly property color secondarySurface: Qt.rgba(
    root.contentForeground.r, root.contentForeground.g, root.contentForeground.b, 0.10)
  readonly property color mutedForeground: Qt.rgba(
    root.contentForeground.r, root.contentForeground.g, root.contentForeground.b, 0.56)

  readonly property bool autoMode: setting("auto", true) !== false
  readonly property int selectedIndex: Model.normalizedStringIndex(setting("stringIndex", 0), 0)
  property real frequency: 0
  property real inputLevel: 0
  property real clarity: 0
  property bool listening: false
  property bool expectedStop: false
  property bool restartPending: false
  property string errorMessage: ""
  readonly property var current: Model.measurement(frequency, selectedIndex, autoMode)
  readonly property string statusText: Model.statusText(current, listening, errorMessage)

  function open() {
    root.controller.show()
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
    persistSettings({ auto: !root.autoMode, stringIndex: root.selectedIndex })
  }

  function selectString(index) {
    var normalized = Model.normalizedStringIndex(index, root.selectedIndex)
    persistSettings({ auto: false, stringIndex: normalized })
  }

  function stepString(delta) {
    var next = (root.selectedIndex + delta + 6) % 6
    selectString(next)
  }

  function startListening() {
    if (captureProcess.running) {
      if (root.expectedStop || !root.listening) root.restartPending = true
      return
    }
    root.restartPending = false
    root.expectedStop = false
    root.frequency = 0
    root.inputLevel = 0
    root.clarity = 0
    root.errorMessage = ""
    root.listening = true
    captureProcess.command = [
      "python3", root.helperPath, "listen", "--rate", "48000",
      "--chunk-samples", "8192"
    ]
    captureProcess.running = true
  }

  function stopListening() {
    root.restartPending = false
    root.listening = false
    root.frequency = 0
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
      root.frequency = 0
      return
    }
    root.listening = true
    root.frequency = payload.frequency
    root.inputLevel = payload.level
    root.clarity = payload.clarity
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
      root.frequency = 0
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
    contentWidth: panel.fittedContentWidth(Style.space(520))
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
      }

      Rectangle {
        anchors.fill: parent
        color: root.panelBackground
        radius: Style.space(10)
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
            height: Style.space(90)

            Row {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(22)
              anchors.top: parent.top
              anchors.topMargin: Style.space(16)
              spacing: 0

              Text {
                text: "oma"
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.space(31)
                font.bold: true
              }

              Text {
                text: "tuna"
                color: root.brandAccent
                font.family: root.contentFontFamily
                font.pixelSize: Style.space(31)
                font.bold: true
              }
            }

            Column {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(22)
              anchors.bottom: parent.bottom
              anchors.bottomMargin: Style.space(10)
              spacing: 1

              Text {
                text: "GUITAR · 6 STRING"
                textFormat: Text.PlainText
                color: root.contentForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
                font.letterSpacing: 0.5
              }

              Text {
                text: "STANDARD  ·  E  A  D  G  B  E"
                textFormat: Text.PlainText
                color: root.mutedForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.space(10)
                font.letterSpacing: 0.6
              }
            }

            Row {
              anchors.right: parent.right
              anchors.rightMargin: Style.space(22)
              anchors.top: parent.top
              anchors.topMargin: Style.space(24)
              spacing: Style.space(9)

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "AUTO"
                color: root.autoMode ? root.contentForeground : root.mutedForeground
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.caption
                font.letterSpacing: 0.8
              }

              Rectangle {
                id: autoSwitch
                width: Style.space(52)
                height: Style.space(28)
                radius: height / 2
                color: root.autoMode ? root.brandAccent : root.secondarySurface

                Behavior on color { ColorAnimation { duration: 140 } }

                Rectangle {
                  x: root.autoMode ? parent.width - width - 3 : 3
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.height - 6
                  height: width
                  radius: width / 2
                  color: root.autoMode ? "#f8fbfa" : root.mutedForeground

                  Behavior on x {
                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.toggleAuto()
                }
              }
            }
          }

          PitchGauge {
            width: parent.width
            height: Style.space(190)
            cents: root.current.gaugeCents
            hasSignal: root.current.hasSignal
            inTune: root.current.inTune
            note: root.current.note
            frequency: root.current.frequency
            accent: root.brandAccent
            foreground: root.contentForeground
            muted: root.mutedForeground
            gridColor: Qt.rgba(root.contentForeground.r, root.contentForeground.g,
                               root.contentForeground.b, 0.075)
            fontFamily: root.contentFontFamily
          }

          Item {
            width: parent.width
            height: Style.space(62)

            Rectangle {
              anchors.centerIn: parent
              width: Math.min(parent.width - Style.space(52), statusLabel.implicitWidth + Style.space(52))
              height: Style.space(46)
              radius: height / 2
              color: root.current.inTune
                ? Qt.rgba(root.brandAccent.r, root.brandAccent.g, root.brandAccent.b, 0.20)
                : root.secondarySurface

              Text {
                id: statusLabel
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width - Style.space(28))
                text: root.statusText
                textFormat: Text.PlainText
                color: root.errorMessage !== "" ? Color.urgent
                       : (root.current.inTune ? root.brandAccent : root.contentForeground)
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                font.family: root.contentFontFamily
                font.pixelSize: Style.font.body
              }

              MouseArea {
                anchors.fill: parent
                enabled: root.errorMessage !== ""
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.startListening()
              }
            }
          }

          Headstock {
            width: parent.width - Style.space(36)
            height: Style.space(315)
            anchors.horizontalCenter: parent.horizontalCenter
            activeIndex: root.current.hasSignal ? root.current.index : -1
            selectedIndex: root.selectedIndex
            autoMode: root.autoMode
            accent: root.brandAccent
            foreground: root.contentForeground
            muted: root.mutedForeground
            idleFill: root.secondarySurface
            fontFamily: root.contentFontFamily
            onStringPressed: function(index) { root.selectString(index) }
          }

          Item {
            width: parent.width
            height: Style.space(40)

            Rectangle {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.leftMargin: Style.space(22)
              anchors.rightMargin: Style.space(22)
              height: 1
              color: Qt.rgba(root.contentForeground.r, root.contentForeground.g,
                             root.contentForeground.b, 0.08)
            }

            Text {
              anchors.centerIn: parent
              text: "A  AUTO     1–6  STRING     R  RETRY     ESC  CLOSE"
              textFormat: Text.PlainText
              color: root.mutedForeground
              font.family: root.contentFontFamily
              font.pixelSize: Style.space(9)
              font.letterSpacing: 0.7
            }
          }
        }
      }
    }
  }
}
