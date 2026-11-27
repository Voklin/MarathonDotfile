pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../tokens"
import "../logic/EmblemArtwork.js" as Art
import "../logic/DesktopParsing.js" as Parsing

Rectangle {
    id: root

    required property var session
    required property var appearance
    property var settings: null
    property bool reducedMotion: appearance ? appearance.reducedMotion : false
    readonly property bool lockActive: session ? session.locked : false
    readonly property bool showSpecimen: settings ? settings.lockShowHostSpecimen : true
    readonly property string backdropMode: settings ? (settings.lockBackdropMode || "tactical") : "tactical"
    readonly property bool authFailed: !!(session && session.authError !== "")
    readonly property bool compact: width < 820
    readonly property bool dense: height < 680

    readonly property url backdropSource: {
        if (backdropMode === "wallpaper" && settings) {
            if (settings.wallpaperId === "custom" && settings.customWallpaperPath !== "") {
                return Parsing.toFileUrl(settings.customWallpaperPath)
            }
            if (settings.wallpaperId === "grid-1080") {
                return Qt.resolvedUrl("../../design/wallpapers/marathon-grid-1920x1080.png")
            }
            if (settings.wallpaperId === "grid-4k" || settings.wallpaperId === "matrix") {
                return Qt.resolvedUrl("../../design/wallpapers/marathon-grid-3840x2160.png")
            }
        }
        if (backdropMode === "screenshot") return ""
        return Qt.resolvedUrl("../../design/wallpapers/marathon-lock-3840x2160.png")
    }

    visible: lockActive || opacity > 0.01
    opacity: lockActive ? 1.0 : 0.0
    color: Tokens.voidBg

    Behavior on opacity {
        NumberAnimation {
            duration: Tokens.motionMs(Tokens.durationPanel, root.reducedMotion)
            easing.type: Tokens.easingType
        }
    }

    onLockActiveChanged: {
        if (lockActive) passInput.focusInput()
        else passInput.unfocusInput()
    }

    Image {
        anchors.fill: parent
        source: root.backdropSource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        opacity: root.backdropMode === "wallpaper" ? 0.34 : 0.85
        visible: source !== "" && status === Image.Ready
    }

    // Architectural tactical grid & registration crosshairs (calm subtle texture)
    Canvas {
        id: lockGridCanvas
        anchors.fill: parent
        opacity: root.backdropMode === "screenshot" ? 0.35 : (root.backdropMode === "wallpaper" ? 0.28 : 0.20)
        Connections {
            target: Tokens
            function onBorderSubtleChanged() { lockGridCanvas.requestPaint() }
            function onBorderStrongChanged() { lockGridCanvas.requestPaint() }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var c = getContext("2d")
            c.reset()
            var step = 72
            c.strokeStyle = Tokens.borderSubtle.toString()
            c.lineWidth = 1
            c.beginPath()
            for (var x = step; x < width; x += step) {
                c.moveTo(x + 0.5, 56)
                c.lineTo(x + 0.5, height - 56)
            }
            for (var y = 72; y < height - 56; y += step) {
                c.moveTo(0, y + 0.5)
                c.lineTo(width, y + 0.5)
            }
            c.stroke()

            c.strokeStyle = Tokens.borderStrong.toString()
            c.lineWidth = 1.5
            for (var cx = step * 2; cx < width - step; cx += step * 3) {
                for (var cy = step * 2; cy < height - 80; cy += step * 2) {
                    c.beginPath()
                    c.moveTo(cx - 6, cy + 0.5)
                    c.lineTo(cx + 6, cy + 0.5)
                    c.moveTo(cx + 0.5, cy - 6)
                    c.lineTo(cx + 0.5, cy + 6)
                    c.stroke()
                }
            }
        }
    }

    // Subtle dark scrim to preserve card legibility on custom wallpapers
    Rectangle {
        anchors.fill: parent
        color: Tokens.voidBg
        opacity: root.backdropMode === "wallpaper" ? 0.58 : (root.backdropMode === "screenshot" ? 0.72 : 0.38)
    }

    // =========================================================================
    // TOP PERIMETER HUD BAR (mirrors TopHudBar & SDDM top telemetry bar)
    // =========================================================================
    Rectangle {
        id: topHud
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 38
        color: Tokens.surface
        border.width: Tokens.borderWidth
        border.color: root.authFailed ? Tokens.alert : Tokens.borderSubtle

        Rectangle {
            width: 3
            height: parent.height - Tokens.borderWidth * 2
            x: Tokens.borderWidth
            y: Tokens.borderWidth
            color: root.authFailed ? Tokens.alert : Tokens.signalMuted
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Tokens.spaceLg
            anchors.rightMargin: Tokens.spaceMd
            spacing: Tokens.spaceSm

            Text {
                text: "MARATHON // SESSION LOCK"
                color: Tokens.text
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontLabel
                font.bold: true
                font.letterSpacing: 0.8
            }

            Rectangle {
                visible: root.showSpecimen
                Layout.preferredWidth: Math.min(220, hostLbl.implicitWidth + 14)
                Layout.preferredHeight: 22
                color: Tokens.surfacePressed
                border.width: 1
                border.color: Tokens.borderSubtle
                Text {
                    id: hostLbl
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 7
                    anchors.rightMargin: 7
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: "HOST // " + (root.session ? (root.session.hostName || "HOST").toUpperCase() : "HOST")
                    color: Tokens.muted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.fontMicro
                }
            }

            Item { Layout.fillWidth: true }

            StatusPill {
                text: root.authFailed ? "DENIED" : "LOCKED"
                tone: root.authFailed ? "alert" : "signal"
                showDot: true
            }

            Rectangle {
                visible: root.width >= 680
                Layout.preferredWidth: topClockTxt.implicitWidth + 16
                Layout.preferredHeight: 22
                color: Tokens.surfacePressed
                border.width: 1
                border.color: Tokens.borderSubtle
                Text {
                    id: topClockTxt
                    anchors.centerIn: parent
                    text: (root.appearance ? root.appearance.clockText : "00:00:00")
                        + "  |  "
                        + (root.appearance ? root.appearance.dateText : "---")
                    color: Tokens.text
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.fontMicro
                    font.bold: true
                }
            }
        }
    }

    // =========================================================================
    // BOTTOM PERIMETER TELEMETRY BAR
    // =========================================================================
    Rectangle {
        id: bottomHud
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 34
        color: Tokens.surface
        border.width: Tokens.borderWidth
        border.color: Tokens.borderSubtle

        Rectangle {
            width: 3
            height: parent.height - Tokens.borderWidth * 2
            x: Tokens.borderWidth
            y: Tokens.borderWidth
            color: Tokens.signalMuted
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Tokens.spaceLg
            anchors.rightMargin: Tokens.spaceMd
            spacing: Tokens.spaceSm

            Text {
                text: "SECTOR // 04-TAU.IV // EXT-SESSION-LOCK-V1"
                color: Tokens.muted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: root.width >= 600
                text: "U73-PURE // PAM.UNIX // MARATHON TACTICAL"
                color: Tokens.signalMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
            }
        }
    }

    // =========================================================================
    // DUAL-BAY CENTER ASSEMBLY (Left U73 Sector Briefing + Right PAM Terminal)
    // =========================================================================
    RowLayout {
        anchors.centerIn: parent
        width: Math.min(root.compact ? 460 : 778, parent.width - Tokens.spaceXl * 2)
        height: rightPanel.implicitHeight
        spacing: 18

        // LEFT BAY: CUSTOM / PRESET EMBLEM & SECTOR RE-ENTRY CARD (secondary visual weight)
        Rectangle {
            id: leftBayCard
            visible: !root.compact
            Layout.preferredWidth: 300
            Layout.fillHeight: true
            color: Tokens.surface
            border.width: Tokens.borderWidth
            border.color: Tokens.border
            clip: true

            // Optional custom nameplate banner synced inside top header of Left Bay
            Item {
                id: lockBannerStrip
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 1
                height: 64
                visible: Tokens.customEmblemBannerUrl !== "" && lockCustomBannerImg.status === Image.Ready
                z: 2

                Image {
                    id: lockCustomBannerImg
                    anchors.fill: parent
                    source: Tokens.customEmblemBannerUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                }

                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(Tokens.surface.r, Tokens.surface.g, Tokens.surface.b, 0.52)
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: Tokens.signalBorder
                }
            }

            // Subtle corner brackets
            Rectangle { width: 8; height: 1; color: Tokens.borderStrong; z: 5 }
            Rectangle { width: 1; height: 8; color: Tokens.borderStrong; z: 5 }
            Rectangle { width: 8; height: 1; anchors.right: parent.right; color: Tokens.borderStrong; z: 5 }
            Rectangle { width: 1; height: 8; anchors.right: parent.right; color: Tokens.borderStrong; z: 5 }
            Rectangle { width: 8; height: 1; anchors.bottom: parent.bottom; color: Tokens.borderStrong; z: 5 }
            Rectangle { width: 1; height: 8; anchors.bottom: parent.bottom; color: Tokens.borderStrong; z: 5 }
            Rectangle { width: 8; height: 1; anchors.right: parent.right; anchors.bottom: parent.bottom; color: Tokens.signalMuted; z: 5 }
            Rectangle { width: 1; height: 8; anchors.right: parent.right; anchors.bottom: parent.bottom; color: Tokens.signalMuted; z: 5 }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Tokens.spaceMd
                spacing: Tokens.spaceSm
                z: 3

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "01 // SYSTEM RE-ENTRY"
                    color: Tokens.muted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.fontMicro
                    font.bold: true
                    font.letterSpacing: 1.0
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "WORKSTATION LOCKED"
                    color: Tokens.text
                    font.family: Tokens.fontUi
                    font.pixelSize: 17
                    font.bold: true
                }

                // Dynamic Emblem Card (Custom Icon or Active Geometric Preset)
                Rectangle {
                    id: u73Card
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: root.dense ? 168 : 190
                    Layout.preferredHeight: root.dense ? 168 : 190
                    color: Tokens.surface
                    border.width: 1
                    border.color: Tokens.border

                    Rectangle {
                        id: u73Banner
                        anchors.top: parent.top
                        anchors.topMargin: 1
                        anchors.left: parent.left
                        anchors.leftMargin: 1
                        anchors.right: parent.right
                        anchors.rightMargin: 1
                        height: 22
                        color: Tokens.surfaceElevated

                        Rectangle {
                            width: 3
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            color: Tokens.signalMuted
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: Tokens.borderSubtle
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            elide: Text.ElideRight
                            text: Tokens.customEmblemIconUrl !== "" ? "RUNNER // CUSTOM" : ("EMBLEM // " + Tokens.activeEmblem.serial)
                            color: Tokens.muted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.fontMicro
                            font.bold: true
                        }
                    }

                    Rectangle {
                        id: u73Bay
                        anchors.fill: parent
                        anchors.topMargin: 32
                        anchors.bottomMargin: 12
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        color: Tokens.surfacePressed
                        border.width: 1
                        border.color: Tokens.borderSubtle
                        clip: true

                        readonly property bool _customReady: Tokens.customEmblemIconUrl !== "" && lockCustomIconImg.status === Image.Ready

                        Image {
                            id: lockCustomIconImg
                            anchors.fill: parent
                            anchors.margins: 10
                            visible: u73Bay._customReady
                            source: Tokens.customEmblemIconUrl
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            smooth: true
                        }

                        Canvas {
                            id: lockEmblemCanvas
                            anchors.fill: parent
                            anchors.margins: 14
                            visible: !u73Bay._customReady
                            Connections {
                                target: Tokens
                                function onEmblemIdChanged() { lockEmblemCanvas.requestPaint() }
                                function onFactionIdChanged() { lockEmblemCanvas.requestPaint() }
                                function onCustomAccentHexChanged() { lockEmblemCanvas.requestPaint() }
                                function onSurfaceThemeChanged() { lockEmblemCanvas.requestPaint() }
                            }
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: Art.paintEmblemIcon(
                                getContext("2d"), width, height,
                                Tokens.activeEmblem.motif,
                                Tokens.signal.toString(),
                                Tokens.surfacePressed.toString(),
                                Tokens.muted.toString(),
                                Tokens.text.toString()
                            )
                        }
                    }
                }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 120
                    height: 1
                    color: Tokens.borderSubtle
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: (Tokens.customEmblemIconUrl !== "" ? "CUSTOM ARTWORK // IDLE GUARD" : (Tokens.activeEmblem.name + " // IDLE GUARD"))
                        + "\nCACHYOS WAYLAND SESSION"
                    color: Tokens.muted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.fontMicro
                    lineHeight: 1.35
                }
            }
        }

        // RIGHT BAY: AUTHENTICATION CARD & OPERATOR PAM TERMINAL
        TacticalPanel {
            id: rightPanel
            Layout.fillWidth: root.compact
            Layout.preferredWidth: root.compact ? -1 : 460
            Layout.fillHeight: true
            code: "AUTHENTICATION // TERMINAL ACCESS"
            title: "OPERATOR RE-AUTH"
            statusText: root.authFailed ? "REJECTED" : "GUARDED"
            statusTone: root.authFailed ? "alert" : "signal"
            alertState: root.authFailed

            Text {
                visible: root.showSpecimen
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: "02 // OPERATOR ID: " + (root.session ? (root.session.userName || "RUNNER").toUpperCase() : "RUNNER")
                color: Tokens.muted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontLabel
                font.bold: true
            }

            RunnerEmblemCard {
                visible: root.showSpecimen && root.compact
                Layout.fillWidth: true
                compact: false
                showSelector: false
                runnerName: root.session ? (root.session.userName || "RUNNER") : "RUNNER"
                reducedMotion: root.reducedMotion
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.appearance ? root.appearance.clockText : "00:00:00"
                color: Tokens.text
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontHero
                font.bold: true
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: (root.appearance ? root.appearance.dateText : "") + " // IDLE GUARD ACTIVE"
                color: Tokens.muted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontLabel
            }

            HudDivider { Layout.fillWidth: true }

            Text {
                text: "ACCESS KEY // PAM VERIFICATION"
                color: Tokens.muted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                font.bold: true
            }

            TacticalTextField {
                id: passInput
                Layout.fillWidth: true
                passwordMode: true
                placeholderText: "ENTER OPERATOR PASSPHRASE (PREVIEW: marathon)..."
                errorText: root.session ? root.session.authError : ""
                onTextSubmitted: {
                    if (root.session.unlock(passInput.text)) {
                        passInput.text = ""
                    }
                }
            }

            TacticalButton {
                Layout.fillWidth: true
                text: "AUTHENTICATE"
                iconName: "lock"
                variant: "primary"
                reducedMotion: root.reducedMotion
                onClicked: {
                    if (root.session.unlock(passInput.text)) {
                        passInput.text = ""
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "AUTH.PROTOCOL // HYPRLOCK-VERIFY"
                color: Tokens.borderStrong
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
            }
        }
    }
}
