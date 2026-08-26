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
}
