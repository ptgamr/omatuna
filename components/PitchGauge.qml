import QtQuick
import qs.Commons
import qs.Ui

Item {
  id: root

  property real cents: 0
  property bool hasSignal: false
  property bool inTune: false
  property string note: "–"
  property real frequency: 0
  property color accent: Color.accent
  property color foreground: Color.popups.text
  property color muted: Util.alpha(Color.popups.text, 0.55)
  property string fontFamily: Style.font.family

  readonly property real markerTravel: Math.max(0, width / 2 - Style.space(58))
  readonly property real markerX: width / 2
    + Math.max(-50, Math.min(50, cents)) / 50 * markerTravel
  readonly property color stateColor: inTune
    ? Style.selectedStateColor(foreground, accent)
    : foreground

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
      NumberAnimation { duration: 105; easing.type: Easing.OutCubic }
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
          text: (root.cents > 0 ? "+" : "") + root.cents.toFixed(0) + "¢"
          textFormat: Text.PlainText
          color: root.stateColor
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }
      }
    }

    Rectangle {
      anchors.top: readout.bottom
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.max(1, Style.space(2))
      height: Style.space(14)
      color: root.stateColor
      radius: Style.cornerRadius > 0 ? width / 2 : 0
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
