// Qt can expose a QVariantList as an array-like object without Array methods.
function toList(value) {
    if (Array.isArray(value)) return value
    return typeof value?.length === "number" ? Array.from(value) : []
}

// Qt 6.11 added byte input and deprecated the string overload. The older
// overload already converts a QString to UTF-8, so pass it the original text.
function supportsByteInput() {
    try { return String(Qt.btoa([195, 169])) === "w6k=" }
    catch (_) { return false }
}

const byteInput = supportsByteInput()

function toBase64Utf8(text) {
    if (!byteInput) return Qt.btoa(text)
    const binary = unescape(encodeURIComponent(text))
    const bytes = new Uint8Array(binary.length)
    for (let i = 0; i < binary.length; ++i) bytes[i] = binary.charCodeAt(i)
    return String(Qt.btoa(bytes.buffer))
}
