import QtQuick
import Quickshell.Bluetooth
import Quickshell.Io

QtObject {
    id: root

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    property bool loading: false
    property string errorMessage: available ? "" : "BLUETOOTH ADAPTER ABSENT"

    readonly property bool powered: adapter ? (adapter.enabled === true) : false
    readonly property bool discovering: adapter ? (adapter.discovering === true) : false
    property string busyAddress: ""

    property Timer scanAutoStop: Timer {
        interval: 15000
        repeat: false
        onTriggered: root.stopScan()
    }

    readonly property var devices: {
        var out = []
        if (!adapter || !adapter.devices || !adapter.devices.values) return out
        var list = adapter.devices.values
        for (var i = 0; i < list.length; ++i) {
            var d = list[i]
            if (!d) continue
            out.push({
                address: String(d.address || ""),
                name: String(d.deviceName || d.name || d.address || "BT Device"),
                connected: d.connected === true,
                paired: (d.paired === true || d.bonded === true),
                trusted: d.trusted === true,
                pairing: d.pairing === true,
                battery: d.batteryAvailable ? Math.round(d.battery * 100) : -1
            })
        }
        return out
    }

    readonly property string connectedDevice: {
        for (var i = 0; i < devices.length; ++i) {
            if (devices[i].connected) return devices[i].name
        }
        return ""
    }

    function startScan() {
        if (!available || !powered) return
        errorMessage = ""
        adapter.discovering = true
        scanAutoStop.restart()
    }

    function stopScan() {
        scanAutoStop.stop()
        if (adapter && adapter.discovering) {
            adapter.discovering = false
        }
    }

    function toggleScan() {
        if (discovering) stopScan()
        else startScan()
    }

    function togglePower() {
        if (!available) return
        stopScan()
        busyAddress = ""
        adapter.enabled = !adapter.enabled
    }

    property Process managerProc: Process {
        command: ["blueman-manager"]
        onExited: function(code, _status) {
            if (code !== 0) root.errorMessage = "INSTALL blueman FOR PAIRING / PIN / TRUST"
        }
    }
    function openManager() {
        if (!managerProc.running) managerProc.running = true
    }

    function toggleDevice(address) {
        if (!available || !powered || !adapter.devices || !adapter.devices.values) return
        errorMessage = ""
        var list = adapter.devices.values
        for (var i = 0; i < list.length; ++i) {
            var d = list[i]
            if (d && String(d.address) === String(address)) {
                if (d.connected) {
                    d.disconnect()
                } else if (d.paired || d.bonded) {
                    d.trusted = true
                    d.connect()
                } else {
                    busyAddress = String(address)
                    d.trusted = true
                    d.pair()
                }
                return
            }
        }
    }

    function setDeviceAutoConnect(address, enabled) {
        if (!available || !adapter.devices || !adapter.devices.values) return
        errorMessage = ""
        var list = adapter.devices.values
        for (var i = 0; i < list.length; ++i) {
            var d = list[i]
            if (d && String(d.address) === String(address)) {
                d.trusted = (enabled === true)
                return
            }
        }
    }

    function forgetDevice(address) {
        if (!available || !adapter.devices || !adapter.devices.values) return
        errorMessage = ""
        var list = adapter.devices.values
        for (var i = 0; i < list.length; ++i) {
            var d = list[i]
            if (d && String(d.address) === String(address)) {
                if (d.connected) d.disconnect()
                d.forget()
                return
            }
        }
    }
}
