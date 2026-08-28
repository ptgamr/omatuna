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
  text: ""
  bordered: true
  focusable: false
  horizontalPadding: 0
  verticalPadding: 0
  fontSize: Style.font.heading
  radius: Style.cornerRadius
  scale: root.active ? 1.06 : 1
  color: root.active ? root.foreground
    : (root.hot
      ? Style.hoverFillFor(root.foreground, root.accent)
      : root.selected
      ? Style.selectedFillFor(root.foreground, root.accent)
      : Style.normalFillFor(root.foreground, root.accent))
  borderSpec: root.active
    ? Border.flat(root.foreground, Math.max(1, Style.normalBorderWidth))
    : (root.hot
      ? Border.controlSpec("hover-cursor", root.foreground, root.accent)
      : root.tuned
      ? Border.flat(root.accent, Math.max(1, Style.normalBorderWidth))
      : Border.controlSpec(root.selected ? "selected" : "normal",
                           root.foreground, root.accent))

  Behavior on scale {
    NumberAnimation { duration: 150; easing.type: Easing.OutBack }
  }

  onClicked: root.targetPressed(root.stringIndex)

  Text {
    anchors.centerIn: parent
    text: root.note
    textFormat: Text.PlainText
    color: root.active ? Color.popups.background
      : (root.selected ? root.accent : root.foreground)
    font.family: Style.font.family
    font.pixelSize: Style.font.heading
    font.bold: root.active || root.selected
  }

  Text {
    visible: root.tuned
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.rightMargin: Style.space(5)
    anchors.topMargin: Style.space(3)
    text: "\u2713"
    textFormat: Text.PlainText
    color: root.active ? Color.popups.background : root.accent
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    font.bold: true
  }
}
