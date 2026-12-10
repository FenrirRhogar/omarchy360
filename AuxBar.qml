pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "Ssl.js" as Ssl

// SSL 360°'s AUX MASTER for the bus the faders are on: FOLLOW MIX 1-2, CUT,
// MONO and the bus level. On MIX 1-2 it just says where that mix goes.
// Line 3-4 are two mono outputs on the card, so with douze's `line4` each
// output gets its own FOLLOW and level (CUT and MONO stay on the pair).
Rectangle {
  id: root

  required property Term term
  required property var douze
  required property var bus          // entry of Ssl.BUSES

  readonly property var st: douze.st
  readonly property bool isMix: bus.id === "mix"
  readonly property bool canModes: douze.has("bus_modes")
  readonly property bool canLine34Mode: bus.id === "line34" && douze.has("line4") && douze.has("ui")
  readonly property bool stereoOut: canLine34Mode && Ssl.line34Stereo(st)
  readonly property var outputs: Ssl.busRows(st, bus, douze.has("line4"))
  readonly property var follows: outputs.map(o => Ssl.busMode(st, o.master, "follow"))
  readonly property int following: follows.filter(f => f === true).length

  implicitHeight: column.implicitHeight + 8
  color: "transparent"
  border.width: 1
  border.color: term.dim

  // Level an output had before it went to PHONES, so SPEAKERS can ramp back to it.
  function prevLevel(masters) {
    var v = masters.map(m => st && st.ui && st.ui.outPrev ? st.ui.outPrev[m] : undefined)
                   .filter(p => typeof p === "number")
    return v.length ? Math.min.apply(null, v) : undefined
  }

  function setRole(masters, role) {
    var roles = Object.assign({}, st && st.ui && st.ui.outRole ? st.ui.outRole : {})
    var prev = Object.assign({}, st && st.ui && st.ui.outPrev ? st.ui.outPrev : {})
    var safe = Ssl.ROLES[role].safe
    masters.forEach(m => {
      var lvl = Ssl.master(st, m)
      if (role === "phones" && lvl !== undefined && Ssl.outRole(st, m) !== "phones") prev[m] = lvl
      roles[m] = role
      if (role === "phones" && (lvl === undefined || lvl > safe))
        douze.api({ cmd: "master", bus: m, db: safe })
    })
    if (role === "phones") douze.api({ cmd: "ui", key: "outPrev", value: prev })
    douze.api({ cmd: "ui", key: "outRole", value: roles })
  }

  // One stereo output or two mono ones. Going stereo makes both jacks agree,
  // taking the quieter level, PHONES if either was, and OUT 3's FOLLOW.
  function setLine34Mode(stereo) {
    if (stereo) {
      var pair = ["line34", "line4"]
      var lv = pair.map(m => Ssl.master(st, m)).filter(x => x !== undefined)
      var phones = pair.some(m => Ssl.outRole(st, m) === "phones")
      var roles = Object.assign({}, st && st.ui && st.ui.outRole ? st.ui.outRole : {})
      pair.forEach(m => roles[m] = phones ? "phones" : "monitors")
      douze.api({ cmd: "ui", key: "outRole", value: roles })
      var f = Ssl.busMode(st, "line34", "follow") === true
      var safe = Ssl.ROLES[phones ? "phones" : "monitors"].safe
      if (f) {
        // OUT 4 is about to play the main mix: both jacks go to a safe level.
        var level = Math.min.apply(null, lv.concat([safe]))
        douze.api({ cmd: "master", bus: "line34", db: level })
        douze.followOn("line4", level)
      } else {
        if (lv.length) pair.forEach(m => douze.api({ cmd: "master", bus: m, db: Math.min.apply(null, lv) }))
        douze.api({ cmd: "bus", bus: "line4", mode: "follow", on: false })
      }
    }
    douze.api({ cmd: "ui", key: "line34Mode", value: stereo ? "stereo" : "mono" })
  }

  component ModeKey: TermButton {
    id: key
    property string mode: ""
    property string master: root.bus.master
    property var masters: [master]
    property bool show: true
    readonly property var on: Ssl.busMode(root.st, master, mode)
    visible: show && !root.isMix && root.canModes
    term: root.term
    size: root.term.small
    checked: on === true
    checkedColor: mode === "cut" ? root.term.urgent : root.term.accent
    onClicked: {
      var turningOn = key.on !== true
      // FOLLOW makes this output play the whole main mix at its own level, which
      // can be a very loud jump from a quiet cue mix: see Douze.followOn.
      if (key.mode === "follow" && turningOn)
        key.masters.forEach(m => root.douze.followOn(m, Ssl.ROLES[Ssl.outRole(root.st, m)].safe))
      else
        key.masters.forEach(m => root.douze.api({ cmd: "bus", bus: m, mode: key.mode, on: turningOn }))
    }
  }

  ColumnLayout {
    id: column
    anchors.fill: parent
    anchors.margins: 4
    anchors.leftMargin: 8
    anchors.rightMargin: 8
    spacing: 4

    RowLayout {
      Layout.fillWidth: true
      spacing: 8

      Text {
        text: root.isMix ? "MIX 1-2" : "AUX " + root.bus.name
        color: root.term.accent
        font.family: root.term.font
        font.pixelSize: root.term.small
        font.bold: true
      }

      Text {
        Layout.fillWidth: true
        elide: Text.ElideRight
        text: root.isMix
          ? "main mix → monitor outs (level and keys on the right) · HP A, HP B and LINE 3-4 copy it while FOLLOW is on"
          : !root.canModes ? "FOLLOW / CUT / MONO need a newer douze"
          : root.following === root.outputs.length ? "copies MIX 1-2 · faders below mirror it (locked)"
          : root.following > 0 ? "out " + root.outputs.filter((o, i) => root.follows[i] === true).map(o => o.label.split(" ")[1]).join(", ")
              + " copies MIX 1-2 · faders below feed the other"
          : root.follows.some(f => f === false) ? "own cue mix · faders below = sends"
          : "follow not set yet (card default)"
        color: root.following > 0 ? root.term.accent : root.term.dim
        font.family: root.term.font
        font.pixelSize: root.term.small
      }

      // On a split LINE 3-4 the outputs are independent: CUT moves to each
      // row and MONO (sum L+R) has nothing to sum. Grouped, both drive the pair.
      ModeKey {
        mode: "cut"; text: "CUT"
        show: !root.canLine34Mode || root.stereoOut
        masters: root.stereoOut ? ["line34", "line4"] : [root.bus.master]
      }
      ModeKey {
        mode: "mono"; text: "MONO"
        show: !root.canLine34Mode || root.stereoOut
        masters: root.stereoOut ? ["line34", "line4"] : [root.bus.master]
      }
      LinkToggle {
        visible: root.canLine34Mode
        term: root.term
        size: root.term.small
        linked: root.stereoOut
        onToggled: root.setLine34Mode(!root.stereoOut)
      }
    }

    // One row per output: its FOLLOW and level.
    Repeater {
      model: root.isMix ? [] : root.outputs

      RowLayout {
        id: out
        required property var modelData
        readonly property string master: modelData.master
        readonly property var masters: modelData.masters
        readonly property real level: {
          var v = masters.map(m => Ssl.master(root.st, m)).filter(x => x !== undefined)
          return v.length ? Math.max.apply(null, v) : NaN
        }
        readonly property bool phones: Ssl.outRole(root.st, modelData.master) === "phones"
        property bool confirming: false
        Layout.fillWidth: true
        spacing: 8

        // Hard limit: in PHONES mode nothing may leave the level above the
        // limit, whoever set it (slider, wheel, double-click, other GUI).
        onLevelChanged: {
          if (!phones) return
          masters.forEach(m => {
            if (Ssl.master(root.st, m) > Ssl.ROLES.phones.max)
              root.douze.api({ cmd: "master", bus: m, db: Ssl.ROLES.phones.max })
          })
        }
        onPhonesChanged: if (phones) { confirming = false; ramp.stop() }

        // SPEAKERS again: climb back to the old level 1 dB at a time.
        Timer {
          id: ramp
          property real target: 0
          property real level: 0
          interval: 250
          repeat: true
          onTriggered: {
            level = Math.min(target, level + 1)
            out.masters.forEach(m => root.douze.api({ cmd: "master", bus: m, db: level }))
            if (level >= target) stop()
          }
        }

        Text {
          visible: !!out.modelData.label
          Layout.preferredWidth: root.term.small * 4
          text: out.modelData.label
          color: root.term.foreground
          font.family: root.term.font
          font.pixelSize: root.term.small
        }
        ModeKey {
          master: out.modelData.master
          masters: out.masters
          mode: "follow"
          text: "FOLLOW MIX 1-2"
        }
        ModeKey {
          master: out.modelData.master
          mode: "cut"; text: "CUT"
          show: root.canLine34Mode && !root.stereoOut
        }
        TermButton {
          visible: !!out.modelData.label && root.douze.has("ui") && !out.confirming
          term: root.term
          size: root.term.small
          text: "PHONES"
          checked: out.phones
          onClicked: {
            if (checked) out.confirming = true
            else { ramp.stop(); root.setRole(out.masters, "phones") }
          }
        }
        Text {
          visible: out.confirming
          text: "⚠ back to SPEAKERS: no limit, level rises slowly to " + (root.prevLevel(out.masters) === undefined ? "—" : root.prevLevel(out.masters).toFixed(1) + " dB")
          color: root.term.urgent
          font.family: root.term.font
          font.pixelSize: root.term.small
        }
        TermButton {
          visible: out.confirming
          term: root.term
          size: root.term.small
          text: "CONFIRM"
          checkedColor: root.term.urgent
          onClicked: {
            out.confirming = false
            root.setRole(out.masters, "monitors")
            var target = root.prevLevel(out.masters)
            var cur = Ssl.master(root.st, out.master)
            if (target !== undefined && cur !== undefined && cur < target) {
              ramp.target = target
              ramp.level = cur
              ramp.start()
            }
          }
        }
        TermButton {
          visible: out.confirming
          term: root.term
          size: root.term.small
          text: "CANCEL"
          onClicked: out.confirming = false
        }
        HSlider {
          Layout.fillWidth: true
          term: root.term
          label: "level"
          labelWidth: root.term.small * 3
          from: -60
          to: Ssl.ROLES[Ssl.outRole(root.st, out.modelData.master)].max
          reset: out.phones ? Ssl.ROLES.phones.safe : 0
          value: Ssl.master(root.st, out.modelData.master)
          onMoved: v => { ramp.stop(); v = out.phones ? Math.min(v, Ssl.ROLES.phones.max) : v; out.masters.forEach(m => root.douze.send("master:" + m, { cmd: "master", bus: m, db: v })) }
        }
      }
    }
  }
}
