import QtQuick
import QtQuick.Window
import "../components"

Window {
  id: window
  width: 520
  height: 700
  visible: true
  color: "#181a1c"

  readonly property color accent: "#18d6ad"
  readonly property color foreground: "#f2f3f3"
  readonly property color muted: "#85888e"

  Column {
    anchors.fill: parent

    Item {
      width: parent.width
      height: 90

      Row {
        anchors.left: parent.left
        anchors.leftMargin: 22
        anchors.top: parent.top
        anchors.topMargin: 15

        Text { text: "oma"; color: window.foreground; font.pixelSize: 31; font.bold: true }
        Text { text: "tuna"; color: window.accent; font.pixelSize: 31; font.bold: true }
      }

      Text {
        anchors.left: parent.left
        anchors.leftMargin: 22
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        text: "GUITAR · 6 STRING\nSTANDARD  ·  E  A  D  G  B  E"
        color: window.foreground
        font.pixelSize: 11
        lineHeight: 1.25
      }

      Row {
        anchors.right: parent.right
        anchors.rightMargin: 22
        anchors.top: parent.top
        anchors.topMargin: 24
        spacing: 9

        Text { anchors.verticalCenter: parent.verticalCenter; text: "AUTO"; color: window.foreground; font.pixelSize: 11 }
        Rectangle {
          width: 52
          height: 28
          radius: 14
          color: window.accent
          Rectangle { anchors.right: parent.right; anchors.rightMargin: 3; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; radius: 11; color: "#f8fbfa" }
        }
      }
    }

    PitchGauge {
      width: parent.width
      height: 190
      cents: -7
      hasSignal: true
      note: "A"
      frequency: 109.6
      accent: window.accent
      foreground: window.foreground
      muted: window.muted
      gridColor: "#292c2f"
    }

    Item {
      width: parent.width
      height: 62
      Rectangle {
        anchors.centerIn: parent
        width: 250
        height: 46
        radius: 23
        color: "#303238"
        Text { anchors.centerIn: parent; text: "Tune up"; color: window.foreground; font.pixelSize: 15 }
      }
    }

    Headstock {
      width: parent.width - 36
      height: 315
      anchors.horizontalCenter: parent.horizontalCenter
      activeIndex: 1
      accent: window.accent
      foreground: window.foreground
      muted: window.muted
      idleFill: "#303238"
    }
  }

  Timer {
    interval: 600
    running: true
    onTriggered: window.contentItem.grabToImage(function(result) {
      result.saveToFile("docs/omatuna-preview.png")
      Qt.quit()
    })
  }
}
