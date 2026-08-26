import QtQuick

Item {
  id: root

  property real cents: 0
  property bool hasSignal: false
  property bool inTune: false
  property string note: "–"
  property real frequency: 0
  property color accent: "#18d6ad"
  property color foreground: "#f4f4f4"
  property color muted: "#92949c"
  property color gridColor: "#2b2d31"
  property string fontFamily: "sans-serif"

  readonly property real markerTravel: Math.max(0, width / 2 - 58)
  readonly property real markerX: width / 2 + Math.max(-50, Math.min(50, cents)) / 50 * markerTravel
  readonly property color markerColor: inTune ? accent : foreground

  Canvas {
    id: grid
    anchors.fill: parent
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      ctx.strokeStyle = root.gridColor
      ctx.lineWidth = 1

      var step = 28
      for (var x = root.width / 2 % step; x < root.width; x += step) {
        ctx.beginPath()
        ctx.moveTo(Math.round(x) + 0.5, 34)
        ctx.lineTo(Math.round(x) + 0.5, root.height)
        ctx.stroke()
      }
      for (var y = 42; y < root.height; y += step) {
        ctx.beginPath()
        ctx.moveTo(0, Math.round(y) + 0.5)
        ctx.lineTo(root.width, Math.round(y) + 0.5)
        ctx.stroke()
      }

      ctx.strokeStyle = Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.18)
      ctx.beginPath()
      ctx.moveTo(root.width / 2 + 0.5, 34)
      ctx.lineTo(root.width / 2 + 0.5, root.height)
      ctx.stroke()
    }
  }

  Text {
    anchors.left: parent.left
    anchors.leftMargin: 18
    anchors.top: parent.top
    anchors.topMargin: 28
    text: "♭"
    color: root.muted
    font.family: root.fontFamily
    font.pixelSize: 34
  }

  Text {
    anchors.right: parent.right
    anchors.rightMargin: 18
    anchors.top: parent.top
    anchors.topMargin: 28
    text: "♯"
    color: root.muted
    font.family: root.fontFamily
    font.pixelSize: 31
  }

  Item {
    id: marker
    x: root.markerX - width / 2
    y: 48
    width: 78
    height: 98

    Behavior on x {
      NumberAnimation { duration: 105; easing.type: Easing.OutCubic }
    }

    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      width: 76
      height: 76
      radius: 38
      color: root.inTune ? root.accent : "transparent"
      border.width: 3
      border.color: root.markerColor

      Behavior on color { ColorAnimation { duration: 140 } }

      Column {
        anchors.centerIn: parent
        spacing: -2

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.hasSignal ? root.note : ""
          textFormat: Text.PlainText
          color: root.inTune ? "#101315" : root.foreground
          font.family: root.fontFamily
          font.pixelSize: 29
          font.bold: true
        }

        Text {
          visible: root.hasSignal
          anchors.horizontalCenter: parent.horizontalCenter
          text: Math.abs(root.cents).toFixed(0) + "¢"
          textFormat: Text.PlainText
          color: root.inTune ? "#101315" : root.muted
          font.family: root.fontFamily
          font.pixelSize: 10
        }
      }
    }

    Canvas {
      id: markerTip
      anchors.horizontalCenter: parent.horizontalCenter
      y: 73
      width: 18
      height: 15
      onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        ctx.fillStyle = root.markerColor
        ctx.beginPath()
        ctx.moveTo(0, 0)
        ctx.lineTo(width, 0)
        ctx.lineTo(width / 2, height)
        ctx.closePath()
        ctx.fill()
      }
    }
  }

  onMarkerColorChanged: markerTip.requestPaint()

  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 12
    text: root.hasSignal ? root.frequency.toFixed(1) + " Hz" : "Listening for pitch"
    textFormat: Text.PlainText
    color: root.muted
    font.family: root.fontFamily
    font.pixelSize: 12
  }
}
