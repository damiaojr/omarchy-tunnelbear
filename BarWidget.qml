import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.damiaojr.tunnelbear"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property bool connected: false
  property string country: ""
  property bool busy: false
  property string busyAction: ""
  property string pendingCountry: ""
  property bool hasNmOpenvpn: true
  property bool hasCredentials: true
  property bool credentialsPermissionsOk: true
  property bool pendingCleanup: false
  property var profiles: []
  property string filterText: ""
  property string lastError: ""

  readonly property string helperPath: Qt.resolvedUrl("tunnelbear-ctl").toString().replace(/^file:\/\//, "")
  readonly property Item searchField: popup.loadedContent ? popup.loadedContent.searchInput : null
  readonly property bool hasProfiles: (root.profiles || []).length > 0

  function close() {
    popupOpen = false
  }

  function focusSearch() {
    if (!root.popupOpen) return
    var field = root.searchField
    if (field) field.forceActiveFocus()
  }

  function sanitizePlain(value) {
    if (value === undefined || value === null) return ""
    return String(value).replace(/[<>&]/g, "").slice(0, 240)
  }

  function filteredProfiles() {
    var list = root.profiles || []
    var q = (root.filterText || "").trim().toLowerCase()
    if (q.length === 0) return list
    var out = []
    for (var i = 0; i < list.length; i++) {
      if (String(list[i]).toLowerCase().indexOf(q) !== -1) {
        out.push(list[i])
      }
    }
    return out
  }

  function refreshStatus() {
    if (statusProcess.running) return
    statusProcess._buf = ""
    statusProcess.running = true
  }

  function connectCountry(name) {
    if (root.busy || !name) return
    root.lastError = ""
    root.busy = true
    root.busyAction = "connect"
    root.pendingCountry = name
    actionProcess._err = ""
    actionProcess.command = [root.helperPath, "connect", name]
    actionProcess.running = true
  }

  function disconnectVpn() {
    if (root.busy) return
    root.lastError = ""
    root.busy = true
    root.busyAction = "disconnect"
    root.pendingCountry = ""
    actionProcess._err = ""
    actionProcess.command = [root.helperPath, "disconnect"]
    actionProcess.running = true
  }

  function retryCleanup() {
    if (root.busy) return
    root.lastError = ""
    root.busy = true
    root.busyAction = "cleanup"
    root.pendingCountry = ""
    actionProcess._err = ""
    actionProcess.command = [root.helperPath, "cleanup"]
    actionProcess.running = true
  }

  Component.onCompleted: {
    refreshStatus()
  }

  onPopupOpenChanged: {
    if (popupOpen) {
      root.filterText = ""
      if (root.searchField) root.searchField.text = ""
      refreshStatus()
      Qt.callLater(root.focusSearch)
    }
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Process {
    id: statusProcess
    property string _buf: ""
    command: [root.helperPath, "status"]
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(data) {
        statusProcess._buf += data
      }
    }
    onExited: function(exitCode) {
      if (exitCode !== 0 || !statusProcess._buf) return
      try {
        var parsed = JSON.parse(statusProcess._buf)
        root.connected = Boolean(parsed.connected)
        root.country = root.sanitizePlain(parsed.country || "")
        root.hasNmOpenvpn = parsed.hasNmOpenvpn !== false
        root.hasCredentials = parsed.hasCredentials !== false
        root.credentialsPermissionsOk = parsed.credentialsPermissionsOk !== false
        root.pendingCleanup = Boolean(parsed.pendingCleanup)
        if (Array.isArray(parsed.profiles)) {
          var clean = []
          for (var i = 0; i < parsed.profiles.length && i < 100; i++) {
            clean.push(root.sanitizePlain(parsed.profiles[i]))
          }
          root.profiles = clean
        }
      } catch (e) {
        // Ignore malformed status output
      }
    }
  }

  Process {
    id: actionProcess
    property string _err: ""
    stderr: SplitParser {
      splitMarker: ""
      onRead: function(data) {
        actionProcess._err += data
      }
    }
    onExited: function(exitCode) {
      root.busy = false
      root.busyAction = ""
      root.pendingCountry = ""
      if (exitCode !== 0) {
        var msg = root.sanitizePlain((actionProcess._err || "").trim())
        root.lastError = msg.length > 0 ? msg : "VPN command failed"
      } else {
        root.lastError = ""
      }
      root.refreshStatus()
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    active: root.connected
    text: root.connected
      ? ("\u{F0498}" + (root.country.length > 0 ? " " + root.country : ""))
      : "\u{F0499}"
    tooltipText: root.busy
      ? strings.t("tooltip.busy").arg(
          root.busyAction === "connect"
            ? strings.t("status.connecting").arg(root.sanitizePlain(root.pendingCountry))
            : (root.busyAction === "cleanup"
                ? strings.t("status.cleaning")
                : strings.t("status.disconnecting"))
        )
      : (root.connected
          ? strings.t("tooltip.connected").arg(root.sanitizePlain(root.country))
          : strings.t("tooltip.disconnected"))
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        if (root.connected) {
          root.disconnectVpn()
        } else {
          root.refreshStatus()
        }
      } else {
        root.popupOpen = !root.popupOpen
      }
    }
  }

  KeyboardPanel {
    id: popup
    anchorItem: button
    bar: root.bar
    owner: root
    open: root.popupOpen
    focusTarget: root.searchField
    contentWidth: popup.fittedContentWidth(Style.space(300))
    contentHeight: popup.fittedContentHeight(popup.loadedContentHeight)

    onFocusPrimedChanged: {
      if (open && focusPrimed) Qt.callLater(root.focusSearch)
    }
    onBackingWindowVisibleChanged: {
      if (open && backingWindowVisible) Qt.callLater(root.focusSearch)
    }

    content: Item {
      id: panelBody
      property alias searchInput: searchInput
      anchors.fill: parent
      implicitHeight: contentColumn.implicitHeight

      Component.onCompleted: {
        if (root.popupOpen) Qt.callLater(root.focusSearch)
      }

      ColumnLayout {
        id: contentColumn
        width: parent.width
        spacing: Style.space(8)

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Text {
            textFormat: Text.PlainText
            text: "\u{F0498} " + strings.t("title")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
            Layout.fillWidth: true
            elide: Text.ElideRight
          }

          Rectangle {
            visible: root.pendingCleanup && !root.busy
            radius: Style.cornerRadius
            color: Qt.alpha(Commons.Color.popups.text, 0.12)
            implicitWidth: retryCleanupLabel.implicitWidth + Style.space(14)
            implicitHeight: retryCleanupLabel.implicitHeight + Style.space(6)

            Text {
              id: retryCleanupLabel
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: strings.t("action.retry_cleanup")
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.retryCleanup()
            }
          }

          Rectangle {
            visible: root.connected && !root.busy
            radius: Style.cornerRadius
            color: Qt.alpha(Commons.Color.popups.text, 0.12)
            implicitWidth: disconnectLabel.implicitWidth + Style.space(14)
            implicitHeight: disconnectLabel.implicitHeight + Style.space(6)

            Text {
              id: disconnectLabel
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: strings.t("action.disconnect")
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.disconnectVpn()
            }
          }
        }

        Text {
          Layout.fillWidth: true
          textFormat: Text.PlainText
          text: root.busy
            ? (root.busyAction === "connect"
                ? strings.t("status.connecting").arg(root.pendingCountry)
                : (root.busyAction === "cleanup"
                    ? strings.t("status.cleaning")
                    : strings.t("status.disconnecting")))
            : (root.connected
                ? strings.t("status.connected").arg(root.country)
                : strings.t("status.disconnected"))
          color: root.connected ? Commons.Color.accent : Qt.alpha(Commons.Color.popups.text, 0.65)
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          elide: Text.ElideRight
        }

        Rectangle {
          visible: !root.hasNmOpenvpn || !root.hasProfiles || !root.credentialsPermissionsOk || !root.hasCredentials || root.pendingCleanup || root.lastError.length > 0
          Layout.fillWidth: true
          radius: Style.cornerRadius
          color: Qt.alpha(Commons.Color.popups.text, 0.12)
          implicitHeight: warningText.implicitHeight + Style.space(12)

          Text {
            id: warningText
            anchors.fill: parent
            anchors.margins: Style.space(6)
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            text: root.lastError.length > 0
              ? root.lastError
              : (root.pendingCleanup
                  ? strings.t("setup.pending_cleanup")
                  : (!root.hasNmOpenvpn
                      ? strings.t("setup.missing_pkg")
                      : (!root.hasProfiles
                          ? strings.t("setup.missing_profiles")
                          : (!root.credentialsPermissionsOk
                              ? strings.t("setup.bad_creds_perms")
                              : strings.t("setup.missing_creds")))))
          }
        }

        TextField {
          id: searchInput
          Layout.fillWidth: true
          foreground: Commons.Color.popups.text
          placeholderText: strings.t("search.placeholder")
          font.pixelSize: Style.font.bodySmall
          selectByMouse: true
          focus: true
          onTextChanged: root.filterText = text
          onAccepted: {
            var matches = root.filteredProfiles()
            if (matches.length > 0 && !root.busy) {
              root.connectCountry(matches[0])
            }
          }
          Keys.onEscapePressed: {
            if (text.length > 0) {
              text = ""
            } else {
              root.close()
            }
          }

          HoverHandler {
            cursorShape: Qt.IBeamCursor
          }

          TapHandler {
            onTapped: searchInput.forceActiveFocus()
          }
        }

        ListView {
          id: countryList
          Layout.fillWidth: true
          Layout.preferredHeight: Math.min(Style.space(240), Math.max(Style.space(32), count * Style.space(30)))
          clip: true
          spacing: Style.space(2)
          model: root.filteredProfiles()

          delegate: Rectangle {
            required property string modelData
            width: countryList.width
            height: Style.space(28)
            radius: Style.cornerRadius
            readonly property bool isCurrent: root.connected && root.country === modelData
            color: rowMouse.containsMouse || isCurrent
              ? Qt.alpha(Commons.Color.popups.text, 0.12)
              : "transparent"

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: Style.space(8)
              anchors.rightMargin: Style.space(8)
              spacing: Style.space(6)

              Text {
                textFormat: Text.PlainText
                text: isCurrent ? "\u{F0498}" : "\u{F0499}"
                color: isCurrent ? Commons.Color.accent : Qt.alpha(Commons.Color.popups.text, 0.65)
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
              }

              Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: modelData
                color: isCurrent ? Commons.Color.accent : Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: isCurrent
                elide: Text.ElideRight
              }
            }

            MouseArea {
              id: rowMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (isCurrent) {
                  root.disconnectVpn()
                } else {
                  root.connectCountry(modelData)
                }
              }
            }
          }
        }

        Text {
          visible: countryList.count === 0
          Layout.fillWidth: true
          textFormat: Text.PlainText
          text: (root.profiles && root.profiles.length > 0)
            ? strings.t("empty.matches")
            : strings.t("empty.profiles")
          color: Qt.alpha(Commons.Color.popups.text, 0.65)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        Text {
          Layout.fillWidth: true
          textFormat: Text.PlainText
          text: strings.tn("profiles.count", (root.profiles || []).length).arg(
            Commons.I18n.formatNumber((root.profiles || []).length)
          )
          color: Qt.alpha(Commons.Color.popups.text, 0.65)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
      }
    }
  }
}
