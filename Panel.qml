import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Read-only Mullvad VPN status. The bar shows a small ON/OFF chip; the click
// panel mirrors `mullvad status -v` (relay, tunnel, visible location,
// features). There are no controls here on purpose - connect/disconnect
// stays in the terminal.
Panel {
  id: root
  moduleName: "bakugo.mullvad"
  ipcTarget: "bakugo.mullvad"
  manageIpc: false

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color urgent: bar ? bar.urgent : Commons.Color.urgent
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  readonly property var vpn: statusModel.status
  readonly property bool connected: !!vpn && vpn.connected === true
  readonly property bool transitional: !!vpn && (vpn.connecting === true || vpn.disconnecting === true)
  readonly property bool unavailable: !!vpn && vpn.unavailable === true
  readonly property bool lockdown: !!vpn && Array.isArray(vpn.features) && vpn.features.indexOf("Lockdown Mode") >= 0

  function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

  // Nothing polled yet: keep the slot collapsed like the agents widget does.
  visible: vpn !== null
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onOpenedChanged: if (opened) {
    statusModel.refreshNow()
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  Status {
    id: statusModel
    refreshIntervalSec: Math.max(5, Number(root.setting("refreshIntervalSec", 15)))
  }

  ShellIpc {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function refresh(): string { statusModel.refreshNow(); return "ok" }
  }

  // Reserve the same space for ON and OFF so the other widgets stay put.
  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.vpn === null ? "" : root.connected ? "ON" : root.transitional ? "··" : root.vpn.disconnected ? "OFF" : "?"
    fixedWidth: vertical ? barSize : Style.space(42)
    fixedHeight: vertical ? Style.space(30) : barSize
    labelVisible: false

    Rectangle {
      anchors.centerIn: parent
      width: Math.min(parent.width, Style.space(36))
      height: Math.min(parent.height, Style.space(24))
      radius: Style.space(4)
      color: root.connected ? "#52df91" : root.vpn?.disconnected ? "#ff6873" : "#f8c76b"
      scale: button.pressScale

      Text {
        anchors.fill: parent
        anchors.margins: Style.space(2)
        textFormat: Text.PlainText
        text: button.text
        color: "#111820"
        font.family: root.fontFamily
        font.pixelSize: Style.font.title
        font.bold: true
        fontSizeMode: Text.Fit
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
      }
    }

    tooltipText: {
      if (root.unavailable) return "Mullvad · " + root.vpn.state
      if (!root.vpn) return ""
      if (root.connected) return "Mullvad connected · " + (root.vpn.relay || "relay unknown")
        + (root.vpn.location ? " · " + root.vpn.location : "")
      return "Mullvad " + String(root.vpn.state || "disconnected").toLowerCase()
    }
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) statusModel.refreshNow()
      else root.toggle()
    }
  }

  // ---- click panel -------------------------------------------------------

  function locationInfo() {
    var out = { place: "", ip4: "", ip6: "" }
    if (!root.vpn || !root.vpn.location) return out
    var text = String(root.vpn.location).trim()
    var m4 = text.match(/\bIPv4:\s*(\S+)/)
    var m6 = text.match(/\bIPv6:\s*(\S+)/)
    var idx4 = m4 ? text.indexOf("IPv4:") : -1
    var idx6 = m6 ? text.indexOf("IPv6:") : -1
    var first = idx4 >= 0 && (idx6 < 0 || idx4 < idx6) ? idx4 : idx6
    if (first >= 0) {
      out.place = text.slice(0, first).replace(/[.\s]+$/, "")
      if (m4) out.ip4 = m4[1]
      if (m6) out.ip6 = m6[1].replace(/[.]$/, "")
    } else {
      out.place = text
    }
    return out
  }

  readonly property var location: locationInfo()

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(360))
    contentHeight: panel.fittedContentHeight(column.implicitHeight, Style.space(520))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent

      onCloseRequested: root.close()
      onTextKey: function(t) { if (t === "r" || t === "R") statusModel.refreshNow() }

      Flickable {
        id: panelFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: column
          width: panelFlick.width
          spacing: Style.space(12)

          // ---------- Hero ----------
          PanelHero {
            width: parent.width
            title: "Mullvad VPN"
            meta: root.vpn ? String(root.vpn.state || "") : ""
            detail: root.lockdown ? "LOCKDOWN" : ""
            foreground: root.foreground
            fontFamily: root.fontFamily

            iconComponent: Component {
              Item {
                width: Style.font.display
                height: Style.font.display

                BorderSurface {
                  anchors.fill: parent
                  radius: Math.min(Style.cornerRadius, height / 2)
                  color: root.connected
                    ? root.alpha(root.foreground, 0.10)
                    : root.alpha(root.urgent, 0.14)
                  borderSpec: Border.flat(
                    root.connected ? root.alpha(root.foreground, 0.45) : root.alpha(root.urgent, 0.55), 1)

                  Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: "\uF023"
                    color: root.connected ? root.foreground : root.urgent
                    font.family: root.fontFamily
                    font.pixelSize: Math.round(Style.font.display * 0.62)
                  }
                }
              }
            }
          }

          // ---------- Daemon problem ----------
          BorderSurface {
            visible: root.unavailable
            width: parent.width
            implicitHeight: daemonText.implicitHeight + Style.spacing.xl * 2
            color: root.alpha(root.urgent, 0.10)
            borderSpec: Border.flat(root.alpha(root.urgent, 0.35), 1)
            radius: Style.cornerRadius

            Text {
              id: daemonText
              textFormat: Text.PlainText
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: Style.space(12)
              anchors.rightMargin: Style.space(12)
              visible: root.unavailable
              text: root.vpn?.state === "Blocked"
                ? "Mullvad reports that the connection is blocked."
                : "Could not confirm the tunnel status. Check the Mullvad app or run mullvad status."
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
            }
          }

          // ---------- Connection ----------
          PanelSeparator {
            visible: connectionSection.visible
            foreground: root.foreground
          }

          Column {
            id: connectionSection
            visible: !!root.vpn && root.vpn.connected === true
              && (String(root.vpn.relay || "") !== "" || String(root.vpn.tunnel || "") !== "")
            width: parent.width
            spacing: Style.space(8)

            PanelSectionHeader {
              width: parent.width
              text: "CONNECTION"
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            InfoRow {
              width: parent.width
              label: "Relay"
              value: root.vpn ? String(root.vpn.relay || "") : ""
              valueTooltip: root.vpn ? String(root.vpn.endpoint || "") : ""
            }

            InfoRow {
              width: parent.width
              label: "Tunnel"
              value: root.vpn ? String(root.vpn.tunnel || "") : ""
            }
          }

          // ---------- Visible location ----------
          PanelSeparator {
            visible: locationSection.visible
            foreground: root.foreground
          }

          Column {
            id: locationSection
            visible: !!root.vpn && root.vpn.connected === true
              && (root.location.place !== "" || root.location.ip4 !== "" || root.location.ip6 !== "")
            width: parent.width
            spacing: Style.space(8)

            PanelSectionHeader {
              width: parent.width
              text: "VISIBLE LOCATION"
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            Text {
              textFormat: Text.PlainText
              visible: root.location.place !== ""
              width: parent.width
              text: root.location.place
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              wrapMode: Text.WordWrap
            }

            InfoRow {
              visible: root.location.ip4 !== ""
              width: parent.width
              label: "IPv4"
              value: root.location.ip4
            }

            InfoRow {
              visible: root.location.ip6 !== ""
              width: parent.width
              label: "IPv6"
              value: root.location.ip6
            }
          }

          // ---------- Features ----------
          PanelSeparator {
            visible: featureSection.visible
            foreground: root.foreground
          }

          Column {
            id: featureSection
            visible: !!root.vpn && Array.isArray(root.vpn.features) && root.vpn.features.length > 0
            width: parent.width
            spacing: Style.space(8)

            PanelSectionHeader {
              width: parent.width
              text: "FEATURES"
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            Flow {
              width: parent.width
              spacing: Style.space(6)

              Repeater {
                model: root.vpn && Array.isArray(root.vpn.features) ? root.vpn.features : []

                BorderSurface {
                  required property var modelData
                  width: chipLabel.implicitWidth + Style.space(14)
                  height: chipLabel.implicitHeight + Style.space(7)
                  radius: height / 2
                  color: root.alpha(root.foreground, 0.06)
                  borderSpec: Border.flat(root.alpha(root.foreground, 0.35), 1)

                  Text {
                    id: chipLabel
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: parent.modelData
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                  }
                }
              }
            }
          }

          // ---------- Footer ----------
          Text {
            textFormat: Text.PlainText
            width: parent.width
            topPadding: Style.space(2)
            text: {
              var lines = ["Control it in the terminal: mullvad connect · mullvad disconnect · mullvad relay set"]
              if (root.lockdown) lines.push("Lockdown mode: all traffic is blocked while the VPN is off.")
              lines.push("Right-click the chip (or press R here) to refresh.")
              return lines.join("\n")
            }
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }
        }
      }
    }
  }

  // ---- shared row: dim label left, value right ----------------------------

  component InfoRow: Item {
    id: infoRow
    property string label: ""
    property string value: ""
    property string valueTooltip: ""

    implicitHeight: Math.max(rowLabel.implicitHeight, rowValue.implicitHeight) + Style.space(2)

    Text {
      id: rowLabel
      textFormat: Text.PlainText
      text: infoRow.label
      color: root.dim
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
    }

    Text {
      id: rowValue
      textFormat: Text.PlainText
      text: infoRow.value
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      elide: Text.ElideRight
      horizontalAlignment: Text.AlignRight
      anchors.left: rowLabel.right
      anchors.leftMargin: Style.space(8)
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
    }

    MouseArea {
      id: rowHover
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.NoButton
    }

    PanelToolTip {
      visible: rowHover.containsMouse && infoRow.valueTooltip !== ""
      text: infoRow.valueTooltip
      fontFamily: root.fontFamily
    }
  }
}
