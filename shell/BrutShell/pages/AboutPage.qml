pragma ComponentBehavior: Bound

import QtQuick
import ".."
import Yasb
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model
import "../ProcessData.js" as ProcessData

// Dedicated About & Support page reading version metadata from manifest.json,
// cached GitHub contributors & stargazers, and sponsorship links from .github/FUNDING.yml.
Column {
    id: page

    required property var win
    required property Look kit

    readonly property var manifest: {
        try {
            return JSON.parse(FileStore.read(Qt.resolvedUrl("../../../manifest.json"))) ?? {}
        } catch (_) { return {} }
    }
    readonly property string shellVersion: manifest.shellVersion ?? "1.0"
    readonly property int pkgVersion: manifest.version ?? 1
    readonly property string releasedDate: manifest.released ?? ""
    readonly property string repoSlug: "Dadangdut33/yasbrutalist"
    readonly property string repoUrl: "https://github.com/" + repoSlug
    readonly property string communityScript: decodeURIComponent(Qt.resolvedUrl("../scripts/repo_community.ps1").toString().replace("file:///", ""))
    readonly property string communityCachePath: Shell.shellData.file("repo-community-cache.json")
    readonly property string githubTokenPath: Shell.shellData.file("github_token.txt")
    readonly property int communityCacheTtlMs: 360 * 60000

    readonly property string fundingRaw: {
        const primary = FileStore.read(Qt.resolvedUrl("../../../.github/FUNDING.yml"))
        if (primary && primary.trim() !== "") return primary
        return FileStore.read(Qt.resolvedUrl("../../../FUNDING.yml")) || ""
    }
    readonly property var fundingLinks: Model.parseFundingYaml(fundingRaw)
    property string copiedUrl: ""

    property bool communityLoading: communityProc.running
    property bool communityCached: false
    property bool communityOffline: false
    property bool stargazersAuthRequired: false
    property string communityError: ""
    property real communityFetchedAt: 0
    property int starCount: 0
    property int forkCount: 0
    property var contributors: []
    property var stargazers: []
    property bool _destroyed: false

    spacing: 16

    TextEdit { id: clipProxy; visible: false }
    Timer { id: copyReset; interval: 1800; onTriggered: page.copiedUrl = "" }

    Process {
        id: communityProc
        onFinished: (exitCode, stdout, stderr) => {
            if (page._destroyed || Shell.shuttingDown) return
            const text = String(stdout || "").trim()
            if (!text) {
                page.communityOffline = true
                if (page.contributors.length === 0 && page.starCount === 0)
                    page.communityError = "Offline — connect to the internet to load contributors and stars."
                else
                    page.communityError = "Offline — showing cached contributors and stars."
                return
            }
            const lines = text.split(/\r?\n/)
            for (let i = lines.length - 1; i >= 0; i--) {
                const line = lines[i].trim()
                if (!line.startsWith("{")) continue
                try {
                    page.applyCommunity(JSON.parse(line))
                    return
                } catch (_) {}
            }
            page.communityOffline = true
            page.communityError = page.contributors.length > 0
                ? "Offline — showing cached contributors and stars."
                : "Could not load repository stats right now."
        }
        onFailed: {
            if (page._destroyed || Shell.shuttingDown) return
            page.communityOffline = true
            page.communityError = page.contributors.length > 0
                ? "Offline — showing cached contributors and stars."
                : "Offline — connect to the internet to load contributors and stars."
        }
    }

    Component.onCompleted: {
        const fresh = loadCommunityCache()
        if (!fresh) fetchCommunity(false)
    }

    Component.onDestruction: {
        _destroyed = true
        if (communityProc.running) {
            try { communityProc.kill() } catch (_) {}
        }
    }

    function hasLocalGitHubToken() {
        try {
            const raw = FileStore.read(githubTokenPath)
            return !!(raw && raw.trim().length > 0)
        } catch (_) { return false }
    }

    function loadCommunityCache() {
        try {
            const raw = FileStore.read(communityCachePath)
            if (!raw || !raw.trim()) return false
            const parsed = JSON.parse(raw)
            if (!parsed || !parsed.ok) return false
            applyCommunity(Object.assign({}, parsed, { cached: true, offline: false }))
            const age = Date.now() - Number(parsed.fetchedAt || 0)
            const needsAuthUpgrade = !!parsed.stargazersAuthRequired && hasLocalGitHubToken()
            return !needsAuthUpgrade && age >= 0 && age < communityCacheTtlMs
        } catch (_) { return false }
    }

    function applyCommunity(data) {
        if (!data || typeof data !== "object") return
        const nextContribs = ProcessData.toList(data.contributors)
        const nextStars = ProcessData.toList(data.stargazers)
        if (data.ok) {
            starCount = Math.max(0, Number(data.starCount || 0))
            forkCount = Math.max(0, Number(data.forkCount || 0))
            contributors = nextContribs
            stargazers = nextStars
            stargazersAuthRequired = !!data.stargazersAuthRequired
            communityCached = !!data.cached
            communityOffline = !!data.offline
            communityError = String(data.error || "")
            if (Number(data.fetchedAt || 0) > 0) communityFetchedAt = Number(data.fetchedAt)
        } else {
            communityOffline = !!data.offline
            communityError = String(data.error || "Offline — connect to the internet to load contributors and stars.")
        }
    }

    function fetchCommunity(force) {
        if (_destroyed || Shell.shuttingDown || communityProc.running) return
        communityError = ""
        const args = [
            "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", communityScript,
            "-Repo", repoSlug,
            "-CachePath", communityCachePath,
            "-TokenPath", githubTokenPath
        ]
        if (force) args.push("-Force")
        communityProc.start("powershell.exe", args)
    }

    function initialsFor(login) {
        const s = String(login || "?").replace(/[^a-zA-Z0-9]/g, "")
        return (s.slice(0, 2) || "?").toUpperCase()
    }

    function cacheAgeLabel() {
        if (communityFetchedAt <= 0) return ""
        const mins = Math.max(0, Math.floor((Date.now() - communityFetchedAt) / 60000))
        if (mins < 1) return "Updated just now"
        if (mins < 60) return "Updated " + mins + "m ago"
        const hrs = Math.floor(mins / 60)
        if (hrs < 24) return "Updated " + hrs + "h ago"
        return "Updated " + Math.floor(hrs / 24) + "d ago"
    }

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
                objectName: "about-hero-star"
                look: page.kit; height: 36
                glyph: "\ue735"
                label: page.starCount > 0 ? ("Star on GitHub · " + page.starCount) : "Star on GitHub"
                fill: page.kit.yellow
                onClicked: Qt.openUrlExternally(page.repoUrl)
            }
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

    // ==================== COMMUNITY, CONTRIBUTORS & STARS ====================
    AboutCard {
        objectName: "about-community-card"
        heading: "Community & Stars"
        subtitle: "Contributors and stargazers from GitHub — cached locally for 6 hours so it works offline too."
        badge: page.starCount > 0
            ? ("★ " + page.starCount + (page.starCount === 1 ? " star" : " stars"))
            : (page.communityOffline ? "Offline" : "GitHub")
        badgeFill: page.communityOffline && page.starCount === 0 ? page.kit.inset : page.kit.yellow

        // Star CTA banner
        Rectangle {
            objectName: "about-star-cta"
            width: parent.width
            height: ctaRow.implicitHeight + 24
            radius: 11
            color: page.kit.inset
            border.width: 2; border.color: page.kit.ink

            Row {
                id: ctaRow
                x: 14; y: 12; width: parent.width - 28
                spacing: 12

                Rectangle {
                    width: 42; height: 42; radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    color: page.kit.yellow
                    border.width: 2; border.color: page.kit.ink
                    Text {
                        anchors.centerIn: parent
                        text: "\ue735"
                        font.family: page.kit.iconFont.family; font.pixelSize: 20
                        color: page.kit.onFill
                    }
                }

                Column {
                    width: Math.max(140, parent.width - 42 - ctaButtons.implicitWidth - 24)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "Enjoying Yasbrutalist? Give it a star on GitHub!"
                        font: page.kit.strongFont; color: page.kit.text
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: page.starCount > 0
                            ? (page.starCount + (page.starCount === 1 ? " star" : " stars")
                               + (page.forkCount > 0 ? (" · " + page.forkCount + (page.forkCount === 1 ? " fork" : " forks")) : "")
                               + " — starring helps more Windows users discover the project.")
                            : "Starring the repo helps more Windows & YASB 3 users discover Yasbrutalist."
                        font: page.kit.smallFont; color: page.kit.secondary
                    }
                }

                Row {
                    id: ctaButtons
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Raised {
                        objectName: "about-community-refresh"
                        look: page.kit; height: 32
                        glyph: "\ue72c"
                        label: page.communityLoading ? "Syncing..." : "Refresh"
                        fill: page.kit.face
                        enabled: !page.communityLoading
                        onClicked: page.fetchCommunity(true)
                    }
                    Raised {
                        objectName: "about-star-cta-btn"
                        look: page.kit; height: 32
                        glyph: "\ue734"; label: "Star repo"
                        fill: page.kit.yellow
                        onClicked: Qt.openUrlExternally(page.repoUrl)
                    }
                }
            }
        }

        // Loading / offline status bar
        Rectangle {
            objectName: "about-community-status"
            visible: page.communityLoading || page.communityOffline || page.communityError !== ""
            width: parent.width
            height: statusRow.implicitHeight + 16
            radius: 10
            color: page.kit.inset
            border.width: 2; border.color: page.kit.ink

            Row {
                id: statusRow
                x: 12; y: 8; width: parent.width - 24
                spacing: 10
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: page.communityLoading ? "\ue895" : "\ue7ba"
                    font.family: page.kit.iconFont.family; font.pixelSize: 14
                    color: page.communityLoading ? page.kit.accent : page.kit.orange
                }
                Text {
                    width: parent.width - 24 - (retryOfflineBtn.visible ? retryOfflineBtn.implicitWidth + 10 : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    wrapMode: Text.WordWrap
                    text: page.communityLoading
                        ? "Fetching contributors and stars from GitHub..."
                        : (page.communityError || "Offline — cached community data will refresh when online.")
                    font: page.kit.smallFont; color: page.kit.secondary
                }
                Raised {
                    id: retryOfflineBtn
                    visible: !page.communityLoading && page.communityOffline
                    anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; height: 28
                    glyph: "\ue72c"; label: "Retry"
                    fill: page.kit.face
                    onClicked: page.fetchCommunity(true)
                }
            }
        }

        // Contributors list (avatars + contribution counts)
        Column {
            objectName: "about-contributors-section"
            width: parent.width
            spacing: 8

            Item {
                width: parent.width
                height: Math.max(contribHeading.implicitHeight, contribMeta.implicitHeight)

                Row {
                    id: contribHeading
                    spacing: 8
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "CONTRIBUTORS"
                        font.family: page.kit.strongFont.family; font.pixelSize: 11; font.weight: Font.Black; font.letterSpacing: 0.8
                        color: page.kit.secondary
                    }
                    Tag {
                        visible: page.contributors.length > 0
                        look: page.kit; fill: page.kit.sky
                        label: String(page.contributors.length)
                    }
                }

                Text {
                    id: contribMeta
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    visible: page.cacheAgeLabel() !== ""
                    text: page.cacheAgeLabel() + (page.communityCached ? " · cached" : "")
                    font: page.kit.smallFont; color: page.kit.tertiary
                }
            }

            Flow {
                visible: page.contributors.length > 0
                width: parent.width
                spacing: 8

                Repeater {
                    model: page.contributors
                    delegate: Rectangle {
                        id: contribChip
                        required property var modelData
                        required property int index
                        objectName: "about-contributor-" + index
                        width: contribInner.implicitWidth + 18
                        height: 46
                        radius: 10
                        color: contribMouse.containsMouse || contribChip.activeFocus ? page.kit.highlight : page.kit.inset
                        border.width: 2
                        border.color: contribChip.activeFocus ? page.kit.accent : page.kit.ink
                        activeFocusOnTab: true
                        Accessible.role: Accessible.Button
                        Accessible.name: "@" + (modelData.login || "") + ", " + (modelData.contributions || 0) + " contributions"

                        function openProfile() {
                            const url = contribChip.modelData.url || ("https://github.com/" + contribChip.modelData.login)
                            if (url) Qt.openUrlExternally(url)
                        }
                        Keys.onReturnPressed: openProfile()
                        Keys.onSpacePressed: openProfile()

                        Row {
                            id: contribInner
                            anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                            spacing: 9

                            Rectangle {
                                width: 30; height: 30; radius: 7
                                anchors.verticalCenter: parent.verticalCenter
                                color: page.kit.sky
                                border.width: 2; border.color: page.kit.ink
                                clip: true

                                Text {
                                    anchors.centerIn: parent
                                    text: page.initialsFor(contribChip.modelData.login)
                                    font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                                    color: page.kit.onFill
                                }
                                Image {
                                    id: contribAvatar
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    source: contribChip.modelData.avatarUrl || ""
                                    asynchronous: true
                                    cache: true
                                    fillMode: Image.PreserveAspectCrop
                                    visible: status === Image.Ready
                                }
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Text {
                                    text: "@" + (contribChip.modelData.login || "")
                                    font: page.kit.strongFont; color: page.kit.text
                                }
                                Text {
                                    readonly property int n: Number(contribChip.modelData.contributions || 0)
                                    text: n + (n === 1 ? " contribution" : " contributions")
                                    font.family: "Cascadia Mono"; font.pixelSize: 10
                                    color: page.kit.secondary
                                }
                            }
                        }

                        MouseArea {
                            id: contribMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: contribChip.openProfile()
                        }
                    }
                }
            }

            Text {
                visible: page.contributors.length === 0 && !page.communityLoading
                width: parent.width; wrapMode: Text.WordWrap
                text: page.communityOffline
                    ? "Contributor list will appear once connected (cached automatically for offline use)."
                    : "No contributors loaded yet."
                font: page.kit.smallFont; color: page.kit.secondary
            }
        }

        // Stargazers section
        Column {
            objectName: "about-stargazers-section"
            width: parent.width
            spacing: 8

            Item {
                width: parent.width
                height: Math.max(starHeading.implicitHeight, viewAllStarsBtn.implicitHeight)

                Row {
                    id: starHeading
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "STARGAZERS"
                        font.family: page.kit.strongFont.family; font.pixelSize: 11; font.weight: Font.Black; font.letterSpacing: 0.8
                        color: page.kit.secondary
                    }
                    Tag {
                        look: page.kit; fill: page.kit.yellow
                        label: "★ " + page.starCount
                    }
                }

                Raised {
                    id: viewAllStarsBtn
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    look: page.kit; height: 26
                    glyph: "\ue8a7"; label: "View on GitHub"
                    fill: page.kit.face
                    onClicked: Qt.openUrlExternally(page.repoUrl + "/stargazers")
                }
            }

            Flow {
                visible: page.stargazers.length > 0
                width: parent.width
                spacing: 6

                Repeater {
                    model: page.stargazers
                    delegate: Rectangle {
                        id: starChip
                        required property var modelData
                        required property int index
                        objectName: "about-stargazer-" + index
                        width: starInner.implicitWidth + 14
                        height: 32
                        radius: 8
                        color: starMouse.containsMouse || starChip.activeFocus ? page.kit.highlight : page.kit.inset
                        border.width: 2
                        border.color: starChip.activeFocus ? page.kit.accent : page.kit.ink
                        activeFocusOnTab: true
                        Accessible.role: Accessible.Button
                        Accessible.name: "Stargazer @" + (modelData.login || "")

                        function openProfile() {
                            const url = starChip.modelData.url || ("https://github.com/" + starChip.modelData.login)
                            if (url) Qt.openUrlExternally(url)
                        }
                        Keys.onReturnPressed: openProfile()
                        Keys.onSpacePressed: openProfile()

                        Row {
                            id: starInner
                            anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                            spacing: 6

                            Rectangle {
                                width: 20; height: 20; radius: 5
                                anchors.verticalCenter: parent.verticalCenter
                                color: page.kit.yellow
                                border.width: 1; border.color: page.kit.ink
                                clip: true

                                Text {
                                    anchors.centerIn: parent
                                    text: page.initialsFor(starChip.modelData.login)
                                    font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                    color: page.kit.onFill
                                }
                                Image {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    source: starChip.modelData.avatarUrl || ""
                                    asynchronous: true
                                    cache: true
                                    fillMode: Image.PreserveAspectCrop
                                    visible: status === Image.Ready
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "@" + (starChip.modelData.login || "")
                                font: page.kit.smallFont; color: page.kit.text
                            }
                        }

                        MouseArea {
                            id: starMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: starChip.openProfile()
                        }
                    }
                }

                Raised {
                    visible: page.starCount > page.stargazers.length
                    look: page.kit; height: 32
                    glyph: "\ue8a7"
                    label: "+" + (page.starCount - page.stargazers.length) + " more"
                    fill: page.kit.yellow
                    onClicked: Qt.openUrlExternally(page.repoUrl + "/stargazers")
                }
            }

            Rectangle {
                objectName: "about-stargazers-auth-note"
                visible: page.stargazers.length === 0 && page.stargazersAuthRequired && page.starCount > 0
                width: parent.width
                height: authNoteRow.implicitHeight + 16
                radius: 9
                color: page.kit.inset
                border.width: 2; border.color: page.kit.ink

                Row {
                    id: authNoteRow
                    x: 12; y: 8; width: parent.width - 24
                    spacing: 10
                    Text {
                        width: Math.max(120, parent.width - connectGhBtn.implicitWidth - 10)
                        anchors.verticalCenter: parent.verticalCenter
                        wrapMode: Text.WordWrap
                        text: "GitHub requires authentication to list individual stargazer accounts. Connect GitHub in Settings to show their avatars here, or view all " + page.starCount + " on GitHub."
                        font: page.kit.smallFont; color: page.kit.secondary
                    }
                    Raised {
                        id: connectGhBtn
                        anchors.verticalCenter: parent.verticalCenter
                        look: page.kit; height: 28
                        glyph: "\ue77b"; label: "Connect GitHub"
                        fill: page.kit.green
                        onClicked: page.win.page = 25
                    }
                }
            }

            Text {
                visible: page.stargazers.length === 0 && !(page.stargazersAuthRequired && page.starCount > 0) && !page.communityLoading
                width: parent.width; wrapMode: Text.WordWrap
                text: page.communityOffline
                    ? "Stargazers will load once you're back online."
                    : "Be the first to star Yasbrutalist on GitHub!"
                font: page.kit.smallFont; color: page.kit.secondary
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
