import QtQuick
import Quickshell.Io

// Data side of the Mullvad widget. Polls `mullvad status -v` on a timer and
// parses it into a plain object the panel renders. Read-only by design: the
// widget never runs connect/disconnect.
Item {
  id: root

  visible: false

  property int refreshIntervalSec: 15
  property var status: null
  readonly property int pollInterval: Math.min(300, Math.max(5, refreshIntervalSec || 15)) * 1000

  function markUnavailable() {
    freshness.stop()
    status = { state: "Status unavailable", unavailable: true }
  }

  Process {
    id: statusProcess
    command: ["/usr/bin/timeout", "--kill-after=1s", "4s", "mullvad", "status", "-v"]
    environment: ({ LC_ALL: "C" })
    stdout: StdioCollector { id: statusOutput; waitForEnd: true }

    onExited: function(exitCode) {
      if (!queryDeadline.running) return
      queryDeadline.stop()
      const result = exitCode === 0 ? root.parseStatus(statusOutput.text) : null
      if (result === null) {
        root.markUnavailable()
        return
      }
      root.status = result
      freshness.restart()
    }
  }

  function refresh() {
    if (statusProcess.running || queryDeadline.running) return
    queryDeadline.start()
    statusProcess.running = true
  }

  // Also covers failure to spawn the timeout wrapper itself.
  Timer {
    id: queryDeadline
    interval: 6000
    onTriggered: {
      root.markUnavailable()
      statusProcess.running = false
    }
  }

  // A successful result is only valid until the next poll should have finished.
  Timer {
    id: freshness
    interval: root.pollInterval + queryDeadline.interval
    onTriggered: root.markUnavailable()
  }

  Timer {
    interval: root.pollInterval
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
    if (/^Blocked(?::|$)/i.test(state)) return { state: "Blocked", unavailable: true }
    if (!["Connected", "Connecting", "Disconnected", "Disconnecting"].includes(state)) return null

    var fields = Object.create(null)
    for (var i = 1; i < lines.length; i++) {
      var line = trim(lines[i])
      if (line === "") continue
      var splitAt = line.indexOf(":")
      if (splitAt < 0) continue
      var key = trim(line.slice(0, splitAt))
      var value = trim(line.slice(splitAt + 1))
      if (key === "" || value === "") continue
      fields[key] = value
    }

    var relay = fields["Relay"] || ""
    // Strip the endpoint parenthetical for the compact relay name.
    var relayShort = relay.replace(/\s*\(.*\)\s*$/, "")
    var features = trim(fields["Features"])
    var featureList = features === "" ? [] : features.split(/\s*,\s*/)

    return {
      state: state,
      connected: state === "Connected",
      disconnected: state === "Disconnected",
      connecting: state === "Connecting",
      disconnecting: state === "Disconnecting",
      relay: relayShort,
      endpoint: relayShort !== relay ? relay.replace(/^.*\((.*)\)$/, "$1") : "",
      features: featureList,
      tunnel: fields["Tunnel interface"] || "",
      location: fields["Visible location"] || ""
    }
  }

  // Opening the panel wants fresh data immediately instead of up to a
  // refresh-interval old.
  function refreshNow() { refresh() }

}
