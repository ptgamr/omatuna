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

const aHarmonic = context.openStringCandidate(220, -1, -1)
assert.equal(aHarmonic.valid, true)
assert.equal(aHarmonic.index, 1)
assert.ok(Math.abs(aHarmonic.frequency - 110) < 0.01)

const dHarmonic = context.openStringCandidate(294, -1, -1)
assert.equal(dHarmonic.index, 2)
assert.ok(Math.abs(dHarmonic.frequency - 147) < 0.01)

const gHarmonic = context.openStringCandidate(392, -1, -1)
assert.equal(gHarmonic.index, 3)
assert.ok(Math.abs(gHarmonic.frequency - 196) < 0.01)

assert.equal(context.openStringCandidate(164.8, -1, -1).valid, false)
const heldHighE = context.openStringCandidate(164.8, 5, -1)
assert.equal(heldHighE.index, 5)
assert.ok(Math.abs(heldHighE.frequency - 329.6) < 0.01)
assert.equal(context.openStringCandidate(82.4, -1, -1).index, 0)
assert.equal(context.openStringCandidate(82.4, 5, -1).index, 5)

// Tracking is expressed in milliseconds, so these feed a frame interval and
// assert on elapsed time. `feed` returns how long the run took.
const FRAME = 40
function feed(tracker, frequency, ms, forced) {
  const frames = Math.round(ms / FRAME)
  for (let i = 0; i < frames; i++)
    tracker = context.trackOpenString(
      tracker, frequency, forced === undefined ? -1 : forced, FRAME)
  return tracker
}

let tracker = context.newPitchTracker()
tracker = context.trackOpenString(tracker, 220.2, -1, FRAME)
assert.equal(tracker.frequency, 0, "one frame is not enough to acquire")
tracker = feed(tracker, 219.9, 120)
assert.equal(tracker.stableIndex, 1, "acquires within the acquire window")
assert.ok(Math.abs(tracker.frequency - 109.95) < 0.01)

// A note that has decayed away is held briefly, then released.
let decaying = feed(tracker, 0, 400)
assert.equal(decaying.stableIndex, 1, "holds through a short dropout")
decaying = feed(decaying, 0, 400)
assert.equal(decaying.stableIndex, -1, "releases once the hold expires")
assert.equal(decaying.frequency, 0)

// The same behaviour must hold at a different frame rate. At 4x the interval
// the hold is reached in a quarter of the frames but the same wall time.
let slow = context.newPitchTracker()
for (let i = 0; i < 4; i++) slow = context.trackOpenString(slow, 110, -1, 160)
assert.equal(slow.stableIndex, 1, "acquire threshold is rate-independent")
for (let i = 0; i < 2; i++) slow = context.trackOpenString(slow, 0, -1, 160)
assert.equal(slow.stableIndex, 1, "320ms of silence is still inside the hold")
for (let i = 0; i < 3; i++) slow = context.trackOpenString(slow, 0, -1, 160)
assert.equal(slow.stableIndex, -1, "800ms of silence releases at any rate")

let highETracker = context.newPitchTracker()
highETracker = context.trackOpenString(highETracker, 164.5, -1, FRAME)
assert.equal(highETracker.frequency, 0)
highETracker = feed(highETracker, 329.2, 120)
assert.equal(highETracker.stableIndex, 5)
highETracker = context.trackOpenString(highETracker, 164.5, -1, FRAME)
assert.equal(highETracker.stableIndex, 5)
assert.ok(Math.abs(highETracker.frequency - 329) < 0.01)
highETracker = context.trackOpenString(highETracker, 82.25, -1, FRAME)
assert.equal(highETracker.stableIndex, 5)
assert.ok(Math.abs(highETracker.frequency - 329) < 0.01)

// Pitch that keeps sliding never settles into a pending candidate.
let unstableSpeech = context.newPitchTracker()
for (const value of [236, 242, 252, 262, 273])
  unstableSpeech = context.trackOpenString(unstableSpeech, value, -1, FRAME)
assert.equal(unstableSpeech.frequency, 0)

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
assert.equal(parsed.intervalMs, 0, "a line without an interval reports unknown")
assert.equal(
  context.parseCaptureLine('{"state":"ready","interval":0.0427}').intervalMs,
  42.7)
assert.equal(
  context.parseCaptureLine('{"state":"ready","interval":9}').intervalMs,
  0, "an implausible interval is rejected rather than trusted")
assert.equal(context.parseCaptureLine("not json"), null)
assert.equal(context.parseCaptureLine('{"state":"listening","frequency":9999}'), null)
assert.equal(context.parseCaptureLine("x".repeat(2049)), null)

console.log("model tests passed")
