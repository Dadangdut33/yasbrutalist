pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import "../.."
import "../../Model.js" as Model

// A single small, local JPEG per display slot. Grab just the wallpaper item
// after the transition, never the desktop, application windows or icons.
Image {
    id: preview
    required property int displayIndex
    required property size displaySize
    required property string displayName
    required property string fitMode
    required property string currentPath
    required property Item wallpaper
    required property bool settled
    required property bool cacheEnabled
    readonly property ShellData store: ShellData {}
    readonly property string stem: "wallpaper-preview-" + displayIndex
    readonly property string imageFile: store.file(stem + ".jpg")
    readonly property string metadata: store.file(stem + ".json")

    anchors.fill: parent
    fillMode: Image.Stretch
    cache: false
    z: -1

    function key(path) {
        return JSON.stringify([displayName, path, fitMode, displaySize.width, displaySize.height])
    }

    function restore(path) {
        if (!cacheEnabled || !path || currentPath) return
        try {
            if (FileStore.read(metadata) === key(path) && FileStore.exists(imageFile))
                source = Model.photoUrl(imageFile)
        } catch (_) { source = "" }
    }

    function capture() {
        if (!cacheEnabled || !settled || !currentPath || !width || !height) return
        const token = key(currentPath)
        const scale = Math.min(1, 640 / Math.max(width, height))
        const size = Qt.size(Math.max(1, Math.round(width * scale)), Math.max(1, Math.round(height * scale)))
        wallpaper.grabToImage(result => {
            if (!preview || !preview.cacheEnabled || !preview.settled || token !== preview.key(preview.currentPath)) return
            try {
                // Invalidate the old key first so an interrupted write cannot
                // show another wallpaper or display's thumbnail on restart.
                if (FileStore.write(preview.metadata, "") && result.saveToFile(preview.imageFile))
                    FileStore.write(preview.metadata, token)
            } catch (_) { /* The original image is always the fallback. */ }
        }, size)
    }

    onCurrentPathChanged: if (currentPath) source = ""
    onCacheEnabledChanged: {
        if (!cacheEnabled) {
            source = ""
            if (FileStore.exists(metadata)) FileStore.write(metadata, "")
            if (FileStore.exists(imageFile)) FileStore.write(imageFile, "")
        }
    }

    Timer {
        interval: 600
        running: preview.cacheEnabled && preview.settled && !!preview.currentPath
        onTriggered: preview.capture()
    }
}
