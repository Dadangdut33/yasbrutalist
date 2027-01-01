// Compare stable GitHub release tags. Ignore prereleases and unexpected tags.
function compare(tag, current) {
    const pattern = /^v?(0|[1-9]\d*)\.(0|[1-9]\d*)(?:\.(0|[1-9]\d*))?$/
    const remote = pattern.exec(tag)
    const local = pattern.exec(current)
    if (!remote || !local) return null
    for (let i = 1; i <= 3; ++i) {
        const diff = Number(remote[i] ?? 0) - Number(local[i] ?? 0)
        if (diff !== 0) return Math.sign(diff)
    }
    return 0
}
