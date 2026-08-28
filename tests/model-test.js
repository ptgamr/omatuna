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
tracker = feed(tracker, 219.9, 40)
assert.equal(tracker.stableIndex, 1, "acquires within the acquire window")
assert.ok(Math.abs(tracker.frequency - 109.95) < 0.01)

// Manual mode must be able to build a pending candidate. Resetting an empty
// tracker merely because the selected string is forced used to make this
// impossible: every frame became a new first frame.
let manualA = context.newPitchTracker()
manualA = context.trackOpenString(manualA, 110.1, 1, FRAME)
assert.equal(manualA.stableIndex, -1)
manualA = context.trackOpenString(manualA, 109.9, 1, FRAME)
assert.equal(manualA.stableIndex, 1, "manual selection acquires normally")

// A headset may suppress a couple of hops inside a pluck. Keep the pending
// pitch through a short gap, while still requiring a second agreeing frame.
let sparseA = context.newPitchTracker()
sparseA = context.trackOpenString(sparseA, 110.1, -1, FRAME)
sparseA = context.trackOpenString(sparseA, 0, -1, FRAME)
sparseA = context.trackOpenString(sparseA, 0, -1, FRAME)
assert.equal(sparseA.pendingIndex, 1)
assert.equal(sparseA.frequency, 0, "a gap alone never promotes a candidate")
sparseA = context.trackOpenString(sparseA, 109.9, -1, FRAME)
assert.equal(sparseA.stableIndex, 1, "agreeing frames bridge a short dropout")

let expiredA = context.newPitchTracker()
expiredA = context.trackOpenString(expiredA, 110, -1, FRAME)
expiredA = feed(expiredA, 0, 200)
assert.equal(expiredA.pendingIndex, -1, "a stale pending pitch expires")
expiredA = context.trackOpenString(expiredA, 110, -1, FRAME)
assert.equal(expiredA.stableIndex, -1, "expiry still requires two new frames")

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

// --- adaptive smoothing -----------------------------------------------------

function centsOff(frequency, reference) {
  return Math.abs(context.centsBetween(frequency, reference))
}

// Jitter around a held pitch is what makes the last few cents hard to find,
// so it has to be attenuated hard.
let jitter = { frequency: 110 }
let worstDeviation = 0
for (let i = 0; i < 40; i++) {
  const noisy = 110 * Math.pow(2, (i % 2 ? 4 : -4) / 1200)
  jitter = context.smoothFrequency(jitter, noisy, FRAME)
  if (i > 10) worstDeviation = Math.max(worstDeviation, centsOff(jitter.frequency, 110))
}
assert.ok(worstDeviation < 1, `+-4c jitter should settle under 1c, got ${worstDeviation}`)

// A real move must not pay for that smoothing: past the snap threshold the
// filter gets out of the way entirely.
const target = 110 * Math.pow(2, 100 / 1200)
const snapped = context.smoothFrequency({ frequency: 110 }, target, FRAME)
assert.ok(centsOff(snapped.frequency, target) < 0.01,
  "a 100c move should snap within one frame")

// Settling time is wall time, not frame count.
for (const interval of [21, 42.67, 85]) {
  const goal = 110 * Math.pow(2, 20 / 1200)
  let state = { frequency: 110 }
  let frames = 0
  while (centsOff(state.frequency, goal) > 1 && frames < 500) {
    state = context.smoothFrequency(state, goal, interval)
    frames++
  }
  const elapsed = frames * interval
  assert.ok(elapsed > 250 && elapsed < 700,
    `20c move should settle in ~0.4s at ${interval}ms frames, took ${elapsed}ms`)
}

// Smoothing happens in the log domain, so an equal musical step advances by
// an equal musical amount on any string.
const lowStep = context.smoothFrequency({ frequency: 82.4069 },
  82.4069 * Math.pow(2, 20 / 1200), FRAME)
const highStep = context.smoothFrequency({ frequency: 329.6276 },
  329.6276 * Math.pow(2, 20 / 1200), FRAME)
assert.ok(Math.abs(context.centsBetween(lowStep.frequency, 82.4069)
  - context.centsBetween(highStep.frequency, 329.6276)) < 0.01,
  "an equal cents move should smooth equally across the range")

// Losing the signal clears the filter rather than dragging a stale value in.
assert.equal(context.smoothFrequency({ frequency: 110 }, 0, FRAME).frequency, 0)
assert.equal(context.smoothFrequency(null, 110, FRAME).frequency, 110,
  "the first reading is adopted outright")

assert.equal(context.inputActivity(0.0002), 0, "measured room floor stays quiet")
assert.ok(context.inputActivity(0.001) > 0.3, "a quiet pluck is visibly acknowledged")
assert.equal(context.inputActivity(0.006), 1)
assert.equal(context.inputActivity(1), 1)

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

// --- hold-to-confirm lock ---------------------------------------------------

function holdFor(lock, cents, ms, index) {
  const frames = Math.round(ms / FRAME)
  for (let i = 0; i < frames; i++)
    lock = context.trackTuneLock(lock, {
      hasSignal: true, index: index === undefined ? 1 : index, cents: cents
    }, FRAME)
  return lock
}

// Passing through the target on the way past must not read as a result.
let lock = holdFor(context.newTuneLock(), 1, 200)
assert.equal(lock.locked, false, "a brief pass through the band is not a lock")
assert.ok(lock.progress > 0 && lock.progress < 1, "the wait is reported as progress")

lock = holdFor(lock, 1, 600)
assert.equal(lock.locked, true, "holding inside the band locks")
assert.equal(lock.progress, 1)

// Once locked, small drift must not make the display chatter, but a real
// move away releases it.
lock = holdFor(lock, 7, 200)
assert.equal(lock.locked, true, "drift inside the release band holds the lock")
lock = holdFor(lock, 14, FRAME)
assert.equal(lock.locked, false, "moving out of the release band releases it")
assert.equal(lock.progress, 0)

// A hold on one string does not carry over to the next.
let carried = holdFor(context.newTuneLock(), 1, 800, 1)
assert.equal(carried.locked, true)
carried = context.trackTuneLock(carried, { hasSignal: true, index: 2, cents: 1 }, FRAME)
assert.equal(carried.locked, false, "a new string restarts the hold")
assert.equal(carried.index, 2)

// Losing the signal clears it.
assert.equal(
  context.trackTuneLock(carried, { hasSignal: false }, FRAME).locked, false)

// The hold is wall time, so it survives a change of frame rate.
let slowLock = context.newTuneLock()
for (let i = 0; i < 4; i++)
  slowLock = context.trackTuneLock(slowLock, { hasSignal: true, index: 0, cents: 0 }, 200)
assert.equal(slowLock.locked, true, "800ms of hold locks at any frame rate")

// Closeness rises continuously as the reading converges.
assert.equal(context.measurement(110, 1, false).closeness, 1)
const approaching = [20, 12, 6, 2].map(
  c => context.measurement(110 * Math.pow(2, c / 1200), 1, false).closeness)
for (let i = 1; i < approaching.length; i++)
  assert.ok(approaching[i] > approaching[i - 1], "closeness rises on approach")
assert.equal(context.measurement(110 * Math.pow(2, 40 / 1200), 1, false).closeness, 0)
assert.equal(context.measurement(0, 1, false).closeness, 0)

// The in-tune band is the one the lock enters on.
assert.equal(context.measurement(110 * Math.pow(2, 4 / 1200), 1, false).inTune, true)
assert.equal(context.measurement(110 * Math.pow(2, 6 / 1200), 1, false).inTune, false)

// --- session progress -------------------------------------------------------

let progress = context.newTuningProgress()
assert.equal(context.tunedCount(progress), 0)
assert.equal(context.allTuned(progress), false)
assert.equal(context.nextUntunedIndex(progress, -1), 0)

progress = context.markTuned(progress, 0)
assert.equal(context.isTuned(progress, 0), true)
assert.equal(context.tunedCount(progress), 1)
// Hands over the next string rather than sitting on the finished one.
assert.equal(context.nextUntunedIndex(progress, 0), 1)

// Progress is immutable, so a stale copy cannot leak back into the panel.
const before = context.newTuningProgress()
context.markTuned(before, 3)
assert.equal(context.isTuned(before, 3), false)

// Skipping around still finds work, wrapping past the end.
progress = context.markTuned(progress, 1)
progress = context.markTuned(progress, 2)
progress = context.markTuned(progress, 4)
progress = context.markTuned(progress, 5)
assert.equal(context.nextUntunedIndex(progress, 5), 3, "wraps to find the gap")
assert.equal(context.tunedCount(progress), 5)
assert.equal(context.allTuned(progress), false)

progress = context.markTuned(progress, 3)
assert.equal(context.allTuned(progress), true)
assert.equal(context.nextUntunedIndex(progress, 0), -1, "nothing left to hand over")

progress = context.clearTuned(progress, 2)
assert.equal(context.tunedCount(progress), 5)
assert.equal(context.nextUntunedIndex(progress, 0), 2)

// Out-of-range indices are ignored rather than corrupting the set.
assert.equal(context.tunedCount(context.markTuned(progress, 9)), 5)
assert.equal(context.isTuned(progress, -1), false)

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
