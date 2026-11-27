pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../ui/tokens"
import "../../ui/components" as Ui

LazyLoader {
    id: root

    required property var backend
    property var parentScreen: null
    property bool open: false
    property string submenuKind: "" // "network" | "bluetooth" | "audio" | "battery" | "tray"
    property string trayItemId: ""
    property real anchorX: 0
    property real anchorY: 0
    property real anchorW: 1
    property real anchorH: 1
    property string hudPosition: "top"

    signal closeRequested()

    property var _menuStack: []

    readonly property var _rootMenuHandle: (root.open && root.submenuKind === "tray" && root.trayItemId !== "" && root.backend && root.backend.tray)
        ? root.backend.tray.menuHandle(root.trayItemId)
        : null
    readonly property var _currentMenuHandle: _menuStack.length > 0 ? _menuStack[_menuStack.length - 1] : _rootMenuHandle

    readonly property string _trayTitle: {
        if (!root.backend || !root.backend.tray || !root.backend.tray.items || root.trayItemId === "") return ""
        var list = root.backend.tray.items
        for (var i = 0; i < list.length; ++i) {
            if (list[i].id === root.trayItemId) return list[i].title || list[i].tooltip || ""
        }
        return ""
    }

    readonly property bool _trayOnlyMenu: {
        if (!root.backend || !root.backend.tray || !root.backend.tray.items || root.trayItemId === "") return false
        var list = root.backend.tray.items
        for (var i = 0; i < list.length; ++i) {
            if (list[i].id === root.trayItemId) return list[i].onlyMenu === true
        }
        return false
    }

    function _cleanMenuLabel(raw) {
        return String(raw || "")
            .replace(/&&/g, "\x00")
            .replace(/&/g, "")
            .replace(/\x00/g, "&")
            .trim()
    }

    function popSubmenu() {
        if (_menuStack.length === 0) return
        _menuStack = _menuStack.slice(0, _menuStack.length - 1)
    }

    function pushSubmenu(entry) {
        if (!entry) return
        var next = _menuStack.slice()
        next.push(entry)
        _menuStack = next
    }

    onOpenChanged: {
        _menuStack = []
        if (!open) {
            if (backend && backend.bluetooth && backend.bluetooth.stopScan) {
                backend.bluetooth.stopScan()
            }
            if (backend && backend.network && backend.network.cancelPasswordPrompt) {
                backend.network.cancelPasswordPrompt()
            }
        } else if (submenuKind === "network" && backend && backend.network && backend.network.refreshState) {
            backend.network.refreshState()
        }
    }
    onTrayItemIdChanged: _menuStack = []
    onSubmenuKindChanged: _menuStack = []

    active: root.open && root.submenuKind !== ""

    PanelWindow {
        id: popoverWin

        screen: root.parentScreen
        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }
        margins.top: root.hudPosition === "top" ? (Tokens.hudHeight + Tokens.hudInset * 2) : 0
        margins.bottom: root.hudPosition === "bottom" ? (Tokens.hudHeight + Tokens.hudInset * 2) : 0
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        WlrLayershell.namespace: "marathon-hud-popover"
        color: "transparent"

        Item {
            id: focusHost
            anchors.fill: parent
            focus: true

            Component.onCompleted: focusHost.forceActiveFocus()

            QsMenuOpener {
                id: menuOpener
                menu: root._currentMenuHandle
            }

            readonly property var menuEntries: {
                var out = []
                if (!menuOpener.children || !menuOpener.children.values) return out
                var list = menuOpener.children.values
                for (var i = 0; i < list.length; ++i) {
                    var e = list[i]
                    if (!e) continue
                    out.push({
                        index: i,
                        isSeparator: e.isSeparator === true,
                        enabled: e.enabled !== false,
                        text: root._cleanMenuLabel(e.text),
                        hasChildren: e.hasChildren === true,
                        buttonType: Number(e.buttonType || 0),
                        checked: e.checkState === Qt.Checked,
                        isRadio: e.buttonType === QsMenuButtonType.RadioButton
                    })
                }
                return out
            }

            function triggerMenuEntry(idx) {
                if (!menuOpener.children || !menuOpener.children.values) return
                var list = menuOpener.children.values
                if (idx < 0 || idx >= list.length) return
                var entry = list[idx]
                if (!entry || entry.isSeparator === true || entry.enabled === false) return
                if (entry.hasChildren === true) {
                    root.pushSubmenu(entry)
                } else {
                    entry.triggered()
                    root.closeRequested()
                }
            }

            Keys.onEscapePressed: function(event) {
                if (card.hasInlineInputOpen) {
                    card.dismissInlineInputs()
                } else if (root.submenuKind === "tray" && root._menuStack.length > 0) {
                    root.popSubmenu()
                } else {
                    root.closeRequested()
                }
                event.accepted = true
            }

            MouseArea {
                id: backdropDismiss
                anchors.fill: parent
                onClicked: root.closeRequested()
            }

            Ui.HudSubmenuCard {
                id: card
                x: Math.max(
                    Tokens.hudInset,
                    Math.min(
                        Math.max(Tokens.hudInset, focusHost.width - card.width - Tokens.hudInset),
                        Math.round(root.anchorX + root.anchorW * 0.5 - card.width * 0.5)
                    )
                )
                y: root.hudPosition === "bottom"
                    ? Math.max(0, focusHost.height - card.height)
                    : 0
                width: implicitWidth
                height: implicitHeight
                backend: root.backend
                submenuKind: root.submenuKind
                trayTitle: root._trayTitle
                trayOnlyMenu: root._trayOnlyMenu
                menuEntries: focusHost.menuEntries
                menuDepth: root._menuStack.length
                reducedMotion: (root.backend && root.backend.appearance) ? root.backend.appearance.reducedMotion : false
                onCloseRequested: root.closeRequested()
                onMenuBackRequested: root.popSubmenu()
                onMenuEntryTriggered: function(idx) { focusHost.triggerMenuEntry(idx) }
                onTrayActivateRequested: {
                    if (root.backend && root.backend.tray && root.trayItemId !== "") {
                        root.backend.tray.activate(root.trayItemId)
                    }
                    root.closeRequested()
                }
            }
        }
    }
}
