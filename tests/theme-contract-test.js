const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")

const root = path.join(__dirname, "..")
const read = file => fs.readFileSync(path.join(root, file), "utf8")

const panel = read("Panel.qml")
const gauge = read("components/PitchGauge.qml")
const target = read("components/StringButton.qml")
const headstock = read("components/Headstock.qml")

assert.match(target, /^Button \{/m)
assert.match(target, /radius: Style\.cornerRadius/)
assert.match(panel, /ToggleSwitch \{/)
assert.match(panel, /BorderSurface \{/)
assert.match(panel, /radius: Style\.cornerRadius/)
assert.match(gauge, /radius: Style\.cornerRadius/)
assert.match(headstock, /assets\/guitar-headstock\.png/)

const productionQml = [panel, gauge, target, headstock, read("BarWidget.qml")].join("\n")
assert.doesNotMatch(productionQml, /#18d6ad/i)
assert.doesNotMatch(panel, /text: "oma"|text: "tuna"/)

console.log("theme contract tests passed")
