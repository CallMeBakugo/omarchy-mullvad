import QtQuick
import Quickshell.Io

// Data side of the Mullvad widget. Polls `mullvad status -v` on a timer and
// parses it into a plain object the panel renders. Read-only by design: the
// widget never runs connect/disconnect.
Item {
  id: root

  visible: false

  property int refreshIntervalSec: 15
  property var status: null   // null = still loading, {} = daemon missing
  property string lastError: ""

  // mullvad status -v adds Tunnel interface + endpoint; both are shown in
  // the panel. The non-verbose form is a strict subset, so this parser
  // handles either.
  Process {
    id: statusProcess
    running: false
    command: ["mullvad", "status", "-v"]

    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.parseStatus(text)
    }

    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (text.trim() !== "") root.lastError = text.trim()
    }

    onExited: function(exitCode) {
      // 1 = daemon not running (or mullvad missing entirely). "Disconnected"
      // is a real state worth showing; "daemon down" is different: the chip
      // says OFF either way, but the panel explains which.
      if (exitCode !== 0 && root.status === null) {
        root.status = { state: "daemon-down", daemonDown: true }
      }
    }
  }

  function refresh() {
    if (!statusProcess.running) statusProcess.running = true
  }

  Timer {
    interval: Math.max(5, root.refreshIntervalSec) * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  function trim(value) { return String(value || "").trim() }

  // Lines look like:
  //   Connected
  //       Relay:                  us-nyc-wg-805 (23.234.102.3:15974/UDP)
  //       Features:               DAITA, Dns Content Blocker, ...
  //       Tunnel interface:       wg0-mullvad
  //       Visible location:       USA, New York, NY. IPv4: 23.234.102.126
  function parseStatus(output) {
    var lines = String(output || "").split("\n")
    var state = trim(lines[0])
    var fields = {}
    var order = []
    for (var i = 1; i < lines.length; i++) {
      var line = trim(lines[i])
      if (line === "") continue
      var splitAt = line.indexOf(":")
      if (splitAt < 0) continue
      var key = trim(line.slice(0, splitAt))
      var value = trim(line.slice(splitAt + 1))
      if (key === "" || value === "") continue
      fields[key] = value
      order.push(key)
    }

    if (state === "" && Object.keys(fields).length === 0) {
      // Empty output with exit 0: treat as daemon trouble, not connected.
      if (root.status && root.status.daemonDown) return
      root.status = { state: "daemon-down", daemonDown: true }
      return
    }

    var connected = /^connected/i.test(state)
    var connecting = /^connecting/i.test(state)
    var disconnecting = /^disconnecting/i.test(state)
    var relay = fields["Relay"] || ""
    // Strip the endpoint parenthetical for the compact relay name.
    var relayShort = relay.replace(/\s*\(.*\)\s*$/, "")
    var features = trim(fields["Features"])
    var featureList = features === "" ? [] : features.split(/\s*,\s*/)

    root.status = {
      state: state === "" ? "Disconnected" : state,
      connected: connected,
      connecting: connecting,
      disconnecting: disconnecting,
      daemonDown: false,
      relay: relayShort,
      endpoint: relayShort !== relay ? relay.replace(/^.*\((.*)\)$/, "$1") : "",
      features: featureList,
      tunnel: fields["Tunnel interface"] || "",
      location: fields["Visible location"] || "",
      fieldOrder: order
    }
  }

  // Opening the panel wants fresh data immediately instead of up to a
  // refresh-interval old.
  function refreshNow() { refresh() }

  Component.onCompleted: refresh()
}
