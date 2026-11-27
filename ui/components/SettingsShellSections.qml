pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../tokens"
import "../logic/DesktopParsing.js" as Parsing

Item {
    id: root

    required property var backend
    required property string activeSection
    property string searchQuery: ""
    property bool reducedMotion: false

    signal openSessionRequested()
    signal openNotificationsRequested()

    readonly property var s: backend ? backend.settings : null
    readonly property int contentHeight: {
        if (activeSection === "profile") return secProfile.implicitHeight
        if (activeSection === "appearance") return secAppearance.implicitHeight
        if (activeSection === "hud") return secHud.implicitHeight
        if (activeSection === "wallpaper") return secWallpaper.implicitHeight
        if (activeSection === "launcher") return secLauncher.implicitHeight
        if (activeSection === "notifications") return secNotifications.implicitHeight
        if (activeSection === "session") return secSession.implicitHeight
        return 0
    }
    implicitHeight: contentHeight
    height: contentHeight

    function matches(text) {
        var q = (searchQuery || "").trim().toLowerCase()
        if (q === "") return false
        return (text || "").toLowerCase().indexOf(q) !== -1
    }

    // =========================================================================
    // 1. PROFILE // RUNNER IDENTITY & WORKSTATION SPECIMEN
    // =========================================================================
    ColumnLayout {
        id: secProfile
        visible: root.activeSection === "profile"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spaceSm

        RunnerEmblemCard {
            Layout.fillWidth: true
            compact: false
            showSelector: true
            showMediaEditor: true
            pickerBusy: root.s ? root.s.emblemPickerBusy : false
            reducedMotion: root.reducedMotion
            onEmblemSelected: function(emblemId) {
                if (root.backend && root.backend.appearance) root.backend.appearance.setEmblem(emblemId)
                if (root.s) root.s.setSetting("statusNote", "EMBLEM UPDATED: " + emblemId)
            }
            onNameEdited: function(nextName) {
                if (root.backend && root.backend.appearance) root.backend.appearance.setRunnerName(nextName)
            }
            onPickIconRequested: {
                if (root.s) root.s.browseEmblemIconFile()
            }
            onPickBannerRequested: {
                if (root.s) root.s.browseEmblemBannerFile()
            }
            onClearIconRequested: {
                if (root.s) root.s.clearEmblemCustomIcon()
            }
            onClearBannerRequested: {
                if (root.s) root.s.clearEmblemCustomBanner()
            }
            onIconPathEdited: function(nextPath) {
                if (root.s) root.s.selectEmblemIconFile(nextPath)
            }
            onBannerPathEdited: function(nextPath) {
                if (root.s) root.s.selectEmblemBannerFile(nextPath)
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: specCol.implicitHeight + Tokens.spaceMd * 2
            radius: Tokens.cornerRadius
            color: Tokens.surfacePressed
            border.width: Tokens.borderWidth
            border.color: Tokens.borderStrong

            ColumnLayout {
                id: specCol
                anchors.fill: parent
                anchors.margins: Tokens.spaceMd
                spacing: Tokens.spaceXs

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "COLLECTOR SPECIMEN // WORKSTATION HARDWARE"
                        color: Tokens.signal
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.fontMicro
                        font.bold: true
                    }
                    StatusPill {
                        text: root.backend && root.backend.appearance ? root.backend.appearance.sysLabel : "ONLINE"
                        tone: "signal"
                        showDot: true
                    }
                }

                Repeater {
                    model: root.s && root.s.hostSpecs ? [
                        { k: "HOST", v: root.s.hostSpecs.hostname || "-" },
                        { k: "OS / DISTRO", v: root.s.hostSpecs.distro || "-" },
                        { k: "KERNEL", v: root.s.hostSpecs.kernel || "-" },
                        { k: "PROCESSOR", v: root.s.hostSpecs.cpu || "-" },
                        { k: "GRAPHICS", v: root.s.hostSpecs.gpu || "-" },
                        { k: "MEMORY", v: root.s.hostSpecs.memory || "-" },
                        { k: "UPTIME", v: root.backend && root.backend.appearance ? root.backend.appearance.uptimeText : "-" },
                        { k: "COMPOSITOR", v: root.s.hostSpecs.compositor || "-" },
                        { k: "SHELL", v: root.s.hostSpecs.shellVersion || "-" }
                    ] : []
                    delegate: Rectangle {
                        id: specRow
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        height: 24
                        color: (specRow.index % 2 === 0) ? Tokens.surfaceZebra : Tokens.surface

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Tokens.spaceSm
                            anchors.rightMargin: Tokens.spaceSm
                            spacing: Tokens.spaceSm

                            Text {
                                Layout.preferredWidth: 112
                                text: specRow.modelData.k
                                color: Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                font.bold: true
                            }

                            Text {
                                Layout.fillWidth: true
                                text: specRow.modelData.v
                                color: Tokens.text
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. APPEARANCE // FACTION PALETTE, CUSTOM ACCENT, SCALE & GEOMETRY
    // =========================================================================
    ColumnLayout {
        id: secAppearance
        visible: root.activeSection === "appearance"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spaceSm

        // Faction Matrix
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: facCol.implicitHeight + Tokens.spaceSm * 2
            radius: Tokens.cornerRadius
            color: root.matches("faction accent theme palette") ? Tokens.surfaceElevated : Tokens.surface
            border.width: Tokens.borderWidth
            border.color: root.matches("faction accent theme palette") ? Tokens.signal : Tokens.border

            ColumnLayout {
                id: facCol
                anchors.fill: parent
                anchors.margins: Tokens.spaceSm
                spacing: Tokens.spaceXs

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "CORPORATE FACTION ACCENT // " + Tokens.factionId
                        color: Tokens.signal
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.fontMicro
                        font.bold: true
                    }
                    Text {
                        text: Tokens.customAccentHex !== "" ? ("OVERRIDE: " + Tokens.customAccentHex) : "FACTION DEFAULT"
                        color: Tokens.muted
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.fontMicro
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 4
                    columnSpacing: Tokens.spaceXs
                    rowSpacing: Tokens.spaceXs

                    Repeater {
                        model: Tokens.factions
                        delegate: TacticalButton {
                            id: facDel
                            required property var modelData
                            Layout.fillWidth: true
                            text: facDel.modelData.id
                            active: Tokens.factionId === facDel.modelData.id && Tokens.customAccentHex === ""
                            variant: active ? "primary" : "default"
                            implicitHeight: Tokens.controlHeightSm
                            reducedMotion: root.reducedMotion
                            onClicked: {
                                Tokens.setFaction(facDel.modelData.id)
                                if (root.backend && root.backend.appearance) root.backend.appearance.setFaction(facDel.modelData.id)
                                if (root.s) root.s.setSetting("customAccentHex", "")
                            }
                        }
                    }
                }
            }
        }

        // Accent Swatches + Custom Hex Input
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: swCol.implicitHeight + Tokens.spaceSm * 2
            radius: Tokens.cornerRadius
            color: root.matches("custom color accent hex swatch") ? Tokens.surfaceElevated : Tokens.surface
            border.width: Tokens.borderWidth
            border.color: root.matches("custom color accent hex swatch") ? Tokens.signal : Tokens.border

            ColumnLayout {
                id: swCol
                anchors.fill: parent
                anchors.margins: Tokens.spaceSm
                spacing: Tokens.spaceXs

                Text {
                    text: "CUSTOM ACCENT OVERRIDE // SWATCHES & HEX"
                    color: Tokens.text
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.fontMicro
                    font.bold: true
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceXs

                    Repeater {
                        model: Tokens.accentSwatches
                        delegate: TacticalButton {
                            id: swBtn
                            required property var modelData
                            readonly property bool isActive: Tokens.customAccentHex === swBtn.modelData.hex
                            text: swBtn.modelData.label
                            active: swBtn.isActive
                            variant: swBtn.isActive ? "primary" : "default"
                            implicitHeight: Tokens.controlHeightSm
                            reducedMotion: root.reducedMotion
                            onClicked: {
                                if (root.s) root.s.setSetting("customAccentHex", swBtn.modelData.hex)
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceXs

                    TacticalTextField {
                        id: hexField
                        Layout.fillWidth: true
                        placeholderText: "CUSTOM HEX (#RRGGBB, e.g. #00FFAA)..."
                        text: Tokens.customAccentHex
                        errorText: (hexField.text.trim() !== "" && !Tokens.isValidHexColor(hexField.text)) ? "EXPECT #RRGGBB" : ""
                        onTextSubmitted: {
                            if (Tokens.isValidHexColor(hexField.text) && root.s) {
                                root.s.setSetting("customAccentHex", hexField.text.trim().toUpperCase())
                            }
                        }
                    }

                    TacticalButton {
                        text: "APPLY HEX"
                        variant: "primary"
                        enabledState: hexField.text.trim() === "" || Tokens.isValidHexColor(hexField.text)
                        implicitHeight: Tokens.controlHeightLg
                        reducedMotion: root.reducedMotion
                        onClicked: {
                            if (root.s) root.s.setSetting("customAccentHex", hexField.text.trim().toUpperCase())
                        }
                    }
                }
            }
        }

        SettingsChoiceGroup {
            Layout.fillWidth: true
            label: "Surface Contrast Profile"
            sublabel: root.s ? root.s.surfaceTheme : "TACTICAL"
            highlighted: root.matches("surface theme void slate contrast dark")
            selectedId: root.s ? root.s.surfaceTheme : "TACTICAL"
            options: Tokens.surfaceThemes
            reducedMotion: root.reducedMotion
            onOptionSelected: function(id) {
                if (root.s) root.s.setSetting("surfaceTheme", id)
            }
        }

        SettingsChoiceGroup {
            Layout.fillWidth: true
            label: "Panel & Control Corner Radius"
            sublabel: (root.s ? root.s.cornerRadius : 0) + " PX"
            highlighted: root.matches("corner radius rounding sharp chamfer")
            selectedId: String(root.s ? root.s.cornerRadius : 0)
            options: [
                { id: "0", label: "0 PX // SHARP" },
                { id: "2", label: "2 PX // CHAMFER" },
                { id: "4", label: "4 PX // TACTICAL" }
            ]
            reducedMotion: root.reducedMotion
            onOptionSelected: function(id) {
                if (root.s) root.s.setSetting("cornerRadius", parseInt(id, 10))
            }
        }

        SettingsChoiceGroup {
            Layout.fillWidth: true
            label: "Structural Border Thickness"
            sublabel: (root.s ? root.s.borderThickness : 1) + " PX"
            highlighted: root.matches("border width thickness outline")
            selectedId: String(root.s ? root.s.borderThickness : 1)
            options: [
                { id: "1", label: "1 PX // HAIRLINE" },
                { id: "2", label: "2 PX // HEAVY" }
            ]
            reducedMotion: root.reducedMotion
            onOptionSelected: function(id) {
                if (root.s) root.s.setSetting("borderThickness", parseInt(id, 10))
            }
        }

        TacticalToggle {
            Layout.fillWidth: true
            label: "Reduced Motion (Static Transitions)"
            sublabel: root.backend && root.backend.appearance && root.backend.appearance.reducedMotion
                ? "ACTIVE // 0 MS INSTANT TRANSITIONS"
                : "SMOOTH TACTICAL MOTION"
            iconName: "settings"
            checked: root.backend && root.backend.appearance ? root.backend.appearance.reducedMotion : false
            reducedMotion: root.reducedMotion
            onToggled: if (root.backend && root.backend.appearance) root.backend.appearance.toggleReducedMotion()
        }

        SettingsStepper {
            Layout.fillWidth: true
            label: "Motion Duration Multiplier"
            sublabel: "Scales UI reveal & color transition timing"
            highlighted: root.matches("motion animation speed duration")
            value: root.s ? root.s.motionMultiplier : 1.0
            minValue: 0.5
            maxValue: 1.5
            stepSize: 0.1
            decimals: 1
            unit: "x"
            enabledState: !(root.backend && root.backend.appearance && root.backend.appearance.reducedMotion)
            reducedMotion: root.reducedMotion
            onValueEdited: function(v) { if (root.s) root.s.setSetting("motionMultiplier", v) }
        }

        TacticalToggle {
            Layout.fillWidth: true
            label: "Sync External App Themes (Ghostty, Kitty, Alacritty, Foot, btop, Yazi, GTK, Qt6)"
            sublabel: (root.s && root.s.appThemeSyncEnabled)
                ? "DYNAMICALLY WRITES FACTION PALETTE TO apps/generated/"
                : "MANUAL PALETTE MODE"
            iconName: "palette"
            checked: root.s ? root.s.appThemeSyncEnabled : true
            reducedMotion: root.reducedMotion
            onToggled: function(next) { if (root.s) root.s.setSetting("appThemeSyncEnabled", next) }
        }
    }

    // =========================================================================
    // 3. TOP HUD // BAR POSITION, HEIGHT, MULTI-MONITOR & WIDGET MODULES
    // =========================================================================
    ColumnLayout {
        id: secHud
        visible: root.activeSection === "hud"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spaceSm

        SettingsChoiceGroup {
            Layout.fillWidth: true
            label: "HUD Bar Screen Edge"
            sublabel: root.s ? root.s.hudPosition.toUpperCase() : "TOP"
            highlighted: root.matches("hud bar position top bottom edge")
            selectedId: root.s ? root.s.hudPosition : "top"
            options: [
                { id: "top", label: "TOP EDGE" },
                { id: "bottom", label: "BOTTOM EDGE" }
            ]
            reducedMotion: root.reducedMotion
            onOptionSelected: function(id) { if (root.s) root.s.setSetting("hudPosition", id) }
        }

        SettingsStepper {
            Layout.fillWidth: true
            label: "HUD Bar Height"
            sublabel: "Adjust vertical density of Top/Bottom HUD"
            highlighted: root.matches("hud height bar size")
            value: root.s ? root.s.hudHeight : 38
            minValue: 32
            maxValue: 48
            stepSize: 2
            unit: "PX"
            reducedMotion: root.reducedMotion
            onValueEdited: function(v) { if (root.s) root.s.setSetting("hudHeight", Math.round(v)) }
        }

        TacticalToggle {
            Layout.fillWidth: true
            label: "Auto-Hide HUD in Fullscreen"
            sublabel: "Slides HUD away when active window enters fullscreen"
            iconName: "grid"
            checked: root.backend && root.backend.appearance ? root.backend.appearance.hudAutoHideOnFullscreen : true
            reducedMotion: root.reducedMotion
            onToggled: if (root.backend && root.backend.appearance) root.backend.appearance.toggleHudAutoHide()
        }

        TacticalToggle {
            Layout.fillWidth: true
            label: "Multi-Monitor HUD Policy (All Displays)"
            sublabel: (root.s && root.s.hudMultiMonitorAll) ? "RENDER ON ALL MONITORS" : "PRIMARY MONITOR ONLY"
            iconName: "grid"
            checked: root.s ? root.s.hudMultiMonitorAll : true
            reducedMotion: root.reducedMotion
            onToggled: function(next) { if (root.s) root.s.setSetting("hudMultiMonitorAll", next) }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: modCol.implicitHeight + Tokens.spaceSm * 2
            radius: Tokens.cornerRadius
            color: Tokens.surfacePressed
            border.width: Tokens.borderWidth
            border.color: Tokens.borderSubtle

            ColumnLayout {
                id: modCol
                anchors.fill: parent
                anchors.margins: Tokens.spaceSm
                spacing: Tokens.spaceXs

                Text {
                    text: "HUD TELEMETRY MODULE VISIBILITY"
                    color: Tokens.signal
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.fontMicro
                    font.bold: true
                }

                Repeater {
                    model: [
                        { key: "showRunnerBadge", label: "Runner Emblem Badge", sub: "Calling card emblem & operator callsign" },
                        { key: "showMonitorTag", label: "Monitor Connector Tag", sub: "Shows HUD // eDP-1 identifier" },
                        { key: "showWorkspaces", label: "Workspace Indicator Strip", sub: "Tactical workspace switcher blocks" },
                        { key: "showActiveWindow", label: "Active Window Module", sub: "Focused client title & floating/FS badge" },
                        { key: "showNetworkPill", label: "Network Telemetry Pill", sub: "SSID / Ethernet / Offline indicator" },
                        { key: "showAudioPill", label: "Audio Volume Pill", sub: "Scrollable volume & quick mute pill" },
                        { key: "showBatteryPill", label: "Power / Battery Pill", sub: "Charge percentage or AC status" },
                        { key: "showClockSeconds", label: "Clock Seconds Readout", sub: "HH:MM:SS vs HH:MM compact clock" },
                        { key: "showDateInClock", label: "Date in HUD Clock", sub: "Displays day and month beside time" }
                    ]
                    delegate: TacticalToggle {
                        id: hudModToggle
                        required property var modelData
                        Layout.fillWidth: true
                        label: hudModToggle.modelData.label
                        sublabel: hudModToggle.modelData.sub
                        checked: root.s ? !!root.s[hudModToggle.modelData.key] : true
                        reducedMotion: root.reducedMotion
                        onToggled: function(next) { if (root.s) root.s.setSetting(hudModToggle.modelData.key, next) }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 4. WALLPAPER & TACTICAL BACKDROP
    // =========================================================================
    ColumnLayout {
        id: secWallpaper
        visible: root.activeSection === "wallpaper"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spaceSm

        property string wallFilter: ""
        property int galleryLimit: 24

        readonly property string activePreviewUrl: {
            if (!root.s) return ""
            if (root.s.wallpaperId === "grid-4k") return Qt.resolvedUrl("../../design/wallpapers/marathon-grid-3840x2160.png").toString()
            if (root.s.wallpaperId === "grid-1080") return Qt.resolvedUrl("../../design/wallpapers/marathon-grid-1920x1080.png").toString()
            if (root.s.wallpaperId === "lock-4k") return Qt.resolvedUrl("../../design/wallpapers/marathon-lock-3840x2160.png").toString()
            if (root.s.wallpaperId === "custom" && root.s.customWallpaperPath !== "") return Parsing.toFileUrl(root.s.customWallpaperPath)
            if (root.s.customWallpaperPath !== "") return Parsing.toFileUrl(root.s.customWallpaperPath)
            return ""
        }

        readonly property var filteredWallpapers: {
            var list = (root.s && root.s.wallpaperFiles) ? root.s.wallpaperFiles : []
            var q = (wallFilter || "").trim().toLowerCase()
            var out = []
            for (var i = 0; i < list.length; ++i) {
                var item = list[i]
                if (!item) continue
                if (q === ""
                    || String(item.name || "").toLowerCase().indexOf(q) !== -1
                    || String(item.folder || "").toLowerCase().indexOf(q) !== -1
                    || String(item.path || "").toLowerCase().indexOf(q) !== -1) {
                    out.push(item)
                }
            }
            return out
        }

        readonly property var visibleWallpapers: {
            return filteredWallpapers.slice(0, galleryLimit)
        }

        Connections {
            target: root.s
            function onCustomWallpaperPathChanged() {
                if (root.s && customPathInput.text !== root.s.customWallpaperPath) {
                    customPathInput.text = root.s.customWallpaperPath
                }
            }
        }

        SettingsChoiceGroup {
            Layout.fillWidth: true
            label: "Desktop Backdrop Source"
            sublabel: root.s ? root.s.wallpaperId.toUpperCase() : "MATRIX"
            highlighted: root.matches("wallpaper background grid matrix custom external")
            selectedId: root.s ? root.s.wallpaperId : "matrix"
            options: [
                { id: "matrix", label: "TACTICAL MATRIX" },
                { id: "grid-4k", label: "MARATHON GRID 4K" },
                { id: "grid-1080", label: "MARATHON GRID 1080P" },
                { id: "lock-4k", label: "LOCK VECTOR 4K" },
                { id: "custom", label: "CUSTOM IMAGE" },
                { id: "solid", label: "SOLID VOID" },
                { id: "external", label: "EXTERNAL // TRANSPARENT" }
            ]
            reducedMotion: root.reducedMotion
            onOptionSelected: function(id) { if (root.s) root.s.setSetting("wallpaperId", id) }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: customWallCol.implicitHeight + Tokens.spaceMd * 2
            radius: Tokens.cornerRadius
            color: root.matches("custom image picture photo gallery browse file") ? Tokens.surfaceElevated : Tokens.surface
            border.width: Tokens.borderWidth
            border.color: root.matches("custom image picture photo gallery browse file") ? Tokens.signal : Tokens.borderStrong

            ColumnLayout {
                id: customWallCol
                anchors.fill: parent
                anchors.margins: Tokens.spaceMd
                spacing: Tokens.spaceSm

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceSm
                    Text {
                        Layout.fillWidth: true
                        text: "CUSTOM WALLPAPER // LOCAL GALLERY"
                        color: Tokens.signal
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.fontMicro
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    StatusPill {
                        text: (root.s && root.s.wallpaperId === "custom" && root.s.customWallpaperPath !== "")
                            ? "CUSTOM ACTIVE"
                            : ((root.s && root.s.wallpaperFiles) ? (root.s.wallpaperFiles.length + " FILES") : "0 FILES")
                        tone: (root.s && root.s.wallpaperId === "custom" && root.s.customWallpaperPath !== "") ? "signal" : "muted"
                        showDot: !!(root.s && root.s.wallpaperId === "custom" && root.s.customWallpaperPath !== "")
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceSm

                    Rectangle {
                        Layout.preferredWidth: 160
                        Layout.preferredHeight: 90
                        radius: Tokens.cornerRadius
                        color: Tokens.voidBg
                        border.width: Tokens.borderWidth
                        border.color: (root.s && root.s.wallpaperId === "custom") ? Tokens.signal : Tokens.borderStrong
                        clip: true

                        Image {
                            id: activePreviewImg
                            anchors.fill: parent
                            anchors.margins: Tokens.borderWidth
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            sourceSize.width: 320
                            sourceSize.height: 180
                            source: secWallpaper.activePreviewUrl
                            visible: source !== "" && status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - Tokens.spaceSm * 2
                            visible: !activePreviewImg.visible
                            text: activePreviewImg.status === Image.Error
                                ? "INVALID\nIMAGE"
                                : (root.s && root.s.wallpaperId === "external" ? "EXTERNAL\nDAEMON" : "NO IMAGE\nSELECTED")
                            color: activePreviewImg.status === Image.Error ? Tokens.alert : Tokens.muted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.fontMicro
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceXs

                        Text {
                            Layout.fillWidth: true
                            text: (root.s && root.s.customWallpaperPath !== "")
                                ? ("ACTIVE FILE: " + root.s.customWallpaperPath.split("/").pop())
                                : "SELECT ANY IMAGE FROM GALLERY OR FILE PICKER"
                            color: Tokens.text
                            font.family: Tokens.fontUi
                            font.pixelSize: Tokens.fontBody
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: (root.s && root.s.customWallpaperPath !== "")
                                ? root.s.customWallpaperPath
                                : "Saved inside settings.json and rendered cleanly across all monitors."
                            color: Tokens.muted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.fontMicro
                            elide: Text.ElideMiddle
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceXs

                            TacticalButton {
                                text: (root.s && root.s.wallpaperPickerBusy) ? "PICKER OPEN..." : "BROWSE FILE..."
                                variant: "primary"
                                implicitHeight: Tokens.controlHeightSm
                                enabledState: !(root.s && root.s.wallpaperPickerBusy)
                                reducedMotion: root.reducedMotion
                                onClicked: if (root.s) root.s.browseWallpaperFile()
                            }

                            TacticalButton {
                                text: "RESCAN"
                                variant: "default"
                                implicitHeight: Tokens.controlHeightSm
                                reducedMotion: root.reducedMotion
                                onClicked: if (root.s) root.s.refreshWallpapers()
                            }

                            TacticalButton {
                                visible: !!(root.s && root.s.customWallpaperPath !== "" && root.s.wallpaperId !== "custom")
                                text: "USE CUSTOM"
                                variant: "default"
                                implicitHeight: Tokens.controlHeightSm
                                reducedMotion: root.reducedMotion
                                onClicked: if (root.s) root.s.selectWallpaperFile(root.s.customWallpaperPath)
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceXs

                    TacticalTextField {
                        id: customPathInput
                        Layout.fillWidth: true
                        promptPrefix: "PATH>"
                        placeholderText: "/home/user/Изображения/Wallpapers/image.png"
                        text: root.s ? root.s.customWallpaperPath : ""
                        onTextSubmitted: if (root.s) root.s.selectWallpaperFile(customPathInput.text)
                    }

                    TacticalButton {
                        text: "APPLY PATH"
                        variant: "default"
                        implicitHeight: Tokens.controlHeightLg
                        enabledState: customPathInput.text.trim() !== ""
                        reducedMotion: root.reducedMotion
                        onClicked: if (root.s) root.s.selectWallpaperFile(customPathInput.text)
                    }
                }

                TacticalTextField {
                    id: gallerySearchInput
                    Layout.fillWidth: true
                    promptPrefix: "FIND>"
                    placeholderText: "FILTER GALLERY BY FILENAME OR FOLDER..."
                    text: secWallpaper.wallFilter
                    onTextChanged: {
                        secWallpaper.wallFilter = gallerySearchInput.text
                        secWallpaper.galleryLimit = 24
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: !!(root.s && root.s.wallpaperDirs && root.s.wallpaperDirs.length > 0)
                    text: "FOLDERS: " + ((root.s && root.s.wallpaperDirs) ? root.s.wallpaperDirs.join("  ·  ") : "")
                    color: Tokens.muted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.fontMicro
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: secWallpaper.filteredWallpapers.length === 0
                    text: "NO MATCHING WALLPAPERS FOUND IN SCANNED FOLDERS. USE BROWSE FILE... TO PICK ANY IMAGE."
                    color: Tokens.muted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.fontMicro
                    wrapMode: Text.Wrap
                }

                GridLayout {
                    id: galleryGrid
                    Layout.fillWidth: true
                    visible: secWallpaper.visibleWallpapers.length > 0
                    columns: Math.max(2, Math.floor((width + Tokens.spaceXs) / 168))
                    columnSpacing: Tokens.spaceXs
                    rowSpacing: Tokens.spaceXs

                    Repeater {
                        model: secWallpaper.visibleWallpapers
                        delegate: Rectangle {
                            id: wallTile
                            required property var modelData
                            readonly property bool isActiveTile: !!(root.s
                                && root.s.wallpaperId === "custom"
                                && root.s.customWallpaperPath === wallTile.modelData.path)

                            Layout.fillWidth: true
                            Layout.preferredHeight: 112
                            radius: Tokens.cornerRadius
                            color: wallTile.isActiveTile
                                ? Tokens.surfaceElevated
                                : (tileMouse.containsMouse ? Tokens.surfacePressed : Tokens.voidBg)
                            border.width: wallTile.isActiveTile ? Tokens.focusBorderWidth : Tokens.borderWidth
                            border.color: wallTile.isActiveTile
                                ? Tokens.signal
                                : (tileMouse.containsMouse ? Tokens.borderStrong : Tokens.border)
                            clip: true

                            Image {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: tileMeta.top
                                anchors.topMargin: wallTile.border.width
                                anchors.leftMargin: wallTile.border.width
                                anchors.rightMargin: wallTile.border.width
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize.width: 240
                                sourceSize.height: 135
                                source: wallTile.modelData.url || Parsing.toFileUrl(wallTile.modelData.path)
                            }

                            Rectangle {
                                visible: wallTile.isActiveTile
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: Tokens.spaceXs
                                anchors.rightMargin: Tokens.spaceXs
                                width: activeBadgeTxt.implicitWidth + Tokens.spaceXs * 2
                                height: activeBadgeTxt.implicitHeight + 2
                                radius: Tokens.cornerRadius
                                color: Tokens.signal

                                Text {
                                    id: activeBadgeTxt
                                    anchors.centerIn: parent
                                    text: "ACTIVE"
                                    color: Tokens.textOnSignal
                                    font.family: Tokens.fontMono
                                    font.pixelSize: Tokens.fontMicro
                                    font.bold: true
                                }
                            }

                            Rectangle {
                                id: tileMeta
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: wallTile.border.width
                                anchors.rightMargin: wallTile.border.width
                                anchors.bottomMargin: wallTile.border.width
                                height: 32
                                color: wallTile.isActiveTile ? Tokens.surfaceElevated : Tokens.surface

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Tokens.spaceXs
                                    anchors.rightMargin: Tokens.spaceXs
                                    anchors.topMargin: 2
                                    anchors.bottomMargin: 2
                                    spacing: 0

                                    Text {
                                        Layout.fillWidth: true
                                        text: wallTile.modelData.name || ""
                                        color: wallTile.isActiveTile ? Tokens.signal : Tokens.text
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontMicro
                                        font.bold: wallTile.isActiveTile
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: wallTile.modelData.folder || ""
                                        color: Tokens.muted
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontMicro
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.s) root.s.selectWallpaperFile(wallTile.modelData.path)
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: secWallpaper.filteredWallpapers.length > secWallpaper.galleryLimit
                    spacing: Tokens.spaceSm

                    Text {
                        Layout.fillWidth: true
                        text: "SHOWING " + secWallpaper.visibleWallpapers.length + " OF " + secWallpaper.filteredWallpapers.length + " WALLPAPERS"
                        color: Tokens.muted
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.fontMicro
                    }

                    TacticalButton {
                        text: "LOAD MORE (+24)"
                        variant: "default"
                        implicitHeight: Tokens.controlHeightSm
                        reducedMotion: root.reducedMotion
                        onClicked: secWallpaper.galleryLimit += 24
                    }

                    TacticalButton {
                        text: "SHOW ALL"
                        variant: "default"
                        implicitHeight: Tokens.controlHeightSm
                        reducedMotion: root.reducedMotion
                        onClicked: secWallpaper.galleryLimit = secWallpaper.filteredWallpapers.length
                    }
                }
            }
        }

        TacticalToggle {
            Layout.fillWidth: true
            label: "Procedural Crosshair Matrix Overlay"
            sublabel: "Zero-idle-CPU Marathon tactical registration grid"
            iconName: "grid"
            checked: root.s ? root.s.backdropMatrixEnabled : true
            reducedMotion: root.reducedMotion
            onToggled: function(next) { if (root.s) root.s.setSetting("backdropMatrixEnabled", next) }
        }

        SettingsStepper {
            Layout.fillWidth: true
            label: "Crosshair Matrix Opacity"
            value: root.s ? Math.round(root.s.backdropMatrixOpacity * 100) : 42
            minValue: 0
            maxValue: 80
            stepSize: 5
            unit: "%"
            enabledState: root.s ? root.s.backdropMatrixEnabled : true
            reducedMotion: root.reducedMotion
            onValueEdited: function(v) { if (root.s) root.s.setSetting("backdropMatrixOpacity", v / 100.0) }
        }

        SettingsStepper {
            Layout.fillWidth: true
            label: "Backdrop Dimming Layer"
            sublabel: "Darkens wallpaper behind floating overlays"
            value: root.s ? Math.round(root.s.backdropDim * 100) : 0
            minValue: 0
            maxValue: 60
            stepSize: 5
            unit: "%"
            reducedMotion: root.reducedMotion
            onValueEdited: function(v) { if (root.s) root.s.setSetting("backdropDim", v / 100.0) }
        }

        TacticalToggle {
            Layout.fillWidth: true
            label: "Auto-Sync Faction Preset on Wallpaper Change"
            sublabel: "Maps selected Marathon wallpaper style to corporate palette"
            iconName: "settings"
            checked: root.s ? root.s.wallpaperAccentSync : false
            reducedMotion: root.reducedMotion
            onToggled: function(next) { if (root.s) root.s.setSetting("wallpaperAccentSync", next) }
        }
    }

    // =========================================================================
    // 5. LAUNCHER
    // =========================================================================
    ColumnLayout {
        id: secLauncher
        visible: root.activeSection === "launcher"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spaceSm

        TacticalToggle {
            Layout.fillWidth: true
            label: "Show Recent Apps (MRU Priority)"
            sublabel: "Pins recently deployed applications at top when query is empty"
            iconName: "search"
            checked: root.s ? root.s.launcherShowRecents : true
            reducedMotion: root.reducedMotion
            onToggled: function(next) { if (root.s) root.s.setSetting("launcherShowRecents", next) }
        }

        SettingsStepper {
            Layout.fillWidth: true
            label: "Max Recent Entries"
            value: root.s ? root.s.launcherMaxRecents : 6
            minValue: 2
            maxValue: 10
            stepSize: 1
            enabledState: root.s ? root.s.launcherShowRecents : true
            reducedMotion: root.reducedMotion
            onValueEdited: function(v) { if (root.s) root.s.setSetting("launcherMaxRecents", Math.round(v)) }
        }

        TacticalToggle {
            Layout.fillWidth: true
            label: "Enable Safe Command Whitelist Tab [CMDS]"
            sublabel: "Allows toggling DND, Motion, Control Center, Settings, Lock via Tab"
            iconName: "terminal"
            checked: root.s ? root.s.launcherShowCommandsTab : true
            reducedMotion: root.reducedMotion
            onToggled: function(next) { if (root.s) root.s.setSetting("launcherShowCommandsTab", next) }
        }

        TacticalToggle {
            Layout.fillWidth: true
            label: "Close Launcher Immediately on Deploy"
            sublabel: "Automatically dismisses overlay after launching an app"
            iconName: "close"
            checked: root.s ? root.s.launcherCloseOnLaunch : true
            reducedMotion: root.reducedMotion
            onToggled: function(next) { if (root.s) root.s.setSetting("launcherCloseOnLaunch", next) }
        }
    }

    // =========================================================================
    // 6. NOTIFICATIONS & OSD
    // =========================================================================
    ColumnLayout {
        id: secNotifications
        visible: root.activeSection === "notifications"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spaceSm

        TacticalToggle {
            Layout.fillWidth: true
            label: "Do Not Disturb (DND)"
            sublabel: root.backend && root.backend.notifications && root.backend.notifications.dnd ? "SUPPRESS POPUP TOASTS" : "LIVE POPUPS ENABLED"
            iconName: (root.backend && root.backend.notifications && root.backend.notifications.dnd) ? "bell-off" : "bell"
            checked: root.backend && root.backend.notifications ? root.backend.notifications.dnd : false
            enabledState: root.backend && root.backend.notifications ? root.backend.notifications.available : false
            reducedMotion: root.reducedMotion
            onToggled: if (root.backend && root.backend.notifications) root.backend.notifications.toggleDnd()
        }

        SettingsChoiceGroup {
            Layout.fillWidth: true
            label: "Toast Popup Screen Anchor"
            sublabel: root.s ? root.s.toastPosition.toUpperCase() : "TOP-RIGHT"
            highlighted: root.matches("toast notification position corner")
            selectedId: root.s ? root.s.toastPosition : "top-right"
            options: [
                { id: "top-right", label: "TOP-RIGHT" },
                { id: "top-center", label: "TOP-CENTER" },
                { id: "bottom-right", label: "BOTTOM-RIGHT" }
            ]
            reducedMotion: root.reducedMotion
            onOptionSelected: function(id) { if (root.s) root.s.setSetting("toastPosition", id) }
        }

        SettingsStepper {
            Layout.fillWidth: true
            label: "Max Simultaneous Toasts"
            value: root.s ? root.s.toastMaxVisible : 3
            minValue: 1
            maxValue: 5
            stepSize: 1
            reducedMotion: root.reducedMotion
            onValueEdited: function(v) { if (root.s) root.s.setSetting("toastMaxVisible", Math.round(v)) }
        }

        SettingsStepper {
            Layout.fillWidth: true
            label: "Toast Auto-Dismiss Timeout"
            value: root.s ? root.s.toastTimeoutMs : 5000
            minValue: 2000
            maxValue: 10000
            stepSize: 500
            unit: "MS"
            reducedMotion: root.reducedMotion
            onValueEdited: function(v) { if (root.s) root.s.setSetting("toastTimeoutMs", Math.round(v)) }
        }

        HudDivider { Layout.fillWidth: true }

        TacticalToggle {
            Layout.fillWidth: true
            label: "Enable Volume & Brightness OSD"
            sublabel: "Non-blocking telemetry bar on audio/backlight changes"
            iconName: "audio"
            checked: root.s ? root.s.osdEnabled : true
            reducedMotion: root.reducedMotion
            onToggled: function(next) { if (root.s) root.s.setSetting("osdEnabled", next) }
        }

        SettingsStepper {
            Layout.fillWidth: true
            label: "OSD Visibility Duration"
            value: root.s ? root.s.osdDurationMs : 1600
            minValue: 800
            maxValue: 4000
            stepSize: 200
            unit: "MS"
            enabledState: root.s ? root.s.osdEnabled : true
            reducedMotion: root.reducedMotion
            onValueEdited: function(v) { if (root.s) root.s.setSetting("osdDurationMs", Math.round(v)) }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceXs

            TacticalButton {
                Layout.fillWidth: true
                text: "TEST NOTIFICATION"
                iconName: "bell"
                implicitHeight: Tokens.controlHeightSm
                reducedMotion: root.reducedMotion
                onClicked: {
                    if (root.backend && root.backend.notifications) {
                        root.backend.notifications.pushNotification("SETTINGS HUB", "Telemetry Diagnostic", "Notification stack test event triggered.", "normal", [])
                    }
                }
            }

            TacticalButton {
                Layout.fillWidth: true
                text: "OPEN HISTORY"
                iconName: "chevron-right"
                implicitHeight: Tokens.controlHeightSm
                reducedMotion: root.reducedMotion
                onClicked: root.openNotificationsRequested()
            }
        }
    }

    // =========================================================================
    // 7. LOCK SCREEN & SESSION POWER
    // =========================================================================
    ColumnLayout {
        id: secSession
        visible: root.activeSection === "session"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spaceSm

        TacticalToggle {
            Layout.fillWidth: true
            label: "Show Host & Runner Specimen on Lock Screen"
            sublabel: "Displays user@host and Runner Calling Card while locked"
            iconName: "lock"
            checked: root.s ? root.s.lockShowHostSpecimen : true
            reducedMotion: root.reducedMotion
            onToggled: function(next) { if (root.s) root.s.setSetting("lockShowHostSpecimen", next) }
        }

        SettingsChoiceGroup {
            Layout.fillWidth: true
            label: "Lock Screen Backdrop"
            sublabel: (root.s ? String(root.s.lockBackdropMode || "tactical").toUpperCase() : "TACTICAL")
            selectedId: root.s ? (root.s.lockBackdropMode || "tactical") : "tactical"
            options: [
                { id: "tactical", label: "TACTICAL GRID" },
                { id: "wallpaper", label: "SYNC WALLPAPER" },
                { id: "screenshot", label: "BLURRED SCREENSHOT" }
            ]
            reducedMotion: root.reducedMotion
            onOptionSelected: function(id) { if (root.s) root.s.setSetting("lockBackdropMode", id) }
        }

        TacticalToggle {
            Layout.fillWidth: true
            label: "Require Confirmation for Power Actions"
            sublabel: "Guards Logout, Reboot, and Shutdown behind ConfirmDialog"
            iconName: "warning"
            checked: root.s ? root.s.confirmPowerActions : true
            reducedMotion: root.reducedMotion
            onToggled: function(next) { if (root.s) root.s.setSetting("confirmPowerActions", next) }
        }

        SettingsChoiceGroup {
            Layout.fillWidth: true
            label: "Auto-Lock Idle Timeout"
            sublabel: (root.s && root.s.idleLockMinutes > 0) ? (root.s.idleLockMinutes + " MIN") : "DISABLED"
            selectedId: String(root.s ? root.s.idleLockMinutes : 10)
            options: [
                { id: "0", label: "NEVER" },
                { id: "5", label: "5 MIN" },
                { id: "10", label: "10 MIN" },
                { id: "15", label: "15 MIN" },
                { id: "30", label: "30 MIN" }
            ]
            reducedMotion: root.reducedMotion
            onOptionSelected: function(id) { if (root.s) root.s.setSetting("idleLockMinutes", parseInt(id, 10)) }
        }

        SettingsChoiceGroup {
            Layout.fillWidth: true
            label: "Display DPMS Sleep Timeout"
            sublabel: (root.s && root.s.idleDpmsMinutes > 0) ? (root.s.idleDpmsMinutes + " MIN") : "DISABLED"
            selectedId: String(root.s ? root.s.idleDpmsMinutes : 15)
            options: [
                { id: "0", label: "NEVER" },
                { id: "5", label: "5 MIN" },
                { id: "10", label: "10 MIN" },
                { id: "15", label: "15 MIN" },
                { id: "30", label: "30 MIN" }
            ]
            reducedMotion: root.reducedMotion
            onOptionSelected: function(id) { if (root.s) root.s.setSetting("idleDpmsMinutes", parseInt(id, 10)) }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceXs

            TacticalButton {
                Layout.fillWidth: true
                text: "LOCK NOW"
                iconName: "lock"
                variant: "primary"
                implicitHeight: Tokens.controlHeightSm
                reducedMotion: root.reducedMotion
                onClicked: {
                    if (root.backend && root.backend.session) root.backend.session.lock()
                }
            }

            TacticalButton {
                Layout.fillWidth: true
                text: "SESSION MENU"
                iconName: "power"
                variant: "danger"
                implicitHeight: Tokens.controlHeightSm
                reducedMotion: root.reducedMotion
                onClicked: root.openSessionRequested()
            }
        }
    }
}
