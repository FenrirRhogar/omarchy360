import QtQuick
import "Ssl.js" as Ssl

// The TALK key, like the front panel's: a click latches talkback on or off,
// holding it is momentary (on while held, off on release).
TermButton {
  id: key

  required property var douze
  readonly property int holdMs: 400    // a longer press counts as a hold
  property bool held: false
  property bool wasOn: false
  property double since: 0
  readonly property bool active: douze.active

  text: "TALK"
  checked: Ssl.monitoring(douze.st, "talk")

  function set(on) { douze.api({ cmd: "mon", name: "talk", on: on }) }

  // A press that can't end in a normal release must not leave the mic open.
  function drop() {
    if (!held) return
    held = false
    set(false)
  }

  onDown: {
    wasOn = checked
    since = Date.now()
    held = true
    if (!wasOn) set(true)
  }
  onUp: {
    if (!held) return
    held = false
    if (wasOn || Date.now() - since >= holdMs) set(false)
  }
  onAborted: drop()
  onActiveChanged: if (!active) drop()      // mixer closed while held
  onVisibleChanged: if (!visible) drop()    // tab switched while held
  Component.onDestruction: drop()
}
