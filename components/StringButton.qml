import QtQuick
import qs.Commons
import qs.Ui

// A tuner target is a first-class Quattro control, not a permanently round
// decoration. Button supplies the theme's fill, borders, cursor state, and
// Style.cornerRadius (including a true square when rounding is zero).
Button {
  id: root

  required property string note
  property int stringIndex: -1
  // Confirmed in tune this session — the peg keeps its mark once you move on.
  property bool tuned: false

  signal targetPressed(int stringIndex)

  width: Style.space(52)
  height: Style.space(52)
  text: root.note
  bordered: true
  focusable: false
  horizontalPadding: 0
  verticalPadding: 0
  fontSize: Style.font.heading
  radius: Style.cornerRadius

  onClicked: root.targetPressed(root.stringIndex)

  Text {
    visible: root.tuned
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.rightMargin: Style.space(5)
    anchors.topMargin: Style.space(3)
    text: "\u2713"
    textFormat: Text.PlainText
    color: Style.selectedStateColor(root.foreground, root.accent)
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    font.bold: true
  }
}
