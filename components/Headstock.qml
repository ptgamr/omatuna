pragma ComponentBehavior: Bound

import QtQuick

Item {
  id: root

  property int activeIndex: -1
  property int selectedIndex: 0
  property bool autoMode: true
  property color accent: "#18d6ad"
  property color foreground: "#f4f4f4"
  property color muted: "#8d9097"
  property color idleFill: "#303238"
  property string fontFamily: "sans-serif"

  signal stringPressed(int stringIndex)

  readonly property var stringNotes: ["E", "A", "D", "G", "B", "E"]

  Canvas {
    id: drawing
    anchors.centerIn: parent
    width: Math.min(parent.width - 120, 290)
    height: parent.height

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      var cx = width / 2

      // Neck behind the headstock.
      var neck = ctx.createLinearGradient(cx - 40, 0, cx + 40, 0)
      neck.addColorStop(0, "#30140b")
      neck.addColorStop(0.48, "#6b2d15")
      neck.addColorStop(1, "#281009")
      ctx.fillStyle = neck
      ctx.fillRect(cx - 42, height - 105, 84, 108)

      // Broad, softly shouldered headstock inspired by the reference image.
      ctx.beginPath()
      ctx.moveTo(cx - 45, height - 88)
      ctx.bezierCurveTo(cx - 61, height - 126, cx - 77, 91, cx - 91, 58)
      ctx.bezierCurveTo(cx - 69, 54, cx - 69, 23, cx - 51, 18)
      ctx.bezierCurveTo(cx - 20, 7, cx + 20, 7, cx + 51, 18)
      ctx.bezierCurveTo(cx + 69, 23, cx + 69, 54, cx + 91, 58)
      ctx.bezierCurveTo(cx + 77, 91, cx + 61, height - 126, cx + 45, height - 88)
      ctx.lineTo(cx + 42, height - 72)
      ctx.lineTo(cx - 42, height - 72)
      ctx.closePath()

      var wood = ctx.createLinearGradient(cx - 95, 0, cx + 95, 0)
      wood.addColorStop(0, "#5b210d")
      wood.addColorStop(0.30, "#9d4820")
      wood.addColorStop(0.52, "#6f2b12")
      wood.addColorStop(0.78, "#9f4a20")
      wood.addColorStop(1, "#4d1b0b")
      ctx.fillStyle = wood
      ctx.fill()
      ctx.lineWidth = 5
      ctx.strokeStyle = "#eee7dc"
      ctx.stroke()
      ctx.lineWidth = 1
      ctx.strokeStyle = "#7d3a1b"
      ctx.stroke()

      // A few restrained grain lines keep this dimensional without a bitmap.
      ctx.globalAlpha = 0.22
      ctx.strokeStyle = "#24100a"
      for (var grain = -55; grain <= 55; grain += 14) {
        ctx.beginPath()
        ctx.moveTo(cx + grain, 26)
        ctx.bezierCurveTo(cx + grain + 6, 92, cx + grain - 6, 180, cx + grain + 2, height - 78)
        ctx.stroke()
      }
      ctx.globalAlpha = 1

      // Nut.
      ctx.fillStyle = "#e9e3d8"
      ctx.fillRect(cx - 42, height - 88, 84, 7)
      ctx.strokeStyle = "#756e67"
      ctx.strokeRect(cx - 42, height - 88, 84, 7)

      var pegY = [84, 146, 208]
      var pegGradient = ctx.createLinearGradient(0, 0, 0, 30)
      pegGradient.addColorStop(0, "#eef1ef")
      pegGradient.addColorStop(0.45, "#7e8588")
      pegGradient.addColorStop(1, "#202528")
      for (var side = -1; side <= 1; side += 2) {
        for (var row = 0; row < 3; row++) {
          var px = cx + side * 77
          var py = pegY[row]
          ctx.strokeStyle = "#b7b9b7"
          ctx.lineWidth = 4
          ctx.beginPath()
          ctx.moveTo(px, py)
          ctx.lineTo(px + side * 25, py)
          ctx.stroke()
          ctx.fillStyle = pegGradient
          ctx.beginPath()
          ctx.ellipse(px + side * 32, py, 15, 23, 0, 0, Math.PI * 2)
          ctx.fill()
          ctx.strokeStyle = "#3a3e40"
          ctx.lineWidth = 2
          ctx.stroke()
          ctx.fillStyle = "#d7d9d8"
          ctx.beginPath()
          ctx.arc(px, py, 8, 0, Math.PI * 2)
          ctx.fill()
        }
      }

      // Six strings: low E/A/D to the left, G/B/high E to the right.
      for (var index = 0; index < 6; index++) {
        var leftSide = index < 3
        var rowIndex = leftSide ? 2 - index : index - 3
        var targetX = cx + (leftSide ? -77 : 77)
        var targetY = pegY[rowIndex]
        var nutX = cx + (index - 2.5) * 10
        ctx.strokeStyle = index === root.activeIndex ? root.accent
          : (index < 3 ? "#a9acac" : "#d1d2d0")
        ctx.lineWidth = index === root.activeIndex ? 2.8 : (2.4 - index * 0.22)
        ctx.beginPath()
        ctx.moveTo(nutX, height)
        ctx.lineTo(nutX, height - 84)
        ctx.lineTo(targetX, targetY)
        ctx.stroke()
      }
    }
  }

  // Note placement matches the physical three-a-side tuner arrangement.
  Repeater {
    model: [2, 1, 0]
    delegate: StringButton {
      required property int index
      required property int modelData
      x: 0
      y: 58 + index * 64
      note: root.stringNotes[modelData]
      stringIndex: modelData
      active: root.activeIndex === modelData
      selected: !root.autoMode && root.selectedIndex === modelData
      accent: root.accent
      foreground: root.foreground
      idleFill: root.idleFill
      fontFamily: root.fontFamily
      onPressed: function(value) { root.stringPressed(value) }
    }
  }

  Repeater {
    model: [3, 4, 5]
    delegate: StringButton {
      required property int index
      required property int modelData
      x: root.width - width
      y: 58 + index * 64
      note: root.stringNotes[modelData]
      stringIndex: modelData
      active: root.activeIndex === modelData
      selected: !root.autoMode && root.selectedIndex === modelData
      accent: root.accent
      foreground: root.foreground
      idleFill: root.idleFill
      fontFamily: root.fontFamily
      onPressed: function(value) { root.stringPressed(value) }
    }
  }

  onActiveIndexChanged: drawing.requestPaint()
  onAccentChanged: drawing.requestPaint()
}
