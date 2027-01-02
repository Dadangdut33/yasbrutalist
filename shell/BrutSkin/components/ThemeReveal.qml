pragma ComponentBehavior: Bound
import QtQuick
import ".."

// One temporary, input-transparent snapshot per visible surface. Animate the old image only.
// The underlying controls already have their final colors.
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
    property string effect: "sweep"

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
            // Keep the previous reveal intact while a rapid second switch captures it.
            if (revision >= 0 && overlay.pending)
                overlay.effect = Skin.effectFor(overlay.Window.window?.screen?.name ?? "")
            overlay.snapshot = revision < 0 ? null : overlay.pending
            overlay.pending = null
        }
        function onRevealChanged() {
            if (Skin.reveal === 1) overlay.snapshot = null
        }
    }

    Loader {
        anchors.fill: parent
        active: overlay.visible
        sourceComponent: ThemeTransitionFrame {
            imageSource: overlay.snapshot?.url ?? ""
            effect: overlay.effect
            progress: Skin.reveal
            vertical: overlay.vertical
        }
    }
}
