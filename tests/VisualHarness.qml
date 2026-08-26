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
  readonly property color surface: "#171b1e"
  readonly property color borderColor: "#53595e"

  component TargetButton: Rectangle {
    required property string note
    property bool active: false

    width: 52
    height: 52
    radius: window.cornerRadius
    color: active ? "#412114" : window.surface
    border.width: 1
    border.color: active ? window.accent : window.borderColor

    Text {
      anchors.centerIn: parent
      text: parent.note
      color: parent.active ? window.accent : window.foreground
      font.family: "monospace"
      font.pixelSize: 16
      font.bold: parent.active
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
        spacing: 8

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
            ctx.moveTo(x + 0.5, 32)
            ctx.lineTo(x + 0.5, height - 24)
            ctx.stroke()
          }
          for (var y = 44; y < height - 22; y += 28) {
            ctx.beginPath()
            ctx.moveTo(0, y + 0.5)
            ctx.lineTo(width, y + 0.5)
            ctx.stroke()
          }
          ctx.strokeStyle = "#555b60"
          ctx.beginPath()
          ctx.moveTo(width / 2 + 0.5, 32)
          ctx.lineTo(width / 2 + 0.5, height - 24)
          ctx.stroke()
        }
      }

      Text {
        anchors.left: parent.left
        anchors.leftMargin: 18
        anchors.top: parent.top
        anchors.topMargin: 24
        text: "♭"
        color: window.muted
        font.pixelSize: 24
      }
      Text {
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.top: parent.top
        anchors.topMargin: 24
        text: "♯"
        color: window.muted
        font.pixelSize: 24
      }

      Rectangle {
        x: parent.width / 2 - width / 2 - 18
        y: 45
        width: 68
        height: 66
        radius: window.cornerRadius
        color: window.surface
        border.width: 1
        border.color: window.borderColor

        Column {
          anchors.centerIn: parent
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "A"
            color: window.foreground
            font.family: "monospace"
            font.pixelSize: 24
            font.bold: true
          }
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "-7¢"
            color: window.foreground
            font.family: "monospace"
            font.pixelSize: 10
          }
        }
      }

      Rectangle {
        x: parent.width / 2 - 19
        y: 111
        width: 2
        height: 14
        color: window.foreground
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        text: "109.6 HZ"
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
            text: "ADJUST"
            color: window.accent
            font.family: "monospace"
            font.pixelSize: 10
            font.bold: true
            font.letterSpacing: 0.9
          }
          Text {
            text: "Tune up"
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
            text: "A2  ·  -7 CENTS"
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

      TargetButton { x: 0; y: 56; note: "D" }
      TargetButton { x: 0; y: 132; note: "A"; active: true }
      TargetButton { x: 0; y: 208; note: "E" }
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
        text: "A  AUTO     1–6  STRING     R  RETRY     ESC  CLOSE"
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
