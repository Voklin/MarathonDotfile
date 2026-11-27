pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../tokens"
import "../logic/EmblemArtwork.js" as Art

Item {
    id: root

    property string runnerName: Tokens.runnerName
    property bool compact: false
    property bool showSelector: false
    property bool showMediaEditor: false
    property bool allowMediaActions: true
    property bool pickerBusy: false
    property bool reducedMotion: false

    property bool _mediaExpanded: false

    signal emblemSelected(string emblemId)
    signal nameEdited(string nextName)
    signal pickIconRequested()
    signal pickBannerRequested()
    signal clearIconRequested()
    signal clearBannerRequested()
    signal iconPathEdited(string nextPath)
    signal bannerPathEdited(string nextPath)

    readonly property var emblemData: Tokens.activeEmblem
    readonly property bool hasCustomIcon: Tokens.customEmblemIconUrl !== ""
    readonly property bool hasCustomBanner: Tokens.customEmblemBannerUrl !== ""
    readonly property bool _customIconReady: hasCustomIcon && medallionCustomImg.status === Image.Ready
    readonly property bool _miniIconReady: hasCustomIcon && miniCustomImg.status === Image.Ready
    readonly property bool _customBannerReady: hasCustomBanner && bannerCustomImg.status === Image.Ready

    function unfocusInputs() {
        nameInput.unfocusInput()
        iconPathInput.unfocusInput()
        bannerPathInput.unfocusInput()
    }

    function paintEmblemIcon(ctx, w, h, motif, sig, bg, mutedCol, textCol) {
        Art.paintEmblemIcon(ctx, w, h, motif, sig, bg, mutedCol, textCol)
    }

    function paintNameplateBanner(ctx, w, h, motif) {
        var sig = Tokens.signal
        Art.paintNameplateBanner(
            ctx, w, h, motif,
            sig.toString(),
            Qt.rgba(sig.r, sig.g, sig.b, 0.16).toString(),
            Qt.rgba(sig.r, sig.g, sig.b, 0.34).toString(),
            Tokens.borderSubtle.toString(),
            Tokens.borderStrong.toString()
        )
    }

    implicitWidth: compact ? compactPlate.implicitWidth : 340
    implicitHeight: compact ? Tokens.controlHeightSm : fullCol.implicitHeight

    // =========================================================================
    // COMPACT HUD PLATE: Left Emblem Medallion (Custom/Vector) + Runner Handle
    // =========================================================================
    Rectangle {
        id: compactPlate
        visible: root.compact
        height: Tokens.controlHeightSm
        implicitWidth: compactRow.implicitWidth + Tokens.spaceSm * 2
        radius: Tokens.cornerRadius
        color: Tokens.surfacePressed
        border.width: Tokens.borderWidth
        border.color: compactMouse.containsMouse ? Tokens.signal : Tokens.borderStrong

        Row {
            id: compactRow
            anchors.centerIn: parent
            spacing: Tokens.spaceXs

            Rectangle {
                width: 18
                height: 18
                radius: 9
                anchors.verticalCenter: parent.verticalCenter
                color: Tokens.background
                border.width: 1
                border.color: Tokens.signal
                clip: true

                Image {
                    id: miniCustomImg
                    anchors.fill: parent
                    anchors.margins: 2
                    visible: root._miniIconReady
                    source: Tokens.customEmblemIconUrl
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                }

                Canvas {
                    id: miniGlyph
                    visible: !root._miniIconReady
                    anchors.fill: parent
                    anchors.margins: 2
                    Connections {
                        target: Tokens
                        function onEmblemIdChanged() { miniGlyph.requestPaint() }
                        function onFactionIdChanged() { miniGlyph.requestPaint() }
                        function onCustomAccentHexChanged() { miniGlyph.requestPaint() }
                    }
                    onPaint: root.paintEmblemIcon(
                        getContext("2d"), width, height,
                        root.emblemData.motif,
                        Tokens.signal.toString(),
                        Tokens.background.toString(),
                        Tokens.muted.toString(),
                        Tokens.text.toString()
                    )
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (Tokens.runnerName || "RUNNER").toUpperCase()
                color: Tokens.text
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                font.bold: true
                font.letterSpacing: 0.6
            }
        }

        MouseArea {
            id: compactMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                Tokens.cycleEmblem()
                root.emblemSelected(Tokens.emblemId)
            }
        }
    }

    // =========================================================================
    // FULL NAMEPLATE BANNER MODE: ~5:1 Destiny Banner + Marathon Medallion
    // =========================================================================
    ColumnLayout {
        id: fullCol
        visible: !root.compact
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spaceXs

        Rectangle {
            id: bannerBox
            Layout.fillWidth: true
            Layout.preferredHeight: 68
            radius: Tokens.cornerRadius
            color: Tokens.surfacePressed
            border.width: Tokens.borderWidth
            border.color: bannerMouse.containsMouse ? Tokens.signal : Tokens.borderStrong
            clip: true

            Image {
                id: bannerCustomImg
                anchors.fill: parent
                anchors.margins: bannerBox.border.width
                visible: root._customBannerReady
                source: Tokens.customEmblemBannerUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                opacity: 0.72
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: bannerBox.border.width
                visible: root._customBannerReady
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(Tokens.surfacePressed.r, Tokens.surfacePressed.g, Tokens.surfacePressed.b, 0.96) }
                    GradientStop { position: 0.42; color: Qt.rgba(Tokens.surfacePressed.r, Tokens.surfacePressed.g, Tokens.surfacePressed.b, 0.72) }
                    GradientStop { position: 1.0; color: Qt.rgba(Tokens.surfacePressed.r, Tokens.surfacePressed.g, Tokens.surfacePressed.b, 0.16) }
                }
            }

            Canvas {
                id: decalCanvas
                visible: !root._customBannerReady
                anchors.fill: parent
                Connections {
                    target: Tokens
                    function onEmblemIdChanged() { decalCanvas.requestPaint() }
                    function onFactionIdChanged() { decalCanvas.requestPaint() }
                    function onCustomAccentHexChanged() { decalCanvas.requestPaint() }
                }
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: root.paintNameplateBanner(getContext("2d"), width, height, root.emblemData.motif)
            }

            // Left accent bar inset cleanly inside border
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.margins: bannerBox.border.width
                width: 3
                color: Tokens.signal
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Tokens.spaceMd
                anchors.rightMargin: Tokens.spaceSm
                spacing: Tokens.spaceMd

                // Far-left circular Marathon emblem medallion (Custom Image or Vector)
                Rectangle {
                    Layout.preferredWidth: 46
                    Layout.preferredHeight: 46
                    radius: 23
                    color: Tokens.background
                    border.width: 2
                    border.color: Tokens.signal
                    clip: true

                    Image {
                        id: medallionCustomImg
                        anchors.fill: parent
                        anchors.margins: 4
                        visible: root._customIconReady
                        source: Tokens.customEmblemIconUrl
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        smooth: true
                    }

                    Canvas {
                        id: medallionGlyph
                        visible: !root._customIconReady
                        anchors.fill: parent
                        anchors.margins: 7
                        Connections {
                            target: Tokens
                            function onEmblemIdChanged() { medallionGlyph.requestPaint() }
                            function onFactionIdChanged() { medallionGlyph.requestPaint() }
                            function onCustomAccentHexChanged() { medallionGlyph.requestPaint() }
                        }
                        onPaint: root.paintEmblemIcon(
                            getContext("2d"), width, height,
                            root.emblemData.motif,
                            Tokens.signal.toString(),
                            Tokens.background.toString(),
                            Tokens.muted.toString(),
                            Tokens.text.toString()
                        )
                    }
                }

                // Clean Runner Handle + emblem label (title-free)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: (Tokens.runnerName || "RUNNER").toUpperCase()
                        color: Tokens.text
                        font.family: Tokens.fontUi
                        font.pixelSize: Tokens.fontTitle + 2
                        font.bold: true
                        font.letterSpacing: 0.5
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: {
                            var base = root.emblemData.name + "  ·  " + root.emblemData.serial
                            if (root.hasCustomIcon || root.hasCustomBanner) {
                                return (root.hasCustomIcon ? "CUSTOM ICON" : root.emblemData.name)
                                    + (root.hasCustomBanner ? "  ·  CUSTOM BANNER" : ("  ·  " + root.emblemData.serial))
                            }
                            return base
                        }
                        color: (root.hasCustomIcon || root.hasCustomBanner) ? Tokens.signal : Tokens.muted
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.fontMicro
                        font.letterSpacing: 0.6
                        elide: Text.ElideRight
                    }
                }
            }

            MouseArea {
                id: bannerMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    Tokens.cycleEmblem()
                    root.emblemSelected(Tokens.emblemId)
                }
            }
        }

        // Single clean callsign field
        TacticalTextField {
            id: nameInput
            visible: root.showSelector
            Layout.fillWidth: true
            text: Tokens.runnerName
            placeholderText: "CALLSIGN / RUNNER NAME..."
            onTextChanged: {
                if (nameInput.text.trim() !== "") {
                    Tokens.setRunnerName(nameInput.text)
                    root.nameEdited(Tokens.runnerName)
                }
            }
        }

        // 3x2 Graphic Emblem Picker Grid (Icon Preview + Emblem Name)
        GridLayout {
            visible: root.showSelector
            Layout.fillWidth: true
            columns: 3
            columnSpacing: Tokens.spaceXs
            rowSpacing: Tokens.spaceXs

            Repeater {
                model: Tokens.emblems
                delegate: Rectangle {
                    id: embCard
                    required property var modelData
                    readonly property bool isCurrent: Tokens.emblemId === embCard.modelData.id && !root.hasCustomIcon
                    Layout.fillWidth: true
                    implicitHeight: 46
                    radius: Tokens.cornerRadius
                    color: embCard.isCurrent ? Tokens.surfaceElevated : (embTileMouse.containsMouse ? Tokens.surface : Tokens.surfacePressed)
                    border.width: embCard.isCurrent ? Tokens.focusBorderWidth : Tokens.borderWidth
                    border.color: embCard.isCurrent ? Tokens.signal : (embTileMouse.containsMouse ? Tokens.borderStrong : Tokens.borderSubtle)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Tokens.spaceXs
                        anchors.rightMargin: Tokens.spaceXs
                        spacing: Tokens.spaceXs

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: Tokens.background
                            border.width: 1
                            border.color: embCard.isCurrent ? Tokens.signal : Tokens.borderStrong

                            Canvas {
                                id: tileIcon
                                anchors.fill: parent
                                anchors.margins: 4
                                Connections {
                                    target: Tokens
                                    function onFactionIdChanged() { tileIcon.requestPaint() }
                                    function onCustomAccentHexChanged() { tileIcon.requestPaint() }
                                }
                                onPaint: root.paintEmblemIcon(
                                    getContext("2d"), width, height,
                                    embCard.modelData.motif,
                                    Tokens.signal.toString(),
                                    Tokens.background.toString(),
                                    Tokens.muted.toString(),
                                    Tokens.text.toString()
                                )
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                Layout.fillWidth: true
                                text: embCard.modelData.name
                                color: embCard.isCurrent ? Tokens.signal : Tokens.text
                                font.family: Tokens.fontMono
                                font.pixelSize: 9
                                font.bold: embCard.isCurrent
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: embCard.modelData.serial
                                color: Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: 8
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        id: embTileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.hasCustomIcon) {
                                iconPathInput.text = ""
                                root.clearIconRequested()
                            }
                            Tokens.setEmblem(embCard.modelData.id)
                            root.emblemSelected(embCard.modelData.id)
                        }
                    }
                }
            }
        }

        // Custom Icon & Banner Artwork Header / Collapse Toggle (only in compact hosts like Control Center)
        Rectangle {
            visible: root.showSelector && root.allowMediaActions && !root.showMediaEditor
            Layout.fillWidth: true
            implicitHeight: 30
            radius: Tokens.cornerRadius
            color: Tokens.surface
            border.width: Tokens.borderWidth
            border.color: (root.hasCustomIcon || root.hasCustomBanner) ? Tokens.signalBorder : Tokens.borderSubtle

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Tokens.spaceSm
                anchors.rightMargin: Tokens.spaceXs
                spacing: Tokens.spaceXs

                Text {
                    Layout.fillWidth: true
                    text: (root.hasCustomIcon || root.hasCustomBanner)
                        ? ("CUSTOM ARTWORK // " + (root.hasCustomIcon ? "ICON" : "") + (root.hasCustomIcon && root.hasCustomBanner ? " + " : "") + (root.hasCustomBanner ? "BANNER" : ""))
                        : "CUSTOM EMBLEM ARTWORK // PNG, JPG, WEBP, SVG"
                    color: (root.hasCustomIcon || root.hasCustomBanner) ? Tokens.signal : Tokens.muted
                    font.family: Tokens.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    elide: Text.ElideRight
                }

                TacticalButton {
                    text: root._mediaExpanded ? "HIDE" : "CUSTOMIZE"
                    variant: root._mediaExpanded ? "primary" : "ghost"
                    implicitHeight: 22
                    implicitWidth: 92
                    onClicked: root._mediaExpanded = !root._mediaExpanded
                }
            }
        }

        // Custom Medallion Icon & Banner Pickers (always shown in Settings Profile or when expanded in Control Center)
        Rectangle {
            visible: root.showSelector && root.allowMediaActions && (root.showMediaEditor || root._mediaExpanded)
            Layout.fillWidth: true
            implicitHeight: mediaCol.implicitHeight + Tokens.spaceSm * 2
            radius: Tokens.cornerRadius
            color: Tokens.surfacePressed
            border.width: Tokens.borderWidth
            border.color: Tokens.border

            ColumnLayout {
                id: mediaCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Tokens.spaceSm
                spacing: Tokens.spaceXs

                Text {
                    Layout.fillWidth: true
                    text: "MEDALLION ICON (CENTER / HUD / HYPRLOCK)"
                    color: Tokens.muted
                    font.family: Tokens.fontMono
                    font.pixelSize: 9
                    font.bold: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceXs

                    TacticalTextField {
                        id: iconPathInput
                        Layout.fillWidth: true
                        implicitHeight: Tokens.controlHeightSm + 6
                        text: Tokens.customEmblemIconPath
                        placeholderText: "/path/to/icon.png or .svg (Enter)"
                        onTextSubmitted: root.iconPathEdited(iconPathInput.text.trim())
                    }

                    TacticalButton {
                        text: root.pickerBusy ? "..." : "PICK ICON"
                        variant: "accent"
                        enabled: !root.pickerBusy
                        implicitHeight: Tokens.controlHeightSm + 6
                        implicitWidth: 78
                        onClicked: root.pickIconRequested()
                    }

                    TacticalButton {
                        text: "RESET"
                        variant: "ghost"
                        enabled: root.hasCustomIcon
                        implicitHeight: Tokens.controlHeightSm + 6
                        implicitWidth: 54
                        onClicked: {
                            iconPathInput.text = ""
                            root.clearIconRequested()
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "NAMEPLATE BANNER (5:1 CARD / HYPRLOCK HEADER)"
                    color: Tokens.muted
                    font.family: Tokens.fontMono
                    font.pixelSize: 9
                    font.bold: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceXs

                    TacticalTextField {
                        id: bannerPathInput
                        Layout.fillWidth: true
                        implicitHeight: Tokens.controlHeightSm + 6
                        text: Tokens.customEmblemBannerPath
                        placeholderText: "/path/to/banner.png or .svg (Enter)"
                        onTextSubmitted: root.bannerPathEdited(bannerPathInput.text.trim())
                    }

                    TacticalButton {
                        text: root.pickerBusy ? "..." : "PICK BANNER"
                        variant: "default"
                        enabled: !root.pickerBusy
                        implicitHeight: Tokens.controlHeightSm + 6
                        implicitWidth: 92
                        onClicked: root.pickBannerRequested()
                    }

                    TacticalButton {
                        text: "RESET"
                        variant: "ghost"
                        enabled: root.hasCustomBanner
                        implicitHeight: Tokens.controlHeightSm + 6
                        implicitWidth: 54
                        onClicked: {
                            bannerPathInput.text = ""
                            root.clearBannerRequested()
                        }
                    }
                }
            }
        }
    }
}
