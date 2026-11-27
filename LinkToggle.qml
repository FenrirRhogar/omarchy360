import QtQuick
import QtQuick.Layouts

// Two jacks that slide together and fuse into one capsule when linked:
// `(3)   (4)` = two mono outputs, `(3 4)` = one stereo pair.
Item {
  id: root

  required property Term term
  property bool linked: false
  property int size: term.small

  signal toggled()

  readonly property real d: size + 6
  implicitWidth: d * 3.2 + label.implicitWidth + 10
  implicitHeight: d + 4
  readonly property real gap: root.d * 0.6

  Rectangle {
    anchors.fill: parent
    radius: height / 2
    color: mouse.containsMouse ? root.term.hover : "transparent"
  }

  Item {
    id: jacks
    anchors.verticalCenter: parent.verticalCenter
    x: 4
    width: root.d * 2.6
    height: root.d

    // The fused body, fading in as the jacks meet.
    Rectangle {
      x: left.x
      width: right.x + root.d - left.x
      height: root.d
      radius: height / 2
      color: root.term.accent
      opacity: root.linked ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: 180 } }
    }

    Rectangle {
      id: left
      width: root.d; height: root.d; radius: width / 2
      x: root.linked ? (jacks.width - 2 * root.d + 2) / 2 : 0
      color: "transparent"
      border.width: 1
      border.color: root.linked ? root.term.accent : root.term.foreground
      Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
      Text {
        anchors.centerIn: parent
        text: "3"
        color: root.linked ? root.term.background : root.term.foreground
        font.family: root.term.font
        font.pixelSize: root.size - 1
        font.bold: true
      }
    }

    Rectangle {
      id: right
      width: root.d; height: root.d; radius: width / 2
      x: root.linked ? left.x + root.d - 2 : jacks.width - root.d
      color: "transparent"
      border.width: 1
      border.color: root.linked ? root.term.accent : root.term.foreground
      Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
      Text {
        anchors.centerIn: parent
        text: "4"
        color: root.linked ? root.term.background : root.term.foreground
        font.family: root.term.font
        font.pixelSize: root.size - 1
        font.bold: true
      }
    }
  }

  Text {
    id: label
    anchors.left: jacks.right
    anchors.leftMargin: 6
    anchors.verticalCenter: parent.verticalCenter
    text: root.linked ? "STEREO" : "2 MONO"
    color: root.linked ? root.term.accent : root.term.dim
    font.family: root.term.font
    font.pixelSize: root.size
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.toggled()
  }
}
