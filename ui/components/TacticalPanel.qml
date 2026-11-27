pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../tokens"

Rectangle {
    id: root

    property string code: ""
    property string title: ""
    property string statusText: ""
    property string statusTone: "signal" // "signal" | "neutral" | "alert" | "warning" | "muted"
    property bool alertState: false
    property bool availableState: true
    property bool showCornerTicks: true
    property int contentPadding: Tokens.spaceMd

    default property alias bodyContent: bodyHost.data

    readonly property bool hasHeader: code !== "" || title !== "" || statusText !== ""
    readonly property int topBannerHeight: hasHeader ? 24 : 0

    implicitWidth: 280
    implicitHeight: (hasHeader ? (topBannerHeight + border.width) : 0) + layoutCol.implicitHeight + contentPadding * 2
    color: alertState ? Tokens.alertSurface : Tokens.surface
    border.width: Tokens.borderWidth
    border.color: alertState ? Tokens.alert : (availableState ? Tokens.border : Tokens.borderSubtle)
    radius: Tokens.radiusPanel
    clip: radius > 0

    // Refined Tactical Header Band (Marathon top phosphor/volt rule + left strip)
    Rectangle {
        id: fullBleedBanner
        visible: root.hasHeader
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.border.width
        anchors.rightMargin: root.border.width
        anchors.topMargin: root.border.width
        height: root.topBannerHeight
        topLeftRadius: Math.max(0, root.radius - root.border.width)
        topRightRadius: Math.max(0, root.radius - root.border.width)
        color: root.alertState ? Tokens.alertSurface : Tokens.surfaceElevated

        // Top Marathon-style header bar accent (inset past corner radius to prevent corner bleed)
        Rectangle {
            height: 2
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Math.max(0, root.radius)
            anchors.rightMargin: Math.max(0, root.radius)
            color: root.alertState ? Tokens.alert : (root.availableState ? Tokens.signal : Tokens.borderSubtle)
        }

        Rectangle {
            width: 3
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.topMargin: Math.max(0, root.radius)
            color: root.alertState ? Tokens.alert : (root.availableState ? Tokens.signal : Tokens.borderSubtle)
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: root.alertState ? Tokens.alert : Tokens.borderSubtle
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Tokens.spaceMd
            anchors.rightMargin: Tokens.spaceSm
            spacing: Tokens.spaceSm

            Text {
                Layout.fillWidth: true
                text: root.code !== "" ? root.code : root.title
                color: root.alertState ? Tokens.alert : (root.availableState ? Tokens.muted : Tokens.textDisabled)
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                font.bold: true
                font.letterSpacing: 0.6
                elide: Text.ElideRight
            }
        }
    }

    // Crisp 4-sided outer frame overlay (keeps top/side borders intact above banner & clips)
    Rectangle {
        anchors.fill: parent
        z: 5
        color: "transparent"
        radius: root.radius
        border.width: root.border.width
        border.color: root.border.color
    }

    // Understated bottom-right registration bracket (only when sharp corners; inset on rounded panels)
    Rectangle {
        visible: root.showCornerTicks && root.radius === 0
        z: 6
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: Tokens.spaceSm
        height: Tokens.borderWidth * 2
        color: root.alertState ? Tokens.alert : Tokens.signalMuted
    }
    Rectangle {
        visible: root.showCornerTicks && root.radius === 0
        z: 6
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: Tokens.borderWidth * 2
        height: Tokens.spaceSm
        color: root.alertState ? Tokens.alert : Tokens.signalMuted
    }

    ColumnLayout {
        id: layoutCol
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.topMargin: (root.hasHeader ? (root.topBannerHeight + root.border.width) : 0) + root.contentPadding
        anchors.leftMargin: root.contentPadding
        anchors.rightMargin: root.contentPadding
        anchors.bottomMargin: root.contentPadding
        spacing: Tokens.spaceSm

        RowLayout {
            visible: root.title !== "" || root.statusText !== ""
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            Text {
                visible: root.title !== ""
                Layout.fillWidth: true
                text: root.title
                color: root.availableState ? Tokens.text : Tokens.muted
                font.family: Tokens.fontUi
                font.pixelSize: Tokens.fontTitle
                font.bold: true
                elide: Text.ElideRight
            }

            StatusPill {
                visible: root.statusText !== ""
                text: root.statusText
                tone: root.alertState ? "alert" : root.statusTone
            }
        }

        HudDivider {
            visible: root.title !== "" || root.statusText !== ""
            Layout.fillWidth: true
            withTicks: false
            lineColor: root.alertState ? Tokens.alert : Tokens.borderSubtle
        }

        ColumnLayout {
            id: bodyHost
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Tokens.spaceSm
        }
    }
}
