pragma ComponentBehavior: Bound

import QtQuick
import qs.Commons

Item {
  id: root

  property int activeIndex: -1
  property int selectedIndex: 0
  property bool autoMode: true
  // Six flags, one per string, in string order.
  property var tuned: [false, false, false, false, false, false]
  property color accent: Color.accent
  property color foreground: Color.popups.text

  signal stringPressed(int stringIndex)

  readonly property var stringNotes: ["E", "A", "D", "G", "B", "E"]
  readonly property int targetTop: Style.space(56)
  readonly property int targetStep: Style.space(76)

  component PegHighlight: Rectangle {
    required property int stringIndex
    required property int rowIndex
    required property bool leftSide

    readonly property bool highlighted: root.activeIndex === stringIndex

    x: leftSide
      ? instrument.x + Style.space(32)
      : instrument.x + instrument.width - Style.space(76)
    y: root.targetTop + rowIndex * root.targetStep + Style.space(9)
    width: Style.space(44)
    height: Style.space(34)
    z: instrument.z + 1
    // This is light cast onto a physical tuning key, not a themed control,
    // so it follows the peg's oval silhouette rather than cornerRadius.
    radius: height / 2
    color: Util.alpha(root.foreground, highlighted ? 0.24 : 0)
    border.width: 0
    opacity: highlighted ? 1 : 0
    scale: highlighted ? 1 : 0.82

    Behavior on opacity { NumberAnimation { duration: 120 } }
    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
  }

  Image {
    id: instrument
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    anchors.horizontalCenter: parent.horizontalCenter
    width: Math.min(root.width - Style.space(126), Style.space(300))
    source: Qt.resolvedUrl("../assets/guitar-headstock.png")
    sourceSize.width: 1024
    sourceSize.height: 1536
    fillMode: Image.PreserveAspectFit
    horizontalAlignment: Image.AlignHCenter
    verticalAlignment: Image.AlignTop
    smooth: true
    mipmap: true
    asynchronous: true
  }

  Repeater {
    model: [2, 1, 0]
    delegate: PegHighlight {
      required property int index
      required property int modelData
      stringIndex: modelData
      rowIndex: index
      leftSide: true
    }
  }

  Repeater {
    model: [3, 4, 5]
    delegate: PegHighlight {
      required property int index
      required property int modelData
      stringIndex: modelData
      rowIndex: index
      leftSide: false
    }
  }

  Repeater {
    model: [2, 1, 0]
    delegate: StringButton {
      required property int index
      required property int modelData
      x: 0
      y: root.targetTop + index * root.targetStep
      note: root.stringNotes[modelData]
      stringIndex: modelData
      selected: root.activeIndex === modelData
        || (!root.autoMode && root.selectedIndex === modelData)
      active: root.activeIndex === modelData
      tuned: root.tuned[modelData] === true
      accent: root.accent
      foreground: root.foreground
      onTargetPressed: function(value) { root.stringPressed(value) }
    }
  }

  Repeater {
    model: [3, 4, 5]
    delegate: StringButton {
      id: target
      required property int index
      required property int modelData
      x: root.width - target.width
      y: root.targetTop + index * root.targetStep
      note: root.stringNotes[modelData]
      stringIndex: modelData
      selected: root.activeIndex === modelData
        || (!root.autoMode && root.selectedIndex === modelData)
      active: root.activeIndex === modelData
      tuned: root.tuned[modelData] === true
      accent: root.accent
      foreground: root.foreground
      onTargetPressed: function(value) { root.stringPressed(value) }
    }
  }
}
