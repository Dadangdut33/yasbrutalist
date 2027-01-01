pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import "../BrutKit"
import "../BrutSkin"
import "Model.js" as Model

// Dedicated About & Support page reading version metadata from manifest.json
// and sponsorship platforms directly from .github/FUNDING.yml.
Column {
    id: page

    required property var win
    required property Look kit

    readonly property var manifest: {
        try {
            return JSON.parse(FileStore.read(Qt.resolvedUrl("../../manifest.json"))) ?? {}
        } catch (_) { return {} }
    }
    readonly property string shellVersion: manifest.shellVersion ?? "1.0"
    readonly property int pkgVersion: manifest.version ?? 1
    readonly property string releasedDate: manifest.released ?? ""
    readonly property string repoUrl: "https://github.com/Dadangdut33/yasbrutalist"

    readonly property string fundingRaw: {
        const primary = FileStore.read(Qt.resolvedUrl("../../.github/FUNDING.yml"))
        if (primary && primary.trim() !== "") return primary
        return FileStore.read(Qt.resolvedUrl("../../FUNDING.yml")) || ""
    }
    readonly property var fundingLinks: Model.parseFundingYaml(fundingRaw)
    property string copiedUrl: ""

    spacing: 16

    TextEdit { id: clipProxy; visible: false }
    Timer { id: copyReset; interval: 1800; onTriggered: page.copiedUrl = "" }

    function copyLink(url) {
        clipProxy.text = url
        clipProxy.selectAll()
        clipProxy.copy()
        copiedUrl = url
        copyReset.restart()
    }

    function toneColor(tone) {
        if (tone === "coral") return page.kit.coral
        if (tone === "pink") return page.kit.pink
        if (tone === "yellow") return page.kit.yellow
        if (tone === "orange") return page.kit.orange
        if (tone === "green") return page.kit.green
        if (tone === "purple") return page.kit.purple
        if (tone === "teal") return page.kit.teal
        return page.kit.sky
    }

    component AboutCard: Item {
        id: cardBox
        property string heading: ""
        property string subtitle: ""
        property string badge: ""
        property color badgeFill: page.kit.yellow
        default property alias body: inner.data
        width: page.width
        height: inner.implicitHeight + 36

        Rectangle {
            x: 4; y: 4
            width: parent.width - 4; height: parent.height - 4
            radius: 14; color: page.kit.slab
            border.width: 2; border.color: page.kit.ink
        }
        Rectangle {
            width: parent.width - 4; height: parent.height - 4
            radius: 14; color: page.kit.face
            border.width: 2; border.color: page.kit.ink

            Column {
                id: inner
                x: 20; y: 16; width: parent.width - 40; spacing: 14

                Item {
                    visible: cardBox.heading !== ""
                    width: parent.width
                    height: hdrCol.implicitHeight
                    Column {
                        id: hdrCol
                        width: parent.width - (cardBox.badge !== "" ? 140 : 0)
                        spacing: 2
                        Text { text: cardBox.heading; font: page.kit.titleFont; color: page.kit.text }
                        Text {
                            visible: cardBox.subtitle !== ""
                            width: parent.width; wrapMode: Text.WordWrap
                            text: cardBox.subtitle; font: page.kit.smallFont; color: page.kit.secondary
                        }
                    }
                    Tag {
                        visible: cardBox.badge !== ""
                        anchors { right: parent.right; top: parent.top }
                        look: page.kit; fill: cardBox.badgeFill; label: cardBox.badge
                    }
                }
            }
        }
    }

    // ==================== HERO CARD ====================
    AboutCard {
        objectName: "about-hero-card"

        Row {
            width: parent.width; spacing: 16

            Rectangle {
                width: 68; height: 68; radius: 16
                color: page.kit.yellow
                border.width: 3; border.color: page.kit.ink
                Text {
                    anchors.centerIn: parent
                    text: "Y"
                    font.family: "Segoe UI"; font.pixelSize: 36; font.weight: Font.Black
                    color: page.kit.onFill
                }
            }

            Column {
                width: parent.width - 84
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Row {
                    spacing: 10
                    Text {
                        text: page.manifest.title || "Yasbrutalist"
                        font.family: "Segoe UI"; font.pixelSize: 24; font.weight: Font.Black
                        color: page.kit.text
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Tag {
                        objectName: "about-version-tag"
                        anchors.verticalCenter: parent.verticalCenter
                        look: page.kit; fill: page.kit.accent
                        label: "v" + page.shellVersion + " · pkg " + page.pkgVersion
                    }
                    Tag {
                        visible: page.releasedDate !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        look: page.kit; fill: page.kit.inset
                        label: page.releasedDate
                    }
                }

                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "A modular Windows shell for YASB 3 with multi-bar layouts, connected frames, interactive desktop widgets, Control Center, Clipboard+, custom OSD & notification toasts, wallpapers, Matugen palettes, and an integrated launcher."
                    font: page.kit.strongFont; color: page.kit.secondary
                }
            }
        }

        Flow {
            width: parent.width; spacing: 10

            Raised {
                objectName: "about-support-jump"
                visible: page.fundingLinks.length > 0
                look: page.kit; height: 36
                glyph: "\ueb51"; label: "Support me"
                fill: page.kit.coral
                onClicked: Qt.openUrlExternally(page.fundingLinks[0].url)
            }
            Raised {
                objectName: "about-repo-btn"
                look: page.kit; height: 36
                glyph: "\ue774"; label: "GitHub repository"
                fill: page.kit.face
                onClicked: Qt.openUrlExternally(page.repoUrl)
            }
            Raised {
                look: page.kit; height: 36
                glyph: "\ue896"; label: "Releases"
                fill: page.kit.face
                onClicked: Qt.openUrlExternally(page.repoUrl + "/releases")
            }
            Raised {
                look: page.kit; height: 36
                glyph: "\ue946"; label: "Report an issue"
                fill: page.kit.face
                onClicked: Qt.openUrlExternally(page.repoUrl + "/issues")
            }
            Raised {
                look: page.kit; height: 36
                glyph: "\ue82d"; label: "Changelog"
                fill: page.kit.yellow
                onClicked: Shell.openOnboarding(1)
            }
            Raised {
                objectName: "about-redo-onboarding"
                look: page.kit; height: 36
                glyph: "\ue72c"; label: "Redo onboarding"
                fill: page.kit.sky
                onClicked: Shell.openOnboarding(0)
            }
            Raised {
                look: page.kit; height: 36
                glyph: "\ue895"; label: "Check updates"
                fill: page.kit.green
                onClicked: page.win.page = 5
            }
        }
    }

    // ==================== SUPPORT ME (LIVE FROM FUNDING.YML) ====================
    AboutCard {
        objectName: "about-support-card"
        heading: "Support me"
        subtitle: "Enjoying Yasbrutalist? You can help support ongoing development using any of the platforms below."
        badge: page.fundingLinks.length + (page.fundingLinks.length === 1 ? " platform" : " platforms")
        badgeFill: page.kit.pink

        Column {
            width: parent.width; spacing: 10

            Repeater {
                model: page.fundingLinks
                delegate: Rectangle {
                    id: fundRow
                    required property var modelData
                    required property int index
                    objectName: "about-funding-row-" + index
                    width: parent.width
                    height: 64; radius: 11
                    color: page.kit.inset
                    border.width: 2; border.color: page.kit.ink

                    Row {
                        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 12

                        Rectangle {
                            width: 40; height: 40; radius: 10
                            color: page.toneColor(fundRow.modelData.tone)
                            border.width: 2; border.color: page.kit.ink
                            Text {
                                anchors.centerIn: parent
                                text: fundRow.modelData.icon
                                font.family: page.kit.iconFont.family; font.pixelSize: 18
                                color: page.kit.onFill
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Text {
                                text: fundRow.modelData.label
                                font: page.kit.strongFont; color: page.kit.text
                            }
                            Text {
                                text: fundRow.modelData.url
                                font.family: "Cascadia Mono"; font.pixelSize: 11
                                color: page.kit.secondary
                            }
                        }
                    }

                    Row {
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 8

                        Raised {
                            objectName: "about-funding-copy-" + fundRow.index
                            look: page.kit; height: 32
                            glyph: "\ue8c8"
                            label: page.copiedUrl === fundRow.modelData.url ? "Copied" : "Copy"
                            fill: page.copiedUrl === fundRow.modelData.url ? page.kit.green : page.kit.face
                            onClicked: page.copyLink(fundRow.modelData.url)
                        }
                        Raised {
                            objectName: "about-funding-open-" + fundRow.index
                            look: page.kit; height: 32
                            glyph: "\ue8a7"
                            label: "Support on " + fundRow.modelData.label
                            fill: page.toneColor(fundRow.modelData.tone)
                            onClicked: Qt.openUrlExternally(fundRow.modelData.url)
                        }
                    }
                }
            }

            Text {
                visible: page.fundingLinks.length === 0
                width: parent.width; wrapMode: Text.WordWrap
                text: "No funding links configured in .github/FUNDING.yml."
                font: page.kit.strongFont; color: page.kit.secondary
            }
        }
    }

    // ==================== CREDITS & ATTRIBUTION ====================
    AboutCard {
        objectName: "about-credits-card"
        heading: "Credits & Attribution"
        subtitle: "Built with respect for the open-source projects that make this shell possible."

        Column {
            width: parent.width; spacing: 8

            Repeater {
                model: [
                    {
                        role: "Shell author",
                        name: "Dadangdut33",
                        detail: "Simple neobrutalism yasb shell",
                        url: "https://github.com/Dadangdut33/yasbrutalist",
                        tone: "yellow"
                    },
                    {
                        role: "Original base",
                        name: "amnweb (amnweb.neobrutal)",
                        detail: "Original YASB 3 Neobrutal shell foundation, BrutKit styling primitives, and the YASB 3.0 desktop bar runtime.",
                        url: "https://github.com/amnweb/yasb",
                        tone: "sky"
                    },
                    {
                        role: "Runtime & stack",
                        name: "YASB 3.0 · Qt Quick / QML",
                        detail: "Native Windows desktop bar framework powered by Qt 6 Quick, Win32/DWM integration, and Segoe Fluent Icons.",
                        url: "https://github.com/amnweb/yasb",
                        tone: "green"
                    }
                ]
                delegate: Rectangle {
                    id: credRow
                    required property var modelData
                    width: parent.width
                    height: credInner.implicitHeight + 20
                    radius: 10
                    color: page.kit.inset
                    border.width: 2; border.color: page.kit.ink

                    Row {
                        id: credInner
                        x: 14; y: 10; width: parent.width - 28
                        spacing: 12

                        Column {
                            width: parent.width - 100
                            spacing: 3
                            Row {
                                spacing: 8
                                Text {
                                    text: credRow.modelData.name
                                    font: page.kit.strongFont; color: page.kit.text
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Tag {
                                    look: page.kit
                                    fill: page.toneColor(credRow.modelData.tone)
                                    label: credRow.modelData.role
                                }
                            }
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap
                                text: credRow.modelData.detail
                                font: page.kit.smallFont; color: page.kit.secondary
                            }
                        }

                        Raised {
                            anchors.verticalCenter: parent.verticalCenter
                            look: page.kit; width: 86; height: 30
                            glyph: "\ue8a7"; label: "Open"
                            fill: page.kit.face
                            onClicked: Qt.openUrlExternally(credRow.modelData.url)
                        }
                    }
                }
            }
        }
    }
}
