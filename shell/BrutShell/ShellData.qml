import QtQml
import Yasb

// Resolves shell-owned data files under %LOCALAPPDATA%\YASB\data\<config-id>\<scope>.
// YASB's DataFolder restricts callers to widgets/, themes/, or layouts/, so shell/
// resolves the exact same data path via FileStore.resolve() to preserve existing user data.
QtObject {
    id: root
    property string scope: "BrutShell"

    readonly property string configId: {
        try {
            const raw = FileStore.read(Qt.resolvedUrl("../../manifest.json"))
            if (raw) {
                const id = String(JSON.parse(raw).id || "").trim()
                if (/^[a-z0-9-]+\.[a-z][a-z0-9]*$/i.test(id)) return id
            }
        } catch (_) {}
        return "dadangdut33.yasbrutalist"
    }

    function file(name: string): string {
        const clean = String(name || "").trim()
        if (!clean || clean.includes("..") || clean.includes(":")) return ""
        const template = "%LOCALAPPDATA%\\YASB\\data\\" + configId + "\\" + scope + "\\" + clean
        const resolved = FileStore.resolve(template)
        return (resolved && resolved !== template) ? resolved : clean
    }
}
