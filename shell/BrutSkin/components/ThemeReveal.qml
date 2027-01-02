pragma ComponentBehavior: Bound
import QtQuick
import ".."

// One temporary, input-transparent snapshot per visible surface. Animate only
// the clipping edge. The underlying controls already have their final colors.
Item {
    id: overlay
    objectName: "theme-reveal"
    anchors.fill: parent
    enabled: false
    z: 1000000
    visible: snapshot !== null && Skin.reveal < 1
    property bool vertical: false
    property var snapshot: null
    property var pending: null

    Connections {
        target: Skin
        function onCaptureTheme(revision) {
            const surface = overlay.parent
            const win = overlay.Window.window
            overlay.pending = null
            if (!win?.visible || win.visibility === Window.Minimized || !surface?.visible
                    || surface.width < 1 || surface.height < 1) return
            const started = surface.grabToImage(result => {
                if (revision !== Skin._revision || !Skin._waiting) return
                if (result?.url) overlay.pending = result
                Skin.frameReady(revision)
            })
            if (started) Skin._waiting++
        }
        function onShowTheme(revision) {
            overlay.snapshot = revision < 0 ? null : overlay.pending
            overlay.pending = null
        }
        function onRevealChanged() {
            if (Skin.reveal === 1) overlay.snapshot = null
        }
    }

    Item {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: overlay.vertical ? overlay.width : Math.round(overlay.width * (1 - Skin.reveal))
        height: overlay.vertical ? Math.round(overlay.height * (1 - Skin.reveal)) : overlay.height
        clip: true
        Image {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: overlay.width
            height: overlay.height
            source: overlay.snapshot?.url ?? ""
            cache: false
        }
    }
}
