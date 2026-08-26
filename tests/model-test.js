const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

const source = fs.readFileSync(path.join(__dirname, "..", "Model.js"), "utf8")
const context = { console, JSON, Math, Number, String, Array, Infinity, isFinite }
vm.createContext(context)
vm.runInContext(source, context)

assert.equal(context.standardStrings().length, 6)
assert.deepEqual(Array.from(context.standardStrings(), value => value.note), ["E", "A", "D", "G", "B", "E"])
assert.equal(context.nearestStringIndex(82.4069), 0)
assert.equal(context.nearestStringIndex(329.6276), 5)
assert.equal(context.nearestStringIndex(0), -1)

const exact = context.measurement(110, 0, true)
assert.equal(exact.index, 1)
assert.equal(exact.note, "A")
assert.equal(exact.inTune, true)
assert.ok(Math.abs(exact.cents) < 0.01)

const flat = context.measurement(106, 1, false)
assert.equal(flat.index, 1)
assert.equal(flat.direction, "up")
assert.equal(context.statusText(flat, true, ""), "Tune up")

const sharp = context.measurement(114, 1, false)
assert.equal(sharp.direction, "down")
assert.equal(context.statusText(sharp, true, ""), "Tune down")

assert.equal(context.measurement(0, 2, true).hasSignal, false)
assert.equal(context.statusText(null, true, ""), "Play any string")
assert.equal(context.statusText(null, false, ""), "Tuner paused")

const parsed = context.parseCaptureLine('{"state":"listening","frequency":110,"level":0.2,"clarity":0.9}')
assert.equal(parsed.frequency, 110)
assert.equal(parsed.state, "listening")
assert.equal(context.parseCaptureLine("not json"), null)
assert.equal(context.parseCaptureLine('{"state":"listening","frequency":9999}'), null)
assert.equal(context.parseCaptureLine("x".repeat(2049)), null)

console.log("model tests passed")
