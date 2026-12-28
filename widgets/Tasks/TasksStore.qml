pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Common

// Shared to-do checklist store across all bars, persisted as JSON via FileStore.
QtObject {
    id: store

    readonly property DataFolder dataFolder: DataFolder {}
    readonly property string path: dataFolder.file("tasks.json")

    property var tasks: []
    readonly property int openCount: tasks.filter(t => !t.done).length
    readonly property int doneCount: tasks.filter(t => !!t.done).length
    readonly property int count: tasks.length

    function _sort(list) {
        const open = list.filter(t => !t.done).sort((a, b) => (b.priority ?? 0) - (a.priority ?? 0) || (b.created ?? 0) - (a.created ?? 0))
        const done = list.filter(t => !!t.done).sort((a, b) => (b.completedAt ?? b.created ?? 0) - (a.completedAt ?? a.created ?? 0))
        return open.concat(done)
    }

    function save() {
        FileStore.write(path, JSON.stringify({ version: 1, tasks: tasks }, null, 2))
    }

    function add(text, priority, due) {
        const clean = (text ?? "").trim()
        if (!clean) return ""
        const now = Date.now()
        const uid = now.toString(36) + Math.random().toString(36).slice(2, 7)
        const item = { uid: uid, text: clean, done: false, priority: priority ?? 0, due: due ?? "", created: now }
        tasks = _sort([item].concat(tasks))
        save()
        return uid
    }

    function toggleDone(uid) {
        const now = Date.now()
        tasks = _sort(tasks.map(t => t.uid === uid
            ? Object.assign({}, t, { done: !t.done, completedAt: !t.done ? now : 0 }) : t))
        save()
    }

    function cyclePriority(uid) {
        tasks = _sort(tasks.map(t => t.uid === uid
            ? Object.assign({}, t, { priority: ((t.priority ?? 0) + 1) % 3 }) : t))
        save()
    }

    function cycleDue(uid) {
        const order = ["", "Today", "Tomorrow"]
        tasks = _sort(tasks.map(t => {
            if (t.uid !== uid) return t
            const next = order[(order.indexOf(t.due ?? "") + 1) % order.length]
            return Object.assign({}, t, { due: next })
        }))
        save()
    }

    function remove(uid) {
        tasks = tasks.filter(t => t.uid !== uid)
        save()
    }

    function clearDone() {
        tasks = tasks.filter(t => !t.done)
        save()
    }

    function load() {
        try {
            const raw = FileStore.read(path)
            if (!raw) return
            const parsed = JSON.parse(raw)
            if (Array.isArray(parsed.tasks)) tasks = _sort(parsed.tasks)
        } catch (_) {}
    }

    Component.onCompleted: load()
}
