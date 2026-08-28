import QtQuick
import qs.Commons
import qs.Ui

Item {
  id: root

  property real cents: 0
  property bool hasSignal: false
  property bool inTune: false
  property real closeness: 0
  property real lockProgress: 0
  property bool locked: false
  property int stringIndex: -1
  property string note: "–"
  property int octave: 0
  property real frequency: 0
  property real activity: 0
  property color accent: Color.accent
  property color urgent: Color.urgent
  property color foreground: Color.popups.text
  property color muted: Util.alpha(Color.popups.text, 0.55)
  property string fontFamily: Style.font.family

  // A little over two seconds is long enough to see whether a string is
  // converging without letting an old pluck dominate the chart.
  readonly property int historyWindowMs: 2600
  readonly property int maxHistoryPoints: 96
  property var pitchHistory: []
  property int historyStringIndex: -1
  readonly property int debugHistoryPoints: pitchHistory.length
  readonly property real debugMarkerOpacity: marker.opacity
  readonly property real debugMarkerX: marker.x
  readonly property bool debugTimerRunning: historyTimer.running
  readonly property bool hearingInput: !hasSignal && activity > 0.08
  readonly property bool hasRecentPitch: hasSignal || pitchHistory.length > 0
                                         || hearingInput

  // The current value and its readout move together. The history itself uses
  // the already-smoothed model value so it records the real measured path.
  property real displayCents: cents
  Behavior on displayCents {
    NumberAnimation { duration: 80; easing.type: Easing.OutCubic }
  }
  property real displayCloseness: hasSignal ? closeness : 0
  Behavior on displayCloseness {
    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
  }

  readonly property real markerTravel: Math.max(0, width / 2 - Style.space(58))
  readonly property real markerCenterY: Style.space(44)
  readonly property real trailTop: markerCenterY
  readonly property real trailBottom: height - Style.space(36)
  readonly property real markerX: sampleX(displayCents)
  readonly property real visualCloseness: clamp01((displayCloseness - 0.68) / 0.32)
  readonly property color stateColor: !hasSignal ? muted
    : blend(urgent, accent, visualCloseness)

  function clamp01(value) {
    return Math.max(0, Math.min(1, Number(value) || 0))
  }

  function blend(from, to, amount) {
    var k = clamp01(amount)
    return Qt.rgba(from.r + (to.r - from.r) * k,
                   from.g + (to.g - from.g) * k,
                   from.b + (to.b - from.b) * k,
                   from.a + (to.a - from.a) * k)
  }

  function withAlpha(color, opacity) {
    return Qt.rgba(color.r, color.g, color.b, color.a * clamp01(opacity))
  }

  // This narrower visual band mirrors the reference: seven cents is still
  // urgent, five is warming up, and the final two cents visibly turn home.
  function visualClosenessFor(value) {
    return 1 - clamp01(Math.abs(Number(value) || 0) / 8)
  }

  function traceColor(point) {
    return blend(urgent, accent, point.visualCloseness)
  }

  function sampleX(value) {
    return width / 2
      + Math.max(-50, Math.min(50, Number(value) || 0)) / 50 * markerTravel
  }

  function clearHistory() {
    pitchHistory = []
    trailCanvas.requestPaint()
  }

  function recordSample() {
    if (!hasSignal || !isFinite(cents)) return

    var now = Date.now()
    var next = pitchHistory.slice()
    next.push({
      at: now,
      cents: Math.max(-50, Math.min(50, Number(cents) || 0)),
      visualCloseness: visualClosenessFor(cents)
    })

    var cutoff = now - historyWindowMs
    while (next.length > 0 && next[0].at < cutoff) next.shift()
    if (next.length > maxHistoryPoints)
      next = next.slice(next.length - maxHistoryPoints)

    pitchHistory = next
    trailCanvas.requestPaint()
  }

  function pruneHistory(now) {
    if (pitchHistory.length === 0) return
    var cutoff = now - historyWindowMs
    var first = 0
    while (first < pitchHistory.length && pitchHistory[first].at < cutoff)
      first++
    if (first > 0) pitchHistory = pitchHistory.slice(first)
  }

  Canvas {
    id: grid
    anchors.fill: parent
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      ctx.strokeStyle = Qt.rgba(root.foreground.r, root.foreground.g,
                                root.foreground.b, 0.08)
      ctx.lineWidth = 1

      var step = Style.space(28)
      for (var x = root.width / 2 % step; x < root.width; x += step) {
        ctx.beginPath()
        ctx.moveTo(Math.round(x) + 0.5, Style.space(18))
        ctx.lineTo(Math.round(x) + 0.5, root.height - Style.space(20))
        ctx.stroke()
      }
      for (var y = Style.space(28); y < root.height - Style.space(18); y += step) {
        ctx.beginPath()
        ctx.moveTo(0, Math.round(y) + 0.5)
        ctx.lineTo(root.width, Math.round(y) + 0.5)
        ctx.stroke()
      }

      ctx.strokeStyle = Qt.rgba(root.foreground.r, root.foreground.g,
                                root.foreground.b, 0.22)
      ctx.beginPath()
      ctx.moveTo(Math.round(root.width / 2) + 0.5, Style.space(18))
      ctx.lineTo(Math.round(root.width / 2) + 0.5,
                 root.height - Style.space(20))
      ctx.stroke()
    }
  }

  // As the pitch reaches centre this grows from a faint guide into the solid
  // confirmation rail seen in the reference animation.
  Rectangle {
    id: centerRail
    anchors.horizontalCenter: parent.horizontalCenter
    y: 0
    width: Math.max(1, Style.space(root.locked ? 3 : 2))
    height: root.trailBottom + Style.space(2)
    color: root.accent
    opacity: root.hasSignal
      ? (root.locked ? 1 : root.clamp01((root.visualCloseness - 0.45) / 0.55) * 0.82)
      : Math.max(root.pitchHistory.length > 0 ? 0.22 : 0,
                 root.hearingInput ? root.activity * 0.32 : 0)

    Behavior on opacity { NumberAnimation { duration: 140 } }
    Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
  }

  // Every short segment owns its colour and age fade, which preserves the
  // red-to-accent convergence gradient instead of tinting the entire trail by
  // the latest reading.
  Canvas {
    id: trailCanvas
    anchors.fill: parent

    onPaint: {
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      if (root.pitchHistory.length < 2) return

      var now = Date.now()
      var span = Math.max(1, root.trailBottom - root.trailTop)
      ctx.lineCap = "round"
      ctx.lineJoin = "round"

      for (var i = 1; i < root.pitchHistory.length; i++) {
        var older = root.pitchHistory[i - 1]
        var newer = root.pitchHistory[i]
        var olderAge = now - older.at
        var newerAge = now - newer.at
        if (newerAge > root.historyWindowMs || olderAge < 0) continue

        var olderY = root.trailTop
          + root.clamp01(olderAge / root.historyWindowMs) * span
        var newerY = root.trailTop
          + root.clamp01(newerAge / root.historyWindowMs) * span
        var freshness = 1 - root.clamp01((olderAge + newerAge)
                                        / (2 * root.historyWindowMs))
        var point = {
          visualCloseness: (older.visualCloseness + newer.visualCloseness) / 2
        }
        var segmentColor = root.traceColor(point)

        ctx.strokeStyle = root.withAlpha(segmentColor, 0.12 + freshness * 0.18)
        ctx.lineWidth = Math.max(3, Style.space(5))
        ctx.beginPath()
        ctx.moveTo(root.sampleX(older.cents), olderY)
        ctx.lineTo(root.sampleX(newer.cents), newerY)
        ctx.stroke()

        ctx.strokeStyle = root.withAlpha(segmentColor, 0.32 + freshness * 0.68)
        ctx.lineWidth = Math.max(1, Style.space(2))
        ctx.beginPath()
        ctx.moveTo(root.sampleX(older.cents), olderY)
        ctx.lineTo(root.sampleX(newer.cents), newerY)
        ctx.stroke()
      }
    }
  }

  Text {
    anchors.left: parent.left
    anchors.leftMargin: Style.space(18)
    anchors.top: parent.top
    anchors.topMargin: Style.space(18)
    text: "♭"
    color: root.muted
    font.family: root.fontFamily
    font.pixelSize: Style.font.display
  }

  Text {
    anchors.right: parent.right
    anchors.rightMargin: Style.space(18)
    anchors.top: parent.top
    anchors.topMargin: Style.space(18)
    text: "♯"
    color: root.muted
    font.family: root.fontFamily
    font.pixelSize: Style.font.display
  }

  Item {
    id: marker
    x: root.markerX - width / 2
    y: root.markerCenterY - height / 2
    width: Style.space(42)
    height: Style.space(42)
    opacity: root.hasRecentPitch ? 1 : 0
    scale: root.locked ? 1.04
      : (root.hearingInput ? 0.82 + root.activity * 0.18 : 1)

    Behavior on opacity { NumberAnimation { duration: 120 } }
    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

    BorderSurface {
      id: currentBubble
      anchors.fill: parent
      radius: Style.cornerRadius
      color: Color.popups.background
      borderSpec: Border.flat(
        !root.hasSignal ? root.muted : (root.locked ? root.accent : root.stateColor),
        Math.max(root.locked ? 2 : 1, Style.normalBorderWidth))

      Text {
        anchors.centerIn: parent
        visible: root.hasSignal
        text: root.locked ? "\u2713"
          : ((root.displayCents > 0 ? "+" : "") + root.displayCents.toFixed(0))
        textFormat: Text.PlainText
        color: root.locked ? root.accent : root.stateColor
        font.family: root.fontFamily
        font.pixelSize: Style.font.heading
        font.bold: true
      }

      // Hold progress grows along the bottom edge before the number morphs to
      // its checkmark. With square themes it remains a square underline.
      Rectangle {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        width: parent.width * root.clamp01(root.lockProgress)
        height: Math.max(2, Style.space(3))
        visible: root.lockProgress > 0 && !root.locked
        color: root.accent
        radius: Style.cornerRadius > 0 ? height / 2 : 0

        Behavior on width {
          NumberAnimation { duration: 80; easing.type: Easing.OutCubic }
        }
      }
    }
  }

  Item {
    id: directionPill
    readonly property bool pointsRight: root.displayCents < 0
    readonly property real preferredX: pointsRight
      ? marker.x + marker.width + Style.space(8)
      : marker.x - width - Style.space(8)
    x: Math.max(Style.space(48),
                Math.min(root.width - width - Style.space(48), preferredX))
    anchors.verticalCenter: marker.verticalCenter
    width: directionLabel.implicitWidth + Style.space(16)
    height: Style.space(24)
    opacity: root.hasSignal && !root.inTune ? 1 : 0
    visible: opacity > 0

    Behavior on x { NumberAnimation { duration: 80; easing.type: Easing.OutCubic } }
    Behavior on opacity { NumberAnimation { duration: 120 } }

    BorderSurface {
      anchors.fill: parent
      radius: Style.cornerRadius
      color: Style.normalFillFor(root.foreground, root.accent)
      borderSpec: Border.controlSpec("normal", root.foreground, root.accent)
    }

    Text {
      id: directionLabel
      anchors.centerIn: parent
      text: directionPill.pointsRight ? "TUNE UP" : "TUNE DOWN"
      textFormat: Text.PlainText
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.letterSpacing: 0.4
    }
  }

  BorderSurface {
    id: noteBadge
    anchors.horizontalCenter: parent.horizontalCenter
    y: root.trailBottom - height / 2
    width: noteLabel.implicitWidth + Style.space(16)
    height: Style.space(28)
    visible: root.hasSignal
    radius: Style.cornerRadius
    color: Color.popups.background
    borderSpec: Border.flat(Util.alpha(root.foreground, 0.22),
                            Math.max(1, Style.normalBorderWidth))

    Text {
      id: noteLabel
      anchors.centerIn: parent
      text: root.note + (root.octave > 0 ? root.octave : "")
      textFormat: Text.PlainText
      color: root.locked ? root.accent : root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.heading
      font.bold: true
    }
  }

  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Style.space(4)
    text: root.hasSignal ? root.frequency.toFixed(1) + " HZ"
      : (root.hearingInput ? "HEARING INPUT" : "LISTENING FOR PITCH")
    textFormat: Text.PlainText
    color: root.muted
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    font.letterSpacing: 0.8
  }

  Timer {
    id: historyTimer
    interval: 33
    repeat: true
    running: root.visible && (root.hasSignal || root.pitchHistory.length > 0)
    onTriggered: {
      if (root.hasSignal) root.recordSample()
      else {
        root.pruneHistory(Date.now())
        trailCanvas.requestPaint()
      }
    }
  }

  onStringIndexChanged: {
    // Losing a note reports -1. Keep the existing trace alive so it can age
    // out naturally; clearing here made the needle disappear between plucks.
    // Only a real hand-off to another string starts a fresh history.
    if (root.stringIndex < 0) return
    if (root.historyStringIndex >= 0
        && root.stringIndex !== root.historyStringIndex)
      root.clearHistory()
    root.historyStringIndex = root.stringIndex
  }
  onForegroundChanged: {
    grid.requestPaint()
    trailCanvas.requestPaint()
  }
  onAccentChanged: trailCanvas.requestPaint()
  onUrgentChanged: trailCanvas.requestPaint()
  onWidthChanged: trailCanvas.requestPaint()
  onHeightChanged: trailCanvas.requestPaint()
}
