pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window

// Standalone visual acceptance harness. A zero radius deliberately previews
// the sharp Omarchy theme case; the real plugin binds every control to
// Style.cornerRadius and follows rounded themes automatically.
Window {
  id: window
  width: 500
  height: 780
  visible: true
  color: "#101315"

  readonly property int cornerRadius: 0
  readonly property color foreground: "#eceff0"
  readonly property color muted: "#7d8388"
  readonly property color accent: "#ff5f1f"
  readonly property color urgent: "#d45d5d"
  readonly property color converging: "#ef6335"
  readonly property color surface: "#171b1e"
  readonly property color borderColor: "#53595e"

  function blend(from, to, amount) {
    var k = Math.max(0, Math.min(1, amount))
    return Qt.rgba(from.r + (to.r - from.r) * k,
                   from.g + (to.g - from.g) * k,
                   from.b + (to.b - from.b) * k,
                   from.a + (to.a - from.a) * k)
  }

  component TargetButton: Rectangle {
    required property string note
    property bool active: false
    property bool tuned: false

    width: 52
    height: 52
    radius: window.cornerRadius
    color: active ? window.foreground : window.surface
    border.width: 1
    border.color: active ? window.foreground
      : (tuned ? window.accent : window.borderColor)

    Text {
      anchors.centerIn: parent
      text: parent.note
      color: parent.active ? window.color : window.foreground
      font.family: "monospace"
      font.pixelSize: 16
      font.bold: parent.active
    }

    Text {
      visible: parent.tuned
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.rightMargin: 5
      anchors.topMargin: 3
      text: "\u2713"
      color: window.accent
      font.family: "monospace"
      font.pixelSize: 10
      font.bold: true
    }
  }

  Column {
    anchors.fill: parent

    Item {
      width: parent.width
      height: 94

      Column {
        anchors.left: parent.left
        anchors.leftMargin: 20
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3

        Text {
          text: "GUITAR TUNER"
          color: window.foreground
          font.family: "monospace"
          font.pixelSize: 16
          font.bold: true
          font.letterSpacing: 1.1
        }
        Text {
          text: "6-STRING  ·  STANDARD"
          color: window.accent
          font.family: "monospace"
          font.pixelSize: 10
          font.letterSpacing: 0.8
        }
        Text {
          text: "E2   A2   D3   G3   B3   E4"
          color: window.muted
          font.family: "monospace"
          font.pixelSize: 10
        }
      }

      Row {
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: "2 / 6 TUNED"
          color: window.muted
          font.family: "monospace"
          font.pixelSize: 10
          font.letterSpacing: 0.8
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: "AUTO"
          color: window.foreground
          font.family: "monospace"
          font.pixelSize: 10
          font.letterSpacing: 0.8
        }

        Item {
          width: 48
          height: 22
          Rectangle {
            anchors.fill: parent
            radius: window.cornerRadius > 0 ? height / 2 : 0
            color: "#412114"
            border.width: 1
            border.color: window.accent
          }
          Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 3
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            radius: window.cornerRadius > 0 ? height / 2 : 0
            color: window.accent
          }
        }
      }

      Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        height: 1
        color: "#303539"
      }
    }

    Item {
      width: parent.width
      height: 184

      Canvas {
        anchors.fill: parent
        onPaint: {
          var ctx = getContext("2d")
          ctx.clearRect(0, 0, width, height)
          ctx.strokeStyle = "#24292d"
          ctx.lineWidth = 1
          for (var x = 0; x < width; x += 28) {
            ctx.beginPath()
            ctx.moveTo(x + 0.5, 18)
            ctx.lineTo(x + 0.5, height - 20)
            ctx.stroke()
          }
          for (var y = 28; y < height - 18; y += 28) {
            ctx.beginPath()
            ctx.moveTo(0, y + 0.5)
            ctx.lineTo(width, y + 0.5)
            ctx.stroke()
          }
          ctx.strokeStyle = "#555b60"
          ctx.beginPath()
          ctx.moveTo(width / 2 + 0.5, 18)
          ctx.lineTo(width / 2 + 0.5, height - 20)
          ctx.stroke()
        }
      }

      Rectangle {
        x: parent.width / 2 - width / 2
        y: 0
        width: 2
        height: 150
        color: window.accent
        opacity: 0.52
      }

      Canvas {
        anchors.fill: parent
        onPaint: {
          var ctx = getContext("2d")
          var points = [
            { x: 198, y: 147, near: 0.00 },
            { x: 204, y: 135, near: 0.04 },
            { x: 201, y: 123, near: 0.08 },
            { x: 208, y: 112, near: 0.14 },
            { x: 213, y: 101, near: 0.22 },
            { x: 217, y: 90, near: 0.30 },
            { x: 221, y: 80, near: 0.38 },
            { x: 228, y: 70, near: 0.46 },
            { x: 231, y: 60, near: 0.52 },
            { x: 236, y: 51, near: 0.58 },
            { x: 238, y: 44, near: 0.63 }
          ]

          ctx.lineCap = "round"
          ctx.lineJoin = "round"
          for (var i = 1; i < points.length; i++) {
            var older = points[i - 1]
            var newer = points[i]
            var shade = window.blend(window.urgent, window.accent,
                                     (older.near + newer.near) / 2)
            ctx.strokeStyle = Qt.rgba(shade.r, shade.g, shade.b, 0.2)
            ctx.lineWidth = 5
            ctx.beginPath()
            ctx.moveTo(older.x, older.y)
            ctx.lineTo(newer.x, newer.y)
            ctx.stroke()

            ctx.strokeStyle = shade
            ctx.lineWidth = 2
            ctx.beginPath()
            ctx.moveTo(older.x, older.y)
            ctx.lineTo(newer.x, newer.y)
            ctx.stroke()
          }
        }
      }

      Text {
        anchors.left: parent.left
        anchors.leftMargin: 18
        anchors.top: parent.top
        anchors.topMargin: 18
        text: "♭"
        color: window.muted
        font.pixelSize: 24
      }
      Text {
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.top: parent.top
        anchors.topMargin: 18
        text: "♯"
        color: window.muted
        font.pixelSize: 24
      }

      Rectangle {
        id: pitchReadout
        x: 238 - width / 2
        y: 44 - height / 2
        width: 58
        height: 58
        radius: window.cornerRadius
        color: window.surface
        border.width: 1
        border.color: window.converging

        Text {
          anchors.centerIn: parent
          text: "-3"
          color: window.converging
          font.family: "monospace"
          font.pixelSize: 16
          font.bold: true
        }

        Rectangle {
          anchors.left: parent.left
          anchors.bottom: parent.bottom
          width: parent.width * 0.62
          height: 3
          color: window.accent
        }
      }

      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 134
        width: 42
        height: 28
        radius: window.cornerRadius
        color: window.surface
        border.width: 1
        border.color: window.borderColor

        Text {
          anchors.centerIn: parent
          text: "D3"
          color: window.foreground
          font.family: "monospace"
          font.pixelSize: 16
          font.bold: true
        }
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 4
        text: "146.6 HZ"
        color: window.muted
        font.family: "monospace"
        font.pixelSize: 10
        font.letterSpacing: 0.8
      }
    }

    Item {
      width: parent.width
      height: 74

      Rectangle {
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        anchors.topMargin: 7
        anchors.bottomMargin: 9
        radius: window.cornerRadius
        color: window.surface
        border.width: 1
        border.color: window.borderColor

        Column {
          anchors.left: parent.left
          anchors.leftMargin: 14
          anchors.verticalCenter: parent.verticalCenter
          spacing: 2
          Text {
            text: "HOLD IT"
            color: window.accent
            font.family: "monospace"
            font.pixelSize: 10
            font.bold: true
            font.letterSpacing: 0.9
          }
          Text {
            text: "D is in tune"
            color: window.foreground
            font.family: "monospace"
            font.pixelSize: 12
          }
        }

        Column {
          anchors.right: parent.right
          anchors.rightMargin: 14
          anchors.verticalCenter: parent.verticalCenter
          spacing: 5
          Text {
            anchors.right: parent.right
            text: "D3  ·  -3 CENTS"
            color: window.muted
            font.family: "monospace"
            font.pixelSize: 10
          }
          Item {
            width: 92
            height: 3
            Rectangle { anchors.fill: parent; color: "#272c30" }
            Rectangle { width: 54; height: parent.height; color: window.accent }
          }
        }
      }
    }

    Item {
      width: parent.width - 40
      height: 380
      anchors.horizontalCenter: parent.horizontalCenter

      Image {
        id: previewInstrument
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: 300
        source: Qt.resolvedUrl("../assets/guitar-headstock.png")
        fillMode: Image.PreserveAspectFit
        verticalAlignment: Image.AlignTop
        smooth: true
        mipmap: true
      }

      Rectangle {
        x: previewInstrument.x + 32
        y: 65
        width: 44
        height: 34
        z: previewInstrument.z + 1
        radius: height / 2
        color: Qt.rgba(window.foreground.r, window.foreground.g,
                       window.foreground.b, 0.24)
        border.width: 0
      }

      TargetButton { x: 0; y: 56; note: "D"; active: true }
      TargetButton { x: 0; y: 132; note: "A"; tuned: true }
      TargetButton { x: 0; y: 208; note: "E"; tuned: true }
      TargetButton { x: parent.width - width; y: 56; note: "G" }
      TargetButton { x: parent.width - width; y: 132; note: "B" }
      TargetButton { x: parent.width - width; y: 208; note: "E" }
    }

    Item {
      width: parent.width
      height: 44
      Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        height: 1
        color: "#303539"
      }
      Text {
        anchors.centerIn: parent
        text: "A  AUTO     1–6  STRING     C  RESET     R  RETRY     ESC  CLOSE"
        color: window.muted
        font.family: "monospace"
        font.pixelSize: 10
        font.letterSpacing: 0.5
      }
    }
  }

  Timer {
    interval: 700
    running: true
    onTriggered: window.contentItem.grabToImage(function(result) {
      result.saveToFile("docs/omatuna-preview.png")
      Qt.quit()
    })
  }
}
