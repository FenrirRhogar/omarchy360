pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "Ssl.js" as Ssl

// How loud the SSL 12's built-in talkback mic is on each output, or off. The
// card adds the talkback after its mixer, so faders and FOLLOW do not touch
// it; douze's `talkback` sets a gain per output side (sub 06, control 8).
// One strip per output, like the mixer: the mic first, then HP A, HP B and
// LINE 3-4 (or OUT 3 and OUT 4 while they are split on the mixer page).
Item {
  id: root

  required property Term term
  required property var douze

  readonly property bool canRoute: douze.has("talkback")
  readonly property bool talking: Ssl.monitoring(douze.st, "talk")
  readonly property real stripWidth: 104

  ColumnLayout {
    anchors.fill: parent
    spacing: 8

    RowLayout {
      Layout.fillWidth: true
      spacing: 10
      Text {
        text: "TALKBACK"
        color: root.term.accent
        font.family: root.term.font
        font.pixelSize: root.term.size
        font.bold: true
      }
      Text {
        Layout.fillWidth: true
        elide: Text.ElideRight
        text: "built-in mic · the card adds it after the mixer, so only these levels change it"
        color: root.term.dim
        font.family: root.term.font
        font.pixelSize: root.term.small
      }
    }

    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.term.dim }

    Text {
      visible: !root.canRoute
      Layout.fillWidth: true
      wrapMode: Text.WordWrap
      text: "per-output talkback needs a newer douze"
      color: root.term.urgent
      font.family: root.term.font
      font.pixelSize: root.term.small
    }

    RowLayout {
      visible: root.canRoute
      Layout.fillWidth: true
      Layout.fillHeight: true
      spacing: 6

      // The mic itself: meter and the TALK key.
      Rectangle {
        Layout.preferredWidth: root.stripWidth
        Layout.fillHeight: true
        color: "transparent"
        border.width: 1
        border.color: root.talking ? root.term.accent : root.term.dim

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: 6
          spacing: 4
          Text {
            Layout.fillWidth: true
            text: "MIC"
            color: root.term.foreground
            font.family: root.term.font
            font.pixelSize: root.term.small
            font.bold: true
          }
          Text {
            Layout.fillWidth: true
            text: "built-in"
            color: root.term.dim
            font.family: root.term.font
            font.pixelSize: root.term.small
          }
          Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.term.dim }
          TermButton {
            Layout.fillWidth: true
            term: root.term
            size: root.term.small
            text: "TALK"
            checked: root.talking
            onClicked: root.douze.api({ cmd: "mon", name: "talk", on: !root.talking })
          }
          Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.term.dim }
          LevelMeter {
            Layout.fillWidth: true
            Layout.fillHeight: true
            term: root.term
            values: Ssl.pick(root.douze.meters, Ssl.TALKBACK_METERS)
          }
        }
      }

      Repeater {
        model: Ssl.talkOuts(root.douze.st, root.douze.has("line4"))

        Rectangle {
          id: strip
          required property var modelData
          readonly property var level: Ssl.talkLevel(root.douze.st, modelData.sides)
          readonly property bool off: level === "off"

          Layout.preferredWidth: root.stripWidth
          Layout.fillHeight: true
          color: "transparent"
          border.width: 1
          border.color: strip.off ? root.term.dim : root.term.accent

          function send(db) {
            modelData.sides.forEach(s => root.douze.send("talkback:" + s,
                                    { cmd: "talkback", out: s, db: db }))
          }

          ColumnLayout {
            anchors.fill: parent
            anchors.margins: 6
            spacing: 4

            Text {
              Layout.fillWidth: true
              text: strip.modelData.label
              elide: Text.ElideRight
              color: strip.off ? root.term.dim : root.term.foreground
              font.family: root.term.font
              font.pixelSize: root.term.small
              font.bold: true
            }
            Text {
              Layout.fillWidth: true
              text: "talkback"
              color: root.term.dim
              font.family: root.term.font
              font.pixelSize: root.term.small
            }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.term.dim }

            TermButton {
              Layout.fillWidth: true
              term: root.term
              size: root.term.small
              text: strip.off ? "OFF" : "ON"
              checked: !strip.off
              onClicked: strip.send(strip.off ? 0 : "off")
            }

            DbFader {
              Layout.fillHeight: true
              Layout.alignment: Qt.AlignHCenter
              implicitWidth: 28
              enabled: !strip.off
              term: root.term
              value: strip.off ? "off" : (strip.level === undefined ? 0 : strip.level)
              dimmed: strip.off
              // Talkback runs from -60 to +12 dB: the fader's -inf end stops at -60.
              onMoved: db => strip.send(db === "off" ? -60 : Math.max(-60, Math.min(12, Number(db))))
            }

            Text {
              Layout.fillWidth: true
              horizontalAlignment: Text.AlignHCenter
              text: strip.off ? "off" : strip.level === undefined ? "card" : Number(strip.level).toFixed(1) + " dB"
              color: strip.off ? root.term.dim : root.term.foreground
              font.family: root.term.font
              font.pixelSize: root.term.small
            }
          }
        }
      }

      Item { Layout.fillWidth: true }
    }

    Text {
      visible: root.canRoute
      Layout.fillWidth: true
      wrapMode: Text.WordWrap
      text: "0 dB is the card's own level, up to +12 dB for a louder talkback (mind the headphones); off keeps it out of that output. "
          + "Tested on HP A only: the other outputs are presumed to behave the same. "
          + "OUT 3 and OUT 4 have their own strip while they are split on the mixer page. "
          + "Hold TALK (or the front-panel key) and speak to hear it."
      color: root.term.dim
      font.family: root.term.font
      font.pixelSize: root.term.small
    }
  }
}
