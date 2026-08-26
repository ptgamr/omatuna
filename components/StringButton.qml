import QtQuick

Rectangle {
  id: root

  required property string note
  property int stringIndex: -1
  property bool active: false
  property bool selected: false
  property color accent: "#18d6ad"
  property color foreground: "#f4f4f4"
  property color idleFill: "#303238"
  property string fontFamily: "sans-serif"

  signal pressed(int stringIndex)

  width: 50
  height: 50
  radius: width / 2
  color: root.active ? root.accent
                     : (mouse.containsMouse ? Qt.lighter(root.idleFill, 1.18) : root.idleFill)
  border.width: root.selected && !root.active ? 2 : 0
  border.color: root.accent
  scale: mouse.pressed ? 0.94 : 1

  Behavior on color { ColorAnimation { duration: 140 } }
  Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

  Text {
    anchors.centerIn: parent
    text: root.note
    textFormat: Text.PlainText
    color: root.active ? "#101315" : root.foreground
    font.family: root.fontFamily
    font.pixelSize: 22
    font.bold: root.active
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.pressed(root.stringIndex)
  }
}
