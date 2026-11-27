pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../ui/tokens"
import "../../ui/components" as Ui

Variants {
    id: root

    required property var backend
    property bool launcherOpen: false
    property bool controlCenterOpen: false
    property bool notificationsOpen: false
    property bool sessionOpen: false
    property bool settingsOpen: false
    property bool calendarOpen: false
    property string activeSubmenu: ""
    property string activeTrayItemId: ""
    property string activeMonitorKey: ""
    property real activeAnchorX: 0
    property real activeAnchorY: 0
    property real activeAnchorW: 1
    property real activeAnchorH: 1

    readonly property var settingsObj: (root.backend && root.backend.settings) ? root.backend.settings : null
    readonly property string hudPos: settingsObj ? settingsObj.hudPosition : "top"
    readonly property bool allMonitors: settingsObj ? settingsObj.hudMultiMonitorAll : true

    signal launcherRequested()
    signal controlCenterRequested()
    signal notificationsRequested()
    signal sessionMenuRequested()
    signal settingsRequested()
    signal calendarRequested()
    signal submenuRequested(string kind, string monitorKey, real ax, real ay, real aw, real ah)
    signal trayMenuRequested(string itemId, string monitorKey, real ax, real ay, real aw, real ah)
    signal closeSubmenuRequested()

    model: Quickshell.screens

    PanelWindow {
        id: hudWin
        required property var modelData
        readonly property string monitorKey: (hudWin.modelData && hudWin.modelData.name) ? String(hudWin.modelData.name) : "default"
        readonly property bool showOnScreen: root.allMonitors || (Quickshell.screens.length === 0) || (modelData === Quickshell.screens[0])
        readonly property bool hasActivePopover: hudWin.showOnScreen && root.activeSubmenu !== "" && (root.activeMonitorKey === "" || root.activeMonitorKey === hudWin.monitorKey)

        screen: modelData
        visible: showOnScreen && hudBar.shown
        anchors {
            top: root.hudPos === "top"
            bottom: root.hudPos === "bottom"
            left: true
            right: true
        }
        implicitHeight: (showOnScreen && hudBar.shown) ? (Tokens.hudHeight + Tokens.hudInset * 2) : 0
        exclusionMode: (showOnScreen && hudBar.shown) ? ExclusionMode.Auto : ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "marathon-hud"
        color: "transparent"

        Ui.TopHudBar {
            id: hudBar
            anchors.fill: parent
            anchors.margins: Tokens.hudInset
            backend: root.backend
            monitorName: hudWin.modelData ? (hudWin.modelData.name || "") : ""
            launcherOpen: root.launcherOpen
            controlCenterOpen: root.controlCenterOpen
            notificationsOpen: root.notificationsOpen
            sessionOpen: root.sessionOpen
            settingsOpen: root.settingsOpen
            calendarOpen: root.calendarOpen
            activeSubmenu: hudWin.hasActivePopover ? root.activeSubmenu : ""
            activeTrayItemId: hudWin.hasActivePopover ? root.activeTrayItemId : ""

            onLauncherRequested: root.launcherRequested()
            onControlCenterRequested: root.controlCenterRequested()
            onNotificationsRequested: root.notificationsRequested()
            onSessionMenuRequested: root.sessionMenuRequested()
            onSettingsRequested: root.settingsRequested()
            onCalendarRequested: root.calendarRequested()
            onSubmenuRequested: function(kind, ax, ay, aw, ah) {
                root.submenuRequested(kind, hudWin.monitorKey, ax, ay, aw, ah)
            }
            onTrayMenuRequested: function(itemId, ax, ay, aw, ah) {
                root.trayMenuRequested(itemId, hudWin.monitorKey, ax, ay, aw, ah)
            }
        }

        HudPopoverWindow {
            backend: root.backend
            parentScreen: hudWin.modelData
            open: hudWin.hasActivePopover
            submenuKind: hudWin.hasActivePopover ? root.activeSubmenu : ""
            trayItemId: hudWin.hasActivePopover ? root.activeTrayItemId : ""
            anchorX: root.activeAnchorX
            anchorY: root.activeAnchorY
            anchorW: root.activeAnchorW
            anchorH: root.activeAnchorH
            hudPosition: root.hudPos
            onCloseRequested: root.closeSubmenuRequested()
        }
    }
}
