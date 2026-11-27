import QtQuick

QtObject {
    id: root

    property WorkspacesAdapter workspaces: WorkspacesAdapter {}
    property ActiveWindowAdapter activeWindow: ActiveWindowAdapter {}
    property AudioAdapter audio: AudioAdapter {}
    property NetworkAdapter network: NetworkAdapter {}
    property BluetoothAdapter bluetooth: BluetoothAdapter {}
    property BatteryAdapter battery: BatteryAdapter {}
    property BrightnessAdapter brightness: BrightnessAdapter {}
    property NotificationsAdapter notifications: NotificationsAdapter {}
    property SessionAdapter session: SessionAdapter {}
    property LauncherAdapter launcher: LauncherAdapter {}
    property AppearanceAdapter appearance: AppearanceAdapter {}
    property SettingsAdapter settings: SettingsAdapter {}
    property MediaAdapter media: MediaAdapter {}
    property UtilitiesAdapter utilities: UtilitiesAdapter {}
    property TrayAdapter tray: TrayAdapter {}
    property KeyboardAdapter keyboard: KeyboardAdapter {}

    property bool _syncingAppearance: false

    property Connections _settingsToAppearance: Connections {
        target: root.settings
        function onReducedMotionChanged() {
            if (root._syncingAppearance) return
            root._syncingAppearance = true
            root.appearance.reducedMotion = root.settings.reducedMotion
            root._syncingAppearance = false
        }
        function onHudAutoHideOnFullscreenChanged() {
            if (root._syncingAppearance) return
            root._syncingAppearance = true
            root.appearance.hudAutoHideOnFullscreen = root.settings.hudAutoHideOnFullscreen
            root._syncingAppearance = false
        }
    }

    property Connections _appearanceToSettings: Connections {
        target: root.appearance
        function onReducedMotionChanged() {
            if (root._syncingAppearance) return
            root._syncingAppearance = true
            root.settings.setSetting("reducedMotion", root.appearance.reducedMotion)
            root._syncingAppearance = false
        }
        function onHudAutoHideOnFullscreenChanged() {
            if (root._syncingAppearance) return
            root._syncingAppearance = true
            root.settings.setSetting("hudAutoHideOnFullscreen", root.appearance.hudAutoHideOnFullscreen)
            root._syncingAppearance = false
        }
    }
}

