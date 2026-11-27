pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../tokens"

RowLayout {
    id: root

    required property var audio
    required property var network
    required property var bluetooth
    required property var battery
    required property var notifications
    property var settings: null
    property bool compact: false
    property bool controlCenterOpen: false
    property bool notificationsOpen: false
    property bool settingsOpen: false
    property bool reducedMotion: false
    property string activeSubmenu: ""

    signal controlCenterRequested()
    signal notificationsRequested()
    signal settingsRequested()
    signal submenuRequested(string kind, real anchorX, real anchorY, real anchorW, real anchorH)

    function _emitSubmenu(kind, chipItem) {
        if (!chipItem) return
        if (chipItem.activeFocus) chipItem.focus = false
        var pt = chipItem.mapToItem(null, 0, 0)
        root.submenuRequested(kind, pt.x, pt.y, chipItem.width, chipItem.height)
    }

    readonly property bool showNet: settings ? settings.showNetworkPill : true
    readonly property bool showAud: settings ? settings.showAudioPill : true
    readonly property bool showBat: settings ? settings.showBatteryPill : true

    spacing: Tokens.spaceXs

    // Network telemetry chip (click to open Network & Wi-Fi submenu)
    Rectangle {
        id: netChip
        objectName: "hudNetChip"
        visible: root.showNet
        readonly property bool isOpen: root.activeSubmenu === "network"
        readonly property bool isOffline: !root.network || !root.network.available || !root.network.connected
        readonly property string labelStr: {
            if (!root.network || !root.network.available) return "NET:N/A"
            if (!root.network.connected) return "OFFLINE"
            if (root.network.wifiConnected && root.network.wifiSsid !== "") return root.network.wifiSsid
            if (root.network.ethernetConnected) return "ETH"
            if (root.network.connectionType === "ethernet") return "ETH"
            return root.network.ssid
        }
        Layout.preferredWidth: visible ? (netRow.implicitWidth + Tokens.spaceSm * 2) : 0
        Layout.minimumWidth: Layout.preferredWidth
        Layout.preferredHeight: Tokens.controlHeightSm
        radius: Tokens.radiusPill
        color: isOpen ? Tokens.surfaceElevated : (isOffline ? Tokens.alertSurface : (netMouse.containsMouse ? Tokens.surfaceElevated : Tokens.surface))
        border.width: activeFocus ? Tokens.focusBorderWidth : Tokens.borderWidth
        border.color: (activeFocus || isOpen) ? Tokens.signal : (isOffline ? Tokens.alert : (netMouse.containsMouse ? Tokens.borderStrong : Tokens.border))
        activeFocusOnTab: visible || activeFocus

        RowLayout {
            id: netRow
            anchors.centerIn: parent
            spacing: Tokens.spaceXs

            TacticalIcon {
                iconName: netChip.isOffline ? "wifi-off" : (root.network.ethernetConnected && !root.network.wifiConnected ? "ethernet" : "wifi")
                iconSize: 13
                color: netChip.isOffline ? Tokens.alert : (netChip.isOpen ? Tokens.signal : Tokens.signalMuted)
            }

            Text {
                visible: !root.compact || netChip.isOffline
                Layout.maximumWidth: 96
                text: netChip.labelStr
                color: netChip.isOffline ? Tokens.alert : Tokens.text
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                font.bold: netChip.isOffline || netChip.isOpen
                elide: Text.ElideRight
            }
        }

        Keys.onReturnPressed: root._emitSubmenu("network", netChip)
        Keys.onSpacePressed: root._emitSubmenu("network", netChip)

        MouseArea {
            id: netMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root._emitSubmenu("network", netChip)
        }
    }

    // Bluetooth telemetry chip (shown when adapter exists; click to open BT submenu)
    Rectangle {
        id: btChip
        objectName: "hudBtChip"
        visible: root.bluetooth && root.bluetooth.available
        readonly property bool isOpen: root.activeSubmenu === "bluetooth"
        Layout.preferredWidth: visible ? (btRow.implicitWidth + Tokens.spaceSm * 2) : 0
        Layout.minimumWidth: Layout.preferredWidth
        Layout.preferredHeight: Tokens.controlHeightSm
        radius: Tokens.radiusPill
        color: (isOpen || btMouse.containsMouse) ? Tokens.surfaceElevated : Tokens.surface
        border.width: activeFocus ? Tokens.focusBorderWidth : Tokens.borderWidth
        border.color: (activeFocus || isOpen)
            ? Tokens.signal
            : ((root.bluetooth && root.bluetooth.powered && root.bluetooth.connectedDevice !== "")
                ? Tokens.borderStrong
                : (btMouse.containsMouse ? Tokens.borderStrong : Tokens.border))
        activeFocusOnTab: visible || activeFocus

        RowLayout {
            id: btRow
            anchors.centerIn: parent
            spacing: Tokens.space2xs

            TacticalIcon {
                iconName: (root.bluetooth && root.bluetooth.powered) ? "bluetooth" : "bluetooth-off"
                iconSize: 13
                color: (root.bluetooth && root.bluetooth.powered) ? (btChip.isOpen ? Tokens.signal : Tokens.signalMuted) : Tokens.muted
            }

            Text {
                visible: !root.compact && root.bluetooth && root.bluetooth.powered && root.bluetooth.connectedDevice !== ""
                text: "BT"
                color: Tokens.text
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                font.bold: btChip.isOpen
            }
        }

        Keys.onReturnPressed: if (root.bluetooth && root.bluetooth.available) root._emitSubmenu("bluetooth", btChip)
        Keys.onSpacePressed: if (root.bluetooth && root.bluetooth.available) root._emitSubmenu("bluetooth", btChip)

        MouseArea {
            id: btMouse
            anchors.fill: parent
            enabled: root.bluetooth && root.bluetooth.available
            hoverEnabled: true
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root._emitSubmenu("bluetooth", btChip)
        }
    }

    // Audio telemetry chip (left-click: Audio submenu, right/middle-click: mute, scroll: volume)
    Rectangle {
        id: audioChip
        objectName: "hudAudioChip"
        visible: root.showAud
        readonly property bool avail: root.audio && root.audio.available
        readonly property bool isMuted: !avail || root.audio.muted
        readonly property bool isOpen: root.activeSubmenu === "audio"
        Layout.preferredWidth: visible ? (audRow.implicitWidth + Tokens.spaceSm * 2) : 0
        Layout.minimumWidth: Layout.preferredWidth
        Layout.preferredHeight: Tokens.controlHeightSm
        radius: Tokens.radiusPill
        color: isOpen
            ? Tokens.surfaceElevated
            : ((audMouse.containsMouse && avail)
                ? Tokens.surfaceElevated
                : ((avail && isMuted) ? Tokens.alertSurface : Tokens.surface))
        border.width: activeFocus ? Tokens.focusBorderWidth : Tokens.borderWidth
        border.color: (activeFocus || isOpen)
            ? Tokens.signal
            : (!avail
                ? Tokens.borderSubtle
                : (isMuted ? Tokens.alert : (audMouse.containsMouse ? Tokens.borderStrong : Tokens.border)))
        activeFocusOnTab: avail || activeFocus

        RowLayout {
            id: audRow
            anchors.centerIn: parent
            spacing: Tokens.spaceXs

            TacticalIcon {
                iconName: audioChip.isMuted ? "audio-muted" : "audio"
                iconSize: 13
                color: !audioChip.avail ? Tokens.textDisabled : (audioChip.isMuted ? Tokens.alert : (audioChip.isOpen ? Tokens.signal : Tokens.signalMuted))
            }

            Text {
                text: !audioChip.avail ? "N/A" : (audioChip.isMuted ? "MUTE" : Math.round(root.audio.volume * 100) + "%")
                color: !audioChip.avail ? Tokens.textDisabled : (audioChip.isMuted ? Tokens.alert : Tokens.text)
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                font.bold: true
            }
        }

        Keys.onReturnPressed: root._emitSubmenu("audio", audioChip)
        Keys.onSpacePressed: root._emitSubmenu("audio", audioChip)
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_M && audioChip.avail) {
                root.audio.toggleMute()
                event.accepted = true
            }
        }

        MouseArea {
            id: audMouse
            anchors.fill: parent
            enabled: audioChip.avail
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: audioChip.avail ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: function(mouse) {
                if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                    root.audio.toggleMute()
                } else {
                    root._emitSubmenu("audio", audioChip)
                }
            }
            onWheel: function(wheel) {
                var step = wheel.angleDelta.y > 0 ? 0.05 : -0.05
                root.audio.setVolume(root.audio.volume + step)
                wheel.accepted = true
            }
        }
    }

    // Battery & power indicator (click to open Power & Profile submenu)
    Rectangle {
        id: batChip
        objectName: "hudBatChip"
        visible: root.showBat
        readonly property bool avail: root.battery && root.battery.available
        readonly property bool isLow: avail && root.battery.percentage <= 15 && !root.battery.charging
        readonly property bool isOpen: root.activeSubmenu === "battery"
        Layout.preferredWidth: visible ? (batRow.implicitWidth + Tokens.spaceSm * 2) : 0
        Layout.minimumWidth: Layout.preferredWidth
        Layout.preferredHeight: Tokens.controlHeightSm
        radius: Tokens.radiusPill
        color: isOpen ? Tokens.surfaceElevated : (isLow ? Tokens.alertSurface : (batMouse.containsMouse ? Tokens.surfaceElevated : Tokens.surface))
        border.width: activeFocus ? Tokens.focusBorderWidth : Tokens.borderWidth
        border.color: (activeFocus || isOpen) ? Tokens.signal : (isLow ? Tokens.alert : (batMouse.containsMouse ? Tokens.borderStrong : Tokens.border))
        activeFocusOnTab: visible || activeFocus

        RowLayout {
            id: batRow
            anchors.centerIn: parent
            spacing: Tokens.spaceXs

            TacticalIcon {
                visible: batChip.avail
                iconName: (root.battery && root.battery.charging) ? "battery-charging" : "battery"
                iconSize: 13
                color: batChip.isLow ? Tokens.alert : (root.battery && root.battery.charging ? Tokens.signalMuted : Tokens.muted)
            }

            Text {
                text: batChip.avail ? (root.battery.percentage + "%") : "AC"
                color: batChip.isLow ? Tokens.alert : (batChip.avail ? Tokens.text : Tokens.muted)
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                font.bold: batChip.isLow || batChip.isOpen
            }
        }

        Keys.onReturnPressed: root._emitSubmenu("battery", batChip)
        Keys.onSpacePressed: root._emitSubmenu("battery", batChip)

        MouseArea {
            id: batMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root._emitSubmenu("battery", batChip)
        }
    }

    // Notifications / DND trigger
    TacticalButton {
        id: notifBtn
        objectName: "hudNotifBtn"
        text: (root.notifications && root.notifications.dnd)
            ? "DND"
            : ((root.notifications && root.notifications.unreadCount > 0) ? String(root.notifications.unreadCount) : "0")
        iconName: (root.notifications && root.notifications.dnd) ? "bell-off" : "bell"
        active: root.notificationsOpen
        variant: root.notificationsOpen ? "primary" : "default"
        Layout.preferredWidth: Math.max(48, text.length * 7 + 30)
        Layout.minimumWidth: Layout.preferredWidth
        Layout.preferredHeight: Tokens.controlHeightSm
        reducedMotion: root.reducedMotion
        onClicked: root.notificationsRequested()
    }

    // Control Center trigger
    TacticalButton {
        id: ctrlBtn
        objectName: "hudCtrlBtn"
        text: root.compact ? "" : "CTRL"
        iconName: "settings"
        active: root.controlCenterOpen
        variant: root.controlCenterOpen ? "primary" : "default"
        Layout.preferredWidth: root.compact ? 30 : 68
        Layout.minimumWidth: Layout.preferredWidth
        Layout.preferredHeight: Tokens.controlHeightSm
        reducedMotion: root.reducedMotion
        onClicked: root.controlCenterRequested()
    }

    // Settings Hub trigger (Super+,)
    TacticalButton {
        id: hubBtn
        objectName: "hudHubBtn"
        text: root.compact ? "" : "HUB"
        iconName: "grid"
        active: root.settingsOpen
        variant: root.settingsOpen ? "primary" : "default"
        Layout.preferredWidth: root.compact ? 28 : 58
        Layout.minimumWidth: Layout.preferredWidth
        Layout.preferredHeight: Tokens.controlHeightSm
        reducedMotion: root.reducedMotion
        onClicked: root.settingsRequested()
    }
}
