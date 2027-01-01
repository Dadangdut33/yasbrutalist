// Run the same QML JavaScript libraries in Node for tests and release packaging.
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")
const modules = new Map()

function load(filename) {
    if (modules.has(filename)) return modules.get(filename)
    const imports = {}
    const source = fs.readFileSync(filename, "utf8")
        .replace(/^\.pragma library$/m, "")
        .replace(/^\.import "(.+)" as (\w+)$/gm, (_, file, name) => {
            imports[name] = load(path.resolve(path.dirname(filename), file))
            return ""
        })
    // Use one JS realm so equality checks work across feature boundaries.
    const names = Array.from(source.matchAll(/^(?:var|function) (\w+)/gm), m => m[1])
    const run = vm.compileFunction(source + "\nreturn {" + names.join(",") + "}", Object.keys(imports), {filename})
    const api = run(...Object.values(imports))
    modules.set(filename, api)
    return api
}

module.exports = load(path.resolve(__dirname, "../Model.js"))
