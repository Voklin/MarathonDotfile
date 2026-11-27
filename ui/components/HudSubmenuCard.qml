pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../tokens"

Item {
    id: root

    required property var backend
    property string submenuKind: "" // "network" | "bluetooth" | "audio" | "battery" | "tray"
    property string trayTitle: ""
    property bool trayOnlyMenu: false
    property var menuEntries: []
    property int menuDepth: 0
    property bool reducedMotion: false
    property int cardWidth: 380

    property string promptSsid: ""
    property bool showPassword: false
    property bool hiddenFormOpen: false
    property bool showHiddenPassword: false

    readonly property bool hasInlineInputOpen: submenuKind === "network" && (promptSsid !== "" || hiddenFormOpen)

    function dismissInlineInputs() {
        promptSsid = ""
        showPassword = false
        hiddenFormOpen = false
        showHiddenPassword = false
        if (wifiPassField) wifiPassField.text = ""
        if (hiddenSsidField) hiddenSsidField.text = ""
        if (hiddenPassField) hiddenPassField.text = ""
        if (bNet && bNet.cancelPasswordPrompt) bNet.cancelPasswordPrompt()
    }

    function openPasswordPrompt(ssidName) {
        hiddenFormOpen = false
        promptSsid = String(ssidName || "")
        showPassword = false
        if (wifiPassField) {
            wifiPassField.text = ""
            wifiPassFocusTimer.restart()
        }
    }

    signal closeRequested()
    signal menuBackRequested()
    signal menuEntryTriggered(int entryIndex)
    signal trayActivateRequested()

    readonly property var bNet: (backend && backend.network) ? backend.network : null
    readonly property var bBt: (backend && backend.bluetooth) ? backend.bluetooth : null
    readonly property var bAud: (backend && backend.audio) ? backend.audio : null
    readonly property var bBat: (backend && backend.battery) ? backend.battery : null

    onSubmenuKindChanged: {
        dismissInlineInputs()
        if (submenuKind !== "bluetooth" && bBt && bBt.stopScan) {
            bBt.stopScan()
        }
    }

    Connections {
        target: root.bNet
        function onPasswordRequiredSsidChanged() {
            if (root.bNet && root.bNet.passwordRequiredSsid !== "" && root.submenuKind === "network") {
                root.openPasswordPrompt(root.bNet.passwordRequiredSsid)
            }
        }
    }

    Timer {
        id: wifiPassFocusTimer
        interval: 20
        repeat: false
        onTriggered: if (wifiPassField.visible) wifiPassField.focusInput()
    }

    Timer {
        id: hiddenSsidFocusTimer
        interval: 20
        repeat: false
        onTriggered: if (hiddenSsidField.visible) hiddenSsidField.focusInput()
    }

    implicitWidth: cardWidth
    implicitHeight: panel.implicitHeight

    MouseArea {
        anchors.fill: parent
    }

    TacticalPanel {
        id: panel
        width: root.cardWidth
        height: panel.implicitHeight
        contentPadding: Tokens.spaceMd

        code: {
            if (root.submenuKind === "network") return "HUD // UPLINK TELEMETRY"
            if (root.submenuKind === "bluetooth") return "HUD // BT TRANSCEIVER"
            if (root.submenuKind === "audio") return "HUD // AUDIO MATRIX"
            if (root.submenuKind === "battery") return "HUD // POWER SUBSYSTEM"
            if (root.submenuKind === "tray") return "HUD // TRAY MENU"
            return "HUD // SUBMENU"
        }

        title: {
            if (root.submenuKind === "network") return "NETWORK & WI-FI"
            if (root.submenuKind === "bluetooth") return "BLUETOOTH DEVICES"
            if (root.submenuKind === "audio") return "AUDIO I/O ROUTING"
            if (root.submenuKind === "battery") return "POWER & PROFILE"
            if (root.submenuKind === "tray") return root.trayTitle !== "" ? root.trayTitle.toUpperCase() : "TRAY APPLICATION"
            return "SUBSYSTEM"
        }

        statusText: {
            if (root.submenuKind === "network") {
                if (!root.bNet || !root.bNet.available) return "N/A"
                if (root.bNet.connected) return root.bNet.connectionType === "ethernet" ? "ETH" : "ONLINE"
                return "OFFLINE"
            }
            if (root.submenuKind === "bluetooth") {
                if (!root.bBt || !root.bBt.available) return "N/A"
                return root.bBt.powered ? "ACTIVE" : "OFF"
            }
            if (root.submenuKind === "audio") {
                if (!root.bAud || !root.bAud.available) return "N/A"
                return root.bAud.muted ? "MUTED" : (Math.round(root.bAud.volume * 100) + "%")
            }
            if (root.submenuKind === "battery") {
                if (!root.bBat) return "N/A"
                if (root.bBat.available) return root.bBat.percentage + "%"
                if (root.bBat.powerProfilesAvailable) return String(root.bBat.powerProfile || "balanced").toUpperCase()
                return "AC"
            }
            if (root.submenuKind === "tray") {
                return (root.menuEntries ? root.menuEntries.length : 0) + " ITEMS"
            }
            return ""
        }

        statusTone: {
            if (root.submenuKind === "network") {
                return (root.bNet && root.bNet.connected) ? "signal" : "alert"
            }
            if (root.submenuKind === "bluetooth") {
                return (root.bBt && root.bBt.powered) ? "signal" : "muted"
            }
            if (root.submenuKind === "audio") {
                return (root.bAud && root.bAud.muted) ? "alert" : "signal"
            }
            if (root.submenuKind === "battery") {
                if (root.bBat && root.bBat.available && root.bBat.percentage <= 15 && !root.bBat.charging) return "alert"
                return "signal"
            }
            return "signal"
        }

        alertState: (root.submenuKind === "network" && root.bNet && root.bNet.available && !root.bNet.connected)
            || (root.submenuKind === "battery" && root.bBat && root.bBat.available && root.bBat.percentage <= 15 && !root.bBat.charging)

        // ---------------------------------------------------------------------
        // NETWORK SUBMENU
        // ---------------------------------------------------------------------
        ColumnLayout {
            visible: root.submenuKind === "network"
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            TacticalToggle {
                Layout.fillWidth: true
                label: "WI-FI RADIO"
                sublabel: !root.bNet || !root.bNet.available
                    ? "NETWORKMANAGER UNAVAILABLE"
                    : (root.bNet.wifiBusy
                        ? "APPLYING..."
                        : (root.bNet.wifiConnected
                            ? (root.bNet.wifiSsid + " (" + root.bNet.wifiSignal + "%)")
                            : (root.bNet.wifiEnabled
                                ? "RADIO ON // SELECT SSID"
                                : "RADIO DISABLED")))
                iconName: (root.bNet && root.bNet.wifiEnabled) ? "wifi" : "wifi-off"
                checked: root.bNet ? root.bNet.wifiEnabled : false
                enabledState: root.bNet !== null && root.bNet.available && !root.bNet.wifiBusy
                reducedMotion: root.reducedMotion
                onToggled: if (root.bNet) root.bNet.toggleWifi()
            }

            Rectangle {
                visible: root.bNet !== null && root.bNet.ethernetConnected
                Layout.fillWidth: true
                implicitHeight: ethRow.implicitHeight + Tokens.spaceSm * 2
                color: Tokens.surfacePressed
                border.width: Tokens.borderWidth
                border.color: Tokens.borderStrong

                RowLayout {
                    id: ethRow
                    anchors.fill: parent
                    anchors.margins: Tokens.spaceSm
                    spacing: Tokens.spaceSm

                    TacticalIcon {
                        iconName: "ethernet"
                        iconSize: 15
                        color: Tokens.signal
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: "ETHERNET // " + (root.bNet ? root.bNet.ethernetName : "")
                            color: Tokens.text
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.fontMicro
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: root.bNet !== null && root.bNet.ipAddress !== ""
                            Layout.fillWidth: true
                            text: "IPv4: " + (root.bNet ? root.bNet.ipAddress : "")
                            color: Tokens.muted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.fontMicro
                            elide: Text.ElideRight
                        }
                    }

                    StatusPill {
                        text: "LINKED"
                        tone: "signal"
                    }
                }
            }

            Text {
                visible: root.bNet !== null && root.bNet.errorMessage !== ""
                Layout.fillWidth: true
                text: root.bNet ? root.bNet.errorMessage : ""
                color: Tokens.alert
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                wrapMode: Text.WordWrap
            }

            RowLayout {
                visible: root.bNet !== null && root.bNet.wifiEnabled
                Layout.fillWidth: true
                spacing: Tokens.spaceXs

                Text {
                    Layout.fillWidth: true
                    text: "WI-FI ACCESS POINTS"
                    color: Tokens.muted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.fontMicro
                    font.bold: true
                }

                TacticalButton {
                    text: (root.bNet && root.bNet.wifiScanning) ? "SCANNING" : "SCAN"
                    enabledState: root.bNet !== null && !root.bNet.wifiScanning
                    implicitHeight: Tokens.controlHeightSm
                    reducedMotion: root.reducedMotion
                    onClicked: if (root.bNet && root.bNet.scanWifi) root.bNet.scanWifi()
                }

                TacticalButton {
                    text: "+ HIDDEN"
                    active: root.hiddenFormOpen
                    variant: root.hiddenFormOpen ? "primary" : "default"
                    implicitHeight: Tokens.controlHeightSm
                    reducedMotion: root.reducedMotion
                    onClicked: {
                        root.promptSsid = ""
                        root.hiddenFormOpen = !root.hiddenFormOpen
                        if (root.hiddenFormOpen) {
                            hiddenSsidField.text = ""
                            hiddenPassField.text = ""
                            hiddenSsidFocusTimer.restart()
                        }
                    }
                }

                TacticalButton {
                    visible: root.bNet !== null && root.bNet.wifiConnected
                    text: "DROP"
                    variant: "danger"
                    implicitHeight: Tokens.controlHeightSm
                    reducedMotion: root.reducedMotion
                    onClicked: if (root.bNet) root.bNet.disconnectWifi()
                }
            }

            // Inline Password Prompt Card (kept outside Repeater so background scans never drop input focus)
            Rectangle {
                id: wifiAuthCard
                visible: root.bNet !== null && root.bNet.wifiEnabled && root.promptSsid !== ""
                Layout.fillWidth: true
                implicitHeight: wifiAuthCol.implicitHeight + Tokens.spaceSm * 2
                color: Tokens.surfaceElevated
                border.width: Tokens.borderWidth
                border.color: Tokens.signal

                ColumnLayout {
                    id: wifiAuthCol
                    anchors.fill: parent
                    anchors.margins: Tokens.spaceSm
                    spacing: Tokens.spaceXs

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceXs

                        TacticalIcon {
                            iconName: "lock"
                            iconSize: 13
                            color: Tokens.signal
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "AUTH // " + root.promptSsid
                            color: Tokens.signal
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.fontMicro
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        TacticalButton {
                            text: root.showPassword ? "HIDE" : "SHOW"
                            implicitHeight: 22
                            implicitWidth: 52
                            reducedMotion: root.reducedMotion
                            onClicked: root.showPassword = !root.showPassword
                        }
                    }

                    TacticalTextField {
                        id: wifiPassField
                        Layout.fillWidth: true
                        promptPrefix: "KEY"
                        placeholderText: "ENTER WI-FI PASSPHRASE..."
                        passwordMode: !root.showPassword
                        enabledState: root.bNet !== null && !root.bNet.wifiBusy
                        onTextSubmitted: {
                            if (root.bNet && wifiPassField.text.length > 0) {
                                root.bNet.connectNetwork(root.promptSsid, wifiPassField.text, false)
                            }
                        }
                        onEscapePressed: root.dismissInlineInputs()
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceXs

                        TacticalButton {
                            Layout.fillWidth: true
                            text: "CANCEL"
                            implicitHeight: Tokens.controlHeightSm
                            reducedMotion: root.reducedMotion
                            onClicked: root.dismissInlineInputs()
                        }

                        TacticalButton {
                            Layout.fillWidth: true
                            text: (root.bNet && root.bNet.wifiBusy && root.bNet.connectingSsid === root.promptSsid)
                                ? "LINKING..."
                                : "CONNECT"
                            variant: "primary"
                            enabledState: root.bNet !== null && !root.bNet.wifiBusy && wifiPassField.text.length > 0
                            implicitHeight: Tokens.controlHeightSm
                            reducedMotion: root.reducedMotion
                            onClicked: {
                                if (root.bNet && wifiPassField.text.length > 0) {
                                    root.bNet.connectNetwork(root.promptSsid, wifiPassField.text, false)
                                }
                            }
                        }
                    }
                }
            }

            // Inline Hidden SSID Connection Card
            Rectangle {
                id: hiddenNetCard
                visible: root.bNet !== null && root.bNet.wifiEnabled && root.hiddenFormOpen
                Layout.fillWidth: true
                implicitHeight: hiddenNetCol.implicitHeight + Tokens.spaceSm * 2
                color: Tokens.surfaceElevated
                border.width: Tokens.borderWidth
                border.color: Tokens.borderStrong

                ColumnLayout {
                    id: hiddenNetCol
                    anchors.fill: parent
                    anchors.margins: Tokens.spaceSm
                    spacing: Tokens.spaceXs

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceXs

                        Text {
                            Layout.fillWidth: true
                            text: "CONNECT TO HIDDEN WI-FI"
                            color: Tokens.signal
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.fontMicro
                            font.bold: true
                        }

                        TacticalButton {
                            text: root.showHiddenPassword ? "HIDE" : "SHOW"
                            implicitHeight: 22
                            implicitWidth: 52
                            reducedMotion: root.reducedMotion
                            onClicked: root.showHiddenPassword = !root.showHiddenPassword
                        }
                    }

                    TacticalTextField {
                        id: hiddenSsidField
                        Layout.fillWidth: true
                        promptPrefix: "SSID"
                        placeholderText: "NETWORK NAME..."
                        enabledState: root.bNet !== null && !root.bNet.wifiBusy
                        onTextSubmitted: hiddenPassField.focusInput()
                        onEscapePressed: root.dismissInlineInputs()
                    }

                    TacticalTextField {
                        id: hiddenPassField
                        Layout.fillWidth: true
                        promptPrefix: "KEY"
                        placeholderText: "PASSPHRASE (BLANK IF OPEN)..."
                        passwordMode: !root.showHiddenPassword
                        enabledState: root.bNet !== null && !root.bNet.wifiBusy
                        onTextSubmitted: {
                            if (root.bNet && hiddenSsidField.text.trim().length > 0) {
                                root.bNet.connectNetwork(hiddenSsidField.text.trim(), hiddenPassField.text, true)
                                root.hiddenFormOpen = false
                            }
                        }
                        onEscapePressed: root.dismissInlineInputs()
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceXs

                        TacticalButton {
                            Layout.fillWidth: true
                            text: "CANCEL"
                            implicitHeight: Tokens.controlHeightSm
                            reducedMotion: root.reducedMotion
                            onClicked: root.dismissInlineInputs()
                        }

                        TacticalButton {
                            Layout.fillWidth: true
                            text: "CONNECT"
                            variant: "primary"
                            enabledState: root.bNet !== null && !root.bNet.wifiBusy && hiddenSsidField.text.trim().length > 0
                            implicitHeight: Tokens.controlHeightSm
                            reducedMotion: root.reducedMotion
                            onClicked: {
                                if (root.bNet && hiddenSsidField.text.trim().length > 0) {
                                    root.bNet.connectNetwork(hiddenSsidField.text.trim(), hiddenPassField.text, true)
                                    root.hiddenFormOpen = false
                                }
                            }
                        }
                    }
                }
            }

            Flickable {
                visible: root.bNet !== null && root.bNet.wifiEnabled
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(220, Math.max(40, netListCol.implicitHeight))
                contentWidth: width
                contentHeight: netListCol.implicitHeight
                clip: true

                ColumnLayout {
                    id: netListCol
                    width: parent.width
                    spacing: Tokens.spaceXs

                    Text {
                        visible: !root.bNet || !root.bNet.networks || root.bNet.networks.length === 0
                        Layout.fillWidth: true
                        text: (root.bNet && root.bNet.wifiScanning)
                            ? "SCANNING ACCESS POINTS..."
                            : "SCANNING / NO WI-FI NETWORKS FOUND"
                        color: Tokens.muted
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.fontMicro
                        wrapMode: Text.WordWrap
                    }

                    Repeater {
                        model: (root.bNet && root.bNet.networks) ? root.bNet.networks : []
                        delegate: Rectangle {
                            id: netItem
                            required property var modelData
                            readonly property bool isConnecting: root.bNet !== null && root.bNet.wifiBusy && root.bNet.connectingSsid === netItem.modelData.ssid
                            readonly property bool isSaved: netItem.modelData.saved === true
                            readonly property bool isAuto: netItem.modelData.autoconnect === true
                            Layout.fillWidth: true
                            implicitHeight: netItemRow.implicitHeight + Tokens.spaceXs * 2
                            color: (netItem.modelData.connected || root.promptSsid === netItem.modelData.ssid) ? Tokens.surfaceElevated : Tokens.surfacePressed
                            border.width: Tokens.borderWidth
                            border.color: (netItem.modelData.connected || root.promptSsid === netItem.modelData.ssid) ? Tokens.signal : Tokens.borderSubtle

                            RowLayout {
                                id: netItemRow
                                anchors.fill: parent
                                anchors.margins: Tokens.spaceXs
                                spacing: Tokens.spaceXs

                                TacticalIcon {
                                    iconName: "wifi"
                                    iconSize: 14
                                    color: netItem.modelData.connected ? Tokens.signal : Tokens.muted
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    Text {
                                        Layout.fillWidth: true
                                        text: netItem.modelData.ssid || ""
                                        color: netItem.modelData.connected ? Tokens.signal : Tokens.text
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontMicro
                                        font.bold: netItem.modelData.connected
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: (netItem.modelData.secured
                                                ? (netItem.isSaved ? (netItem.isAuto ? "SAVED // AUTO // WPA" : "SAVED // MANUAL // WPA") : "WPA/SECURED")
                                                : (netItem.isSaved ? (netItem.isAuto ? "SAVED // AUTO // OPEN" : "SAVED // MANUAL // OPEN") : "OPEN"))
                                            + " // " + netItem.modelData.signalStrength + "%"
                                        color: Tokens.muted
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontMicro
                                    }
                                }

                                TacticalButton {
                                    visible: netItem.isSaved
                                    text: "AUTO"
                                    active: netItem.isAuto
                                    variant: netItem.isAuto ? "primary" : "default"
                                    enabledState: root.bNet !== null && !root.bNet.wifiBusy
                                    implicitHeight: 24
                                    implicitWidth: 48
                                    reducedMotion: root.reducedMotion
                                    onClicked: {
                                        if (root.bNet && root.bNet.setNetworkAutoconnect) {
                                            root.bNet.setNetworkAutoconnect(netItem.modelData.ssid, !netItem.isAuto)
                                        }
                                    }
                                }

                                TacticalButton {
                                    visible: netItem.isSaved && !netItem.modelData.connected
                                    text: "FORGET"
                                    variant: "danger"
                                    enabledState: root.bNet !== null && !root.bNet.wifiBusy
                                    implicitHeight: 24
                                    implicitWidth: 58
                                    reducedMotion: root.reducedMotion
                                    onClicked: {
                                        if (root.bNet && root.bNet.forgetNetwork) {
                                            root.bNet.forgetNetwork(netItem.modelData.ssid)
                                        }
                                    }
                                }

                                TacticalButton {
                                    text: netItem.isConnecting ? "..." : (netItem.modelData.connected ? "DROP" : "LINK")
                                    variant: netItem.modelData.connected ? "primary" : "default"
                                    enabledState: root.bNet !== null && !root.bNet.wifiBusy
                                    implicitHeight: 24
                                    implicitWidth: 54
                                    reducedMotion: root.reducedMotion
                                    onClicked: {
                                        if (!root.bNet) return
                                        if (netItem.modelData.connected) {
                                            root.bNet.disconnectWifi()
                                        } else if (netItem.modelData.secured && !netItem.isSaved) {
                                            root.openPasswordPrompt(netItem.modelData.ssid)
                                        } else {
                                            root.bNet.connectNetwork(netItem.modelData.ssid)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            TacticalButton {
                Layout.fillWidth: true
                text: "NETWORK MANAGER"
                iconName: "settings"
                implicitHeight: Tokens.controlHeightSm
                reducedMotion: root.reducedMotion
                onClicked: {
                    if (root.bNet) root.bNet.openManager()
                    root.closeRequested()
                }
            }
        }

        // ---------------------------------------------------------------------
        // BLUETOOTH SUBMENU
        // ---------------------------------------------------------------------
        ColumnLayout {
            visible: root.submenuKind === "bluetooth"
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            TacticalToggle {
                Layout.fillWidth: true
                label: "BLUETOOTH ADAPTER"
                sublabel: !root.bBt || !root.bBt.available
                    ? "NO BLUETOOTH HARDWARE"
                    : (root.bBt.powered
                        ? (root.bBt.connectedDevice !== "" ? root.bBt.connectedDevice : "POWERED // IDLE")
                        : "RADIO DISABLED")
                iconName: (root.bBt && root.bBt.powered) ? "bluetooth" : "bluetooth-off"
                checked: root.bBt ? root.bBt.powered : false
                enabledState: root.bBt !== null && root.bBt.available
                reducedMotion: root.reducedMotion
                onToggled: if (root.bBt) root.bBt.togglePower()
            }

            Text {
                visible: root.bBt !== null && root.bBt.errorMessage !== ""
                Layout.fillWidth: true
                text: root.bBt ? root.bBt.errorMessage : ""
                color: Tokens.alert
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                wrapMode: Text.WordWrap
            }

            RowLayout {
                visible: root.bBt !== null && root.bBt.available && root.bBt.powered
                Layout.fillWidth: true
                spacing: Tokens.spaceXs

                Text {
                    Layout.fillWidth: true
                    text: "BLUETOOTH DEVICES"
                    color: Tokens.muted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.fontMicro
                    font.bold: true
                }

                TacticalButton {
                    text: (root.bBt && root.bBt.discovering) ? "STOP SCAN" : "SCAN"
                    active: root.bBt !== null && root.bBt.discovering
                    variant: (root.bBt && root.bBt.discovering) ? "primary" : "default"
                    implicitHeight: Tokens.controlHeightSm
                    reducedMotion: root.reducedMotion
                    onClicked: if (root.bBt && root.bBt.toggleScan) root.bBt.toggleScan()
                }
            }

            Flickable {
                visible: root.bBt !== null && root.bBt.available && root.bBt.powered
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(220, Math.max(36, btListCol.implicitHeight))
                contentWidth: width
                contentHeight: btListCol.implicitHeight
                clip: true

                ColumnLayout {
                    id: btListCol
                    width: parent.width
                    spacing: Tokens.spaceXs

                    Text {
                        visible: !root.bBt || !root.bBt.devices || root.bBt.devices.length === 0
                        Layout.fillWidth: true
                        text: (root.bBt && root.bBt.discovering)
                            ? "DISCOVERING NEARBY DEVICES..."
                            : "NO BLUETOOTH DEVICES IN RANGE"
                        color: Tokens.muted
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.fontMicro
                    }

                    Repeater {
                        model: (root.bBt && root.bBt.devices) ? root.bBt.devices : []
                        delegate: Rectangle {
                            id: btItem
                            required property var modelData
                            readonly property bool isPaired: btItem.modelData.paired !== false
                            readonly property bool isTrusted: btItem.modelData.trusted === true
                            readonly property bool isPairing: btItem.modelData.pairing === true
                            Layout.fillWidth: true
                            implicitHeight: btItemRow.implicitHeight + Tokens.spaceXs * 2
                            color: btItem.modelData.connected ? Tokens.surfaceElevated : Tokens.surfacePressed
                            border.width: Tokens.borderWidth
                            border.color: btItem.modelData.connected ? Tokens.signal : Tokens.borderSubtle

                            RowLayout {
                                id: btItemRow
                                anchors.fill: parent
                                anchors.margins: Tokens.spaceXs
                                spacing: Tokens.spaceXs

                                TacticalIcon {
                                    iconName: btItem.modelData.connected ? "bluetooth" : "bluetooth-off"
                                    iconSize: 14
                                    color: btItem.modelData.connected ? Tokens.signal : Tokens.muted
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    Text {
                                        Layout.fillWidth: true
                                        text: btItem.modelData.name || btItem.modelData.address
                                        color: btItem.modelData.connected ? Tokens.signal : Tokens.text
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontMicro
                                        font.bold: btItem.modelData.connected
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: (btItem.isPairing
                                                ? "PAIRING..."
                                                : (btItem.modelData.connected
                                                    ? (btItem.isTrusted ? "CONNECTED // AUTO" : "CONNECTED")
                                                    : (btItem.isPaired ? (btItem.isTrusted ? "PAIRED // AUTO" : "PAIRED") : "AVAILABLE")))
                                            + (btItem.modelData.battery >= 0 ? (" // BAT " + btItem.modelData.battery + "%") : "")
                                        color: Tokens.muted
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontMicro
                                    }
                                }

                                TacticalButton {
                                    visible: btItem.isPaired && !btItem.isPairing
                                    text: "AUTO"
                                    active: btItem.isTrusted
                                    variant: btItem.isTrusted ? "primary" : "default"
                                    implicitHeight: 24
                                    implicitWidth: 48
                                    reducedMotion: root.reducedMotion
                                    onClicked: if (root.bBt && root.bBt.setDeviceAutoConnect) root.bBt.setDeviceAutoConnect(btItem.modelData.address, !btItem.isTrusted)
                                }

                                TacticalButton {
                                    visible: btItem.isPaired && !btItem.modelData.connected && !btItem.isPairing
                                    text: "FORGET"
                                    variant: "danger"
                                    implicitHeight: 24
                                    implicitWidth: 58
                                    reducedMotion: root.reducedMotion
                                    onClicked: if (root.bBt && root.bBt.forgetDevice) root.bBt.forgetDevice(btItem.modelData.address)
                                }

                                TacticalButton {
                                    text: btItem.isPairing
                                        ? "..."
                                        : (btItem.modelData.connected ? "DROP" : (btItem.isPaired ? "LINK" : "PAIR"))
                                    variant: btItem.modelData.connected ? "primary" : "default"
                                    enabledState: !btItem.isPairing
                                    implicitHeight: 24
                                    implicitWidth: 54
                                    reducedMotion: root.reducedMotion
                                    onClicked: if (root.bBt) root.bBt.toggleDevice(btItem.modelData.address)
                                }
                            }
                        }
                    }
                }
            }

            TacticalButton {
                Layout.fillWidth: true
                text: "BLUETOOTH MANAGER"
                iconName: "settings"
                implicitHeight: Tokens.controlHeightSm
                reducedMotion: root.reducedMotion
                onClicked: {
                    if (root.bBt) root.bBt.openManager()
                    root.closeRequested()
                }
            }
        }

        // ---------------------------------------------------------------------
        // AUDIO SUBMENU
        // ---------------------------------------------------------------------
        ColumnLayout {
            visible: root.submenuKind === "audio"
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            TacticalSlider {
                Layout.fillWidth: true
                label: root.bAud && root.bAud.available ? ("OUT // " + root.bAud.sinkName) : "AUDIO UNAVAILABLE"
                iconName: (root.bAud && root.bAud.muted) ? "audio-muted" : "audio"
                value: root.bAud ? root.bAud.volume : 0
                mutedState: root.bAud ? root.bAud.muted : true
                enabledState: root.bAud !== null && root.bAud.available
                reducedMotion: root.reducedMotion
                onValueEdited: function(v) { if (root.bAud) root.bAud.setVolume(v) }
                onIconClicked: if (root.bAud) root.bAud.toggleMute()
            }

            TacticalSlider {
                visible: root.bAud !== null && root.bAud.micAvailable
                Layout.fillWidth: true
                label: "MIC // INPUT GAIN"
                iconName: (root.bAud && root.bAud.micMuted) ? "mic-muted" : "mic"
                value: root.bAud ? root.bAud.micVolume : 0
                mutedState: root.bAud ? root.bAud.micMuted : true
                enabledState: root.bAud !== null && root.bAud.available && root.bAud.micAvailable
                reducedMotion: root.reducedMotion
                onValueEdited: function(v) { if (root.bAud) root.bAud.setMicVolume(v) }
                onIconClicked: if (root.bAud) root.bAud.toggleMicMute()
            }

            Text {
                visible: root.bAud !== null && root.bAud.sinks && root.bAud.sinks.length > 0
                Layout.fillWidth: true
                text: "OUTPUT SINKS"
                color: Tokens.muted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                font.bold: true
            }

            Flickable {
                visible: root.bAud !== null && root.bAud.sinks && root.bAud.sinks.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(130, sinkListCol.implicitHeight)
                contentWidth: width
                contentHeight: sinkListCol.implicitHeight
                clip: true

                ColumnLayout {
                    id: sinkListCol
                    width: parent.width
                    spacing: Tokens.spaceXs

                    Repeater {
                        model: (root.bAud && root.bAud.sinks) ? root.bAud.sinks : []
                        delegate: TacticalButton {
                            id: sinkBtn
                            required property var modelData
                            Layout.fillWidth: true
                            text: sinkBtn.modelData.name || sinkBtn.modelData.description || "Sink"
                            iconName: sinkBtn.modelData.active ? "check" : "audio"
                            active: sinkBtn.modelData.active === true
                            variant: sinkBtn.modelData.active ? "primary" : "default"
                            implicitHeight: Tokens.controlHeightSm
                            reducedMotion: root.reducedMotion
                            onClicked: if (root.bAud) root.bAud.selectSink(sinkBtn.modelData.id)
                        }
                    }
                }
            }

            Text {
                visible: root.bAud !== null && root.bAud.sources && root.bAud.sources.length > 0
                Layout.fillWidth: true
                text: "INPUT SOURCES"
                color: Tokens.muted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                font.bold: true
            }

            Flickable {
                visible: root.bAud !== null && root.bAud.sources && root.bAud.sources.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(110, srcListCol.implicitHeight)
                contentWidth: width
                contentHeight: srcListCol.implicitHeight
                clip: true

                ColumnLayout {
                    id: srcListCol
                    width: parent.width
                    spacing: Tokens.spaceXs

                    Repeater {
                        model: (root.bAud && root.bAud.sources) ? root.bAud.sources : []
                        delegate: TacticalButton {
                            id: srcBtn
                            required property var modelData
                            Layout.fillWidth: true
                            text: srcBtn.modelData.name || "Source"
                            iconName: srcBtn.modelData.active ? "check" : "mic"
                            active: srcBtn.modelData.active === true
                            variant: srcBtn.modelData.active ? "primary" : "default"
                            implicitHeight: Tokens.controlHeightSm
                            reducedMotion: root.reducedMotion
                            onClicked: if (root.bAud) root.bAud.selectSource(srcBtn.modelData.id)
                        }
                    }
                }
            }
        }

        // ---------------------------------------------------------------------
        // BATTERY & POWER PROFILE SUBMENU
        // ---------------------------------------------------------------------
        ColumnLayout {
            visible: root.submenuKind === "battery"
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: batBoxCol.implicitHeight + Tokens.spaceSm * 2
                color: Tokens.surfacePressed
                border.width: Tokens.borderWidth
                border.color: Tokens.borderSubtle

                ColumnLayout {
                    id: batBoxCol
                    anchors.fill: parent
                    anchors.margins: Tokens.spaceSm
                    spacing: Tokens.spaceXs

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceXs

                        TacticalIcon {
                            iconName: (root.bBat && root.bBat.charging) ? "battery-charging" : "battery"
                            iconSize: 15
                            color: (root.bBat && root.bBat.available) ? Tokens.signal : Tokens.muted
                        }

                        Text {
                            Layout.fillWidth: true
                            text: (root.bBat && root.bBat.available)
                                ? (root.bBat.percentage + "% // " + root.bBat.stateLabel)
                                : "AC DIRECT (NO BATTERY)"
                            color: Tokens.text
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.fontLabel
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: root.bBat !== null && root.bBat.available && root.bBat.timeRemaining !== ""
                            text: root.bBat ? root.bBat.timeRemaining : ""
                            color: Tokens.muted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.fontMicro
                        }
                    }

                    SegmentedMeter {
                        visible: root.bBat !== null && root.bBat.available
                        Layout.fillWidth: true
                        segments: 12
                        value: root.bBat ? (root.bBat.percentage / 100.0) : 0.0
                        tone: (root.bBat && root.bBat.percentage <= 15 && !root.bBat.charging) ? "alert" : "signal"
                        reducedMotion: root.reducedMotion
                    }
                }
            }

            Text {
                visible: root.bBat !== null && root.bBat.errorMessage !== ""
                Layout.fillWidth: true
                text: root.bBat ? root.bBat.errorMessage : ""
                color: Tokens.alert
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                wrapMode: Text.WordWrap
            }

            Text {
                visible: root.bBat !== null && (root.bBat.available || root.bBat.powerProfilesAvailable)
                Layout.fillWidth: true
                text: "POWER PROFILE"
                color: Tokens.muted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                font.bold: true
            }

            ColumnLayout {
                visible: root.bBat !== null && (root.bBat.available || root.bBat.powerProfilesAvailable)
                Layout.fillWidth: true
                spacing: Tokens.spaceXs

                Repeater {
                    model: ["power-saver", "balanced", "performance"]
                    delegate: TacticalButton {
                        id: profBtn
                        required property string modelData
                        Layout.fillWidth: true
                        text: profBtn.modelData.toUpperCase()
                        iconName: (root.bBat && root.bBat.powerProfile === profBtn.modelData) ? "check" : "cpu"
                        active: root.bBat !== null && root.bBat.powerProfile === profBtn.modelData
                        variant: active ? "primary" : "default"
                        implicitHeight: Tokens.controlHeightSm
                        reducedMotion: root.reducedMotion
                        onClicked: if (root.bBat) root.bBat.setPowerProfile(profBtn.modelData)
                    }
                }
            }

            RowLayout {
                visible: root.bBat !== null && root.bBat.chargeModesAvailable
                Layout.fillWidth: true
                spacing: Tokens.spaceXs

                Text {
                    Layout.fillWidth: true
                    text: "CHARGING MODE"
                    color: Tokens.muted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.fontMicro
                    font.bold: true
                }

                StatusPill {
                    text: (root.bBat && root.bBat.chargeModeBusy)
                        ? "APPLYING..."
                        : (root.bBat && root.bBat.chargeMode !== "" ? root.bBat.chargeMode.toUpperCase() : "UNKNOWN")
                    tone: (root.bBat && root.bBat.chargeModeBusy) ? "warning" : "signal"
                }
            }

            ColumnLayout {
                visible: root.bBat !== null && root.bBat.chargeModesAvailable
                Layout.fillWidth: true
                spacing: Tokens.spaceXs

                Repeater {
                    model: [
                        { id: "fast", label: "FAST CHARGE // RAPID", icon: "battery-charging" },
                        { id: "normal", label: "NORMAL // STANDARD 100%", icon: "battery" },
                        { id: "conservation", label: "CONSERVATION // SAVE (~80%)", icon: "check" }
                    ]
                    delegate: TacticalButton {
                        id: chgBtn
                        required property var modelData
                        readonly property bool supported: root.bBat !== null && (!root.bBat.chargeModes || root.bBat.chargeModes.length === 0 || root.bBat.chargeModes.indexOf(chgBtn.modelData.id) !== -1)
                        readonly property bool isCurrent: root.bBat !== null && root.bBat.chargeMode === chgBtn.modelData.id
                        Layout.fillWidth: true
                        visible: chgBtn.supported
                        text: chgBtn.modelData.label
                        iconName: chgBtn.isCurrent ? "check" : chgBtn.modelData.icon
                        active: chgBtn.isCurrent
                        variant: chgBtn.isCurrent ? "primary" : "default"
                        enabledState: chgBtn.supported && root.bBat !== null && !root.bBat.chargeModeBusy
                        implicitHeight: Tokens.controlHeightSm
                        reducedMotion: root.reducedMotion
                        onClicked: if (root.bBat) root.bBat.setChargeMode(chgBtn.modelData.id)
                    }
                }
            }

            Text {
                visible: !root.bBat || (!root.bBat.available && !root.bBat.powerProfilesAvailable && !root.bBat.chargeModesAvailable)
                Layout.fillWidth: true
                text: "POWER-PROFILES-DAEMON NOT AVAILABLE"
                color: Tokens.muted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                wrapMode: Text.WordWrap
            }
        }

        // ---------------------------------------------------------------------
        // DBUSMENU TRAY POPOVER
        // ---------------------------------------------------------------------
        ColumnLayout {
            visible: root.submenuKind === "tray"
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            RowLayout {
                visible: root.menuDepth > 0 || !root.trayOnlyMenu
                Layout.fillWidth: true
                spacing: Tokens.spaceXs

                TacticalButton {
                    visible: root.menuDepth > 0
                    text: "BACK"
                    iconName: "chevron-left"
                    implicitHeight: Tokens.controlHeightSm
                    implicitWidth: 78
                    reducedMotion: root.reducedMotion
                    onClicked: root.menuBackRequested()
                }

                Item { Layout.fillWidth: true }

                TacticalButton {
                    visible: !root.trayOnlyMenu
                    text: "ACTIVATE APP"
                    iconName: "grid"
                    variant: "default"
                    implicitHeight: Tokens.controlHeightSm
                    Layout.fillWidth: root.menuDepth === 0
                    reducedMotion: root.reducedMotion
                    onClicked: root.trayActivateRequested()
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(300, Math.max(42, trayMenuCol.implicitHeight))
                contentWidth: width
                contentHeight: trayMenuCol.implicitHeight
                clip: true

                ColumnLayout {
                    id: trayMenuCol
                    width: parent.width
                    spacing: 2

                    Text {
                        visible: !root.menuEntries || root.menuEntries.length === 0
                        Layout.fillWidth: true
                        text: "NO DBUS MENU ENTRIES"
                        color: Tokens.muted
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.fontMicro
                    }

                    Repeater {
                        model: root.menuEntries ? root.menuEntries : []
                        delegate: Item {
                            id: menuRow
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: menuRow.modelData.isSeparator ? 7 : 28

                            HudDivider {
                                visible: menuRow.modelData.isSeparator === true
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Rectangle {
                                visible: menuRow.modelData.isSeparator !== true
                                anchors.fill: parent
                                color: (menuRowMouse.containsMouse && menuRow.modelData.enabled !== false)
                                    ? Tokens.surfaceElevated
                                    : Tokens.surfacePressed
                                border.width: Tokens.borderWidth
                                border.color: (menuRowMouse.containsMouse && menuRow.modelData.enabled !== false)
                                    ? Tokens.signal
                                    : Tokens.borderSubtle

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Tokens.spaceSm
                                    anchors.rightMargin: Tokens.spaceSm
                                    spacing: Tokens.spaceXs

                                    Rectangle {
                                        visible: Number(menuRow.modelData.buttonType || 0) !== 0
                                        Layout.preferredWidth: 14
                                        Layout.preferredHeight: 14
                                        color: menuRow.modelData.checked ? Tokens.signal : "transparent"
                                        border.width: Tokens.borderWidth
                                        border.color: menuRow.modelData.checked ? Tokens.signal : Tokens.borderStrong
                                        radius: menuRow.modelData.isRadio ? 7 : Tokens.radiusNone

                                        TacticalIcon {
                                            visible: menuRow.modelData.checked === true
                                            anchors.centerIn: parent
                                            iconName: "check"
                                            iconSize: 10
                                            color: Tokens.textOnSignal
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: String(menuRow.modelData.text || "")
                                        color: menuRow.modelData.enabled !== false ? Tokens.text : Tokens.textDisabled
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontMicro
                                        font.bold: menuRowMouse.containsMouse && menuRow.modelData.enabled !== false
                                        elide: Text.ElideRight
                                    }

                                    TacticalIcon {
                                        visible: menuRow.modelData.hasChildren === true
                                        iconName: "chevron-right"
                                        iconSize: 12
                                        color: Tokens.signal
                                    }
                                }

                                MouseArea {
                                    id: menuRowMouse
                                    anchors.fill: parent
                                    enabled: menuRow.modelData.isSeparator !== true && menuRow.modelData.enabled !== false
                                    hoverEnabled: true
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.menuEntryTriggered(Number(menuRow.modelData.index))
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
