import QtQuick
import qs.Commons
import qs.Ui

Item {
  id: root

  property real cents: 0
  property bool hasSignal: false
  property bool inTune: false
  // 0 well away from the target, 1 on it.
  property real closeness: 0
  // 0..1 while a reading is being held inside the in-tune band; `locked` once
  // it has been held long enough to count.
  property real lockProgress: 0
  property bool locked: false
  property string note: "–"
  property real frequency: 0
  property color accent: Color.accent
  property color foreground: Color.popups.text
  property color muted: Util.alpha(Color.popups.text, 0.55)
  property string fontFamily: Style.font.family

  // The needle and the cents readout are driven from one animated value so
  // they always agree; animating only the needle made the number jump ahead.
  property real displayCents: cents
  Behavior on displayCents {
    NumberAnimation { duration: 80; easing.type: Easing.OutCubic }
  }
  property real displayCloseness: hasSignal ? closeness : 0
  Behavior on displayCloseness {
    NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
  }

  function blend(from, to, amount) {
    var k = Math.max(0, Math.min(1, amount))
    return Qt.rgba(from.r + (to.r - from.r) * k,
                   from.g + (to.g - from.g) * k,
                   from.b + (to.b - from.b) * k,
                   from.a + (to.a - from.a) * k)
  }

  readonly property real markerTravel: Math.max(0, width / 2 - Style.space(58))
  readonly property real markerX: width / 2
    + Math.max(-50, Math.min(50, displayCents)) / 50 * markerTravel
  readonly property color tunedColor: Style.selectedStateColor(foreground, accent)
  // Converging is visible as colour, not only as a number, so the last few
  // cents can be found without reading the display. The gradient runs to the
  // accent rather than to the selected-state colour: themes are free to leave
  // `selected-color` as `foreground` and carry selection on the fill instead,
  // which would make the whole gradient invisible.
  readonly property color stateColor: !hasSignal ? muted
    : blend(foreground, accent, displayCloseness)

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
        ctx.moveTo(Math.round(x) + 0.5, Style.space(32))
        ctx.lineTo(Math.round(x) + 0.5, root.height - Style.space(24))
        ctx.stroke()
      }
      for (var y = Style.space(44); y < root.height - Style.space(22); y += step) {
        ctx.beginPath()
        ctx.moveTo(0, Math.round(y) + 0.5)
        ctx.lineTo(root.width, Math.round(y) + 0.5)
        ctx.stroke()
      }

      ctx.strokeStyle = Qt.rgba(root.foreground.r, root.foreground.g,
                                root.foreground.b, 0.25)
      ctx.beginPath()
      ctx.moveTo(Math.round(root.width / 2) + 0.5, Style.space(32))
      ctx.lineTo(Math.round(root.width / 2) + 0.5,
                 root.height - Style.space(24))
      ctx.stroke()
    }
  }

  Text {
    anchors.left: parent.left
    anchors.leftMargin: Style.space(18)
    anchors.top: parent.top
    anchors.topMargin: Style.space(24)
    text: "♭"
    color: root.muted
    font.family: root.fontFamily
    font.pixelSize: Style.font.display
  }

  Text {
    anchors.right: parent.right
    anchors.rightMargin: Style.space(18)
    anchors.top: parent.top
    anchors.topMargin: Style.space(24)
    text: "♯"
    color: root.muted
    font.family: root.fontFamily
    font.pixelSize: Style.font.display
  }

  Item {
    id: marker
    x: root.markerX - width / 2
    y: Style.space(45)
    width: Style.space(70)
    height: Style.space(88)

    Behavior on x {
      NumberAnimation { duration: 80; easing.type: Easing.OutCubic }
    }

    BorderSurface {
      id: readout
      anchors.top: parent.top
      anchors.horizontalCenter: parent.horizontalCenter
      width: Style.space(68)
      height: Style.space(66)
      radius: Style.cornerRadius
      color: root.inTune
        ? Style.selectedFillFor(root.foreground, root.accent)
        : Color.popups.background
      borderSpec: Border.controlSpec(
        root.inTune ? "selected" : "normal", root.foreground, root.accent)

      Column {
        anchors.centerIn: parent
        spacing: 0

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.hasSignal ? root.note : "–"
          textFormat: Text.PlainText
          color: root.stateColor
          font.family: root.fontFamily
          font.pixelSize: Style.font.display
          font.bold: true
        }

        Text {
          visible: root.hasSignal
          anchors.horizontalCenter: parent.horizontalCenter
          text: (root.displayCents > 0 ? "+" : "")
            + root.displayCents.toFixed(0) + "¢"
          textFormat: Text.PlainText
          color: root.stateColor
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }
      }
    }

    // Fills while the reading is held inside the in-tune band, so the wait
    // before the tuner commits is visible rather than a dead pause.
    Item {
      // An underline along the card's bottom edge, clear of the readout text.
      anchors.bottom: readout.bottom
      anchors.horizontalCenter: parent.horizontalCenter
      width: readout.width
      height: Math.max(2, Style.space(3))
      clip: true
      visible: root.hasSignal && root.lockProgress > 0 && !root.locked

      Rectangle {
        width: parent.width * Math.max(0, Math.min(1, root.lockProgress))
        height: parent.height
        color: root.accent
        Behavior on width {
          NumberAnimation { duration: 80; easing.type: Easing.OutCubic }
        }
      }
    }

    Rectangle {
      anchors.top: readout.bottom
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.max(1, Style.space(root.locked ? 4 : 2))
      height: Style.space(14)
      color: root.stateColor
      radius: Style.cornerRadius > 0 ? width / 2 : 0
      Behavior on width {
        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
      }
    }
  }

  // Which way to turn the peg, placed at the needle rather than in a caption
  // elsewhere on the panel. It points at centre and fades out as you arrive.
  Text {
    id: directionArrow
    readonly property bool pointsRight: root.displayCents < 0
    readonly property real gap: Style.space(6)
    x: pointsRight ? marker.x + marker.width + gap
                   : marker.x - width - gap
    y: marker.y + (readout.height - height) / 2
    text: pointsRight ? "\u25B6" : "\u25C0"
    textFormat: Text.PlainText
    color: root.stateColor
    font.family: root.fontFamily
    font.pixelSize: Style.font.display
    opacity: root.hasSignal && !root.inTune
      ? 0.3 + 0.7 * (1 - root.displayCloseness) : 0

    Behavior on opacity {
      NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }
  }

  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Style.space(8)
    text: root.hasSignal ? root.frequency.toFixed(1) + " HZ" : "LISTENING FOR PITCH"
    textFormat: Text.PlainText
    color: root.muted
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    font.letterSpacing: 0.8
  }

  onForegroundChanged: grid.requestPaint()
}
