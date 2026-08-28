// Pure tuner-domain helpers. Keep this file free of QML-only syntax so the
// same rules can be exercised by the small Node test suite.

var STRINGS = [
  { index: 0, note: "E", octave: 2, label: "Low E", frequency: 82.4069 },
  { index: 1, note: "A", octave: 2, label: "A", frequency: 110.0000 },
  { index: 2, note: "D", octave: 3, label: "D", frequency: 146.8324 },
  { index: 3, note: "G", octave: 3, label: "G", frequency: 195.9977 },
  { index: 4, note: "B", octave: 3, label: "B", frequency: 246.9417 },
  { index: 5, note: "E", octave: 4, label: "High E", frequency: 329.6276 }
]

var TRACK_MAX_CENTS = 120
var TRACK_PENDING_CENTS = 35

// Tracking thresholds are durations, not frame counts: the capture helper's
// frame rate is a tuning knob, and frame-counted thresholds silently change
// meaning whenever it moves. Every caller passes the frame interval it is
// actually receiving, so these read the same at any rate.
// Two consistent 42.7ms frames are enough to show the first reading. Switching
// an already-tracked string remains deliberately slower below.
var TRACK_ACQUIRE_MS = 80
var TRACK_SWITCH_MS = 200
var TRACK_HOLD_MS = 600
// Bluetooth speech processing occasionally suppresses one or two analysis
// hops inside an otherwise steady pluck. Preserve an unconfirmed candidate
// briefly across those gaps, but still require two agreeing pitch frames.
var TRACK_PENDING_HOLD_MS = 180
var DEFAULT_FRAME_MS = 1000 * 2048 / 48000

// Calibrated from the live AirPods capture: the room floor sat around 0.0002
// RMS and a normal classical-guitar pluck peaked around 0.006. Mapping that
// tiny raw range here makes the UI acknowledge the sound immediately.
var INPUT_LEVEL_FLOOR = 0.0004
var INPUT_LEVEL_FULL = 0.006

// Smoothing is adaptive rather than a fixed average. A fixed filter has to
// choose between a steady needle and a responsive one; this one is heavy
// while the pitch holds still — which is exactly when you are hunting for the
// last few cents — and opens up to pass a real move through untouched.
var SMOOTH_TIME_MS = 160
var SMOOTH_SNAP_CENTS = 45

// A single frame inside the in-tune band is not a result — plucking through
// the target trips it. A reading has to stay there before the tuner commits,
// and once it has, it is released on a wider band so it cannot chatter.
var IN_TUNE_CENTS = 5
var NEAR_TUNE_CENTS = 25
var LOCK_RELEASE_CENTS = 9
var LOCK_HOLD_MS = 700

function standardStrings() {
  return STRINGS.map(function(value) {
    return {
      index: value.index,
      note: value.note,
      octave: value.octave,
      label: value.label,
      frequency: value.frequency
    }
  })
}

function clamp(value, low, high) {
  return Math.max(low, Math.min(high, value))
}

function defaultFrameMs() {
  return DEFAULT_FRAME_MS
}

function frameInterval(frameMs) {
  var interval = Number(frameMs)
  if (!isFinite(interval) || interval <= 0) return DEFAULT_FRAME_MS
  return clamp(interval, 1, 500)
}

function normalizedStringIndex(value, fallback) {
  var parsed = Math.round(Number(value))
  if (!isFinite(parsed) || parsed < 0 || parsed >= STRINGS.length)
    return fallback === undefined ? 0 : normalizedStringIndex(fallback, 0)
  return parsed
}

function centsBetween(frequency, targetFrequency) {
  var frequencyValue = Number(frequency)
  var targetValue = Number(targetFrequency)
  if (!isFinite(frequencyValue) || !isFinite(targetValue)
      || frequencyValue <= 0 || targetValue <= 0) return 0
  return 1200 * Math.log(frequencyValue / targetValue) / Math.log(2)
}

function nearestStringIndex(frequency) {
  var value = Number(frequency)
  if (!isFinite(value) || value <= 0) return -1

  var bestIndex = 0
  var bestDistance = Infinity
  for (var i = 0; i < STRINGS.length; i++) {
    var distance = Math.abs(centsBetween(value, STRINGS[i].frequency))
    if (distance < bestDistance) {
      bestDistance = distance
      bestIndex = i
    }
  }
  return bestIndex
}

function newPitchTracker() {
  return {
    stableIndex: -1,
    frequency: 0,
    pendingIndex: -1,
    pendingFrequency: 0,
    pendingMs: 0,
    pendingMissedMs: 0,
    missedMs: 0
  }
}

function missedPitchTracker(state, frameMs) {
  var interval = frameInterval(frameMs)
  var stableIndex = Number(state.stableIndex)
  var pendingIndex = Number(state.pendingIndex)

  if (stableIndex < 0 && pendingIndex >= 0) {
    var pendingMissed = Number(state.pendingMissedMs || 0) + interval
    if (pendingMissed < TRACK_PENDING_HOLD_MS) {
      return {
        stableIndex: -1,
        frequency: 0,
        pendingIndex: pendingIndex,
        pendingFrequency: Number(state.pendingFrequency || 0),
        pendingMs: Number(state.pendingMs || 0),
        pendingMissedMs: pendingMissed,
        missedMs: 0
      }
    }
    return newPitchTracker()
  }

  var missed = Number(state.missedMs || 0) + interval
  if (missed < TRACK_HOLD_MS) {
    return {
      stableIndex: stableIndex,
      frequency: Number(state.frequency || 0),
      pendingIndex: -1,
      pendingFrequency: 0,
      pendingMs: 0,
      pendingMissedMs: 0,
      missedMs: missed
    }
  }
  return newPitchTracker()
}

function openStringCandidate(frequency, previousIndex, forcedIndex) {
  var value = Number(frequency)
  if (!isFinite(value) || value <= 0) return { valid: false }

  var forced = Number(forcedIndex)
  var hasForced = isFinite(forced) && forced >= 0 && forced < STRINGS.length
  var previous = Number(previousIndex)
  var candidates = []

  for (var index = 0; index < STRINGS.length; index++) {
    if (hasForced && index !== Math.round(forced)) continue
    for (var shift = -2; shift <= 2; shift++) {
      var normalized = value * Math.pow(2, shift)
      var distance = Math.abs(centsBetween(normalized, STRINGS[index].frequency))
      if (distance <= TRACK_MAX_CENTS) {
        candidates.push({
          index: index,
          frequency: normalized,
          distance: distance,
          shift: shift
        })
      }
    }
  }

  if (candidates.length === 0) return { valid: false }
  candidates.sort(function(left, right) {
    if (Math.abs(left.distance - right.distance) > 0.001)
      return left.distance - right.distance
    return Math.abs(left.shift) - Math.abs(right.shift)
  })

  if (!hasForced && isFinite(previous) && previous >= 0) {
    for (var candidateIndex = 0; candidateIndex < candidates.length; candidateIndex++) {
      var previousCandidate = candidates[candidateIndex]
      if (previousCandidate.index === Math.round(previous)
          && previousCandidate.distance <= candidates[0].distance + 12) {
        return {
          valid: true,
          index: previousCandidate.index,
          frequency: previousCandidate.frequency,
          distance: previousCandidate.distance
        }
      }
    }
  }

  var best = candidates[0]
  if (!hasForced && candidates.length > 1) {
    var runnerUp = candidates[1]
    if (runnerUp.index !== best.index
        && Math.abs(runnerUp.distance - best.distance) <= 3
        && Math.abs(runnerUp.shift) === Math.abs(best.shift)) {
      return { valid: false, ambiguous: true }
    }
  }

  return {
    valid: true,
    index: best.index,
    frequency: best.frequency,
    distance: best.distance
  }
}

function trackOpenString(state, frequency, forcedIndex, frameMs) {
  var current = state && typeof state === "object" ? state : newPitchTracker()
  var interval = frameInterval(frameMs)
  var forced = Number(forcedIndex)
  var hasForced = isFinite(forced) && forced >= 0 && forced < STRINGS.length
  var stableIndex = Number(current.stableIndex)

  // A manual selection should discard a different *stable* string. While the
  // tracker is still empty, resetting here would erase its pending candidate
  // on every frame and make manual-mode acquisition impossible.
  if (hasForced && stableIndex >= 0 && stableIndex !== Math.round(forced)) {
    current = newPitchTracker()
    stableIndex = -1
  }

  var candidate = openStringCandidate(
    frequency,
    hasForced ? Math.round(forced) : stableIndex,
    hasForced ? Math.round(forced) : -1)
  if (!candidate.valid) return missedPitchTracker(current, interval)

  if (candidate.index === stableIndex && stableIndex >= 0) {
    return {
      stableIndex: stableIndex,
      frequency: candidate.frequency,
      pendingIndex: -1,
      pendingFrequency: 0,
      pendingMs: 0,
      pendingMissedMs: 0,
      missedMs: 0
    }
  }

  var pendingIndex = Number(current.pendingIndex)
  var pendingFrequency = Number(current.pendingFrequency || 0)
  var pendingMs = Number(current.pendingMs || 0)
  var continuesPending = candidate.index === pendingIndex
    && pendingFrequency > 0
    && Math.abs(centsBetween(candidate.frequency, pendingFrequency))
       <= TRACK_PENDING_CENTS

  if (continuesPending) {
    pendingMs += interval
  } else {
    pendingIndex = candidate.index
    pendingFrequency = candidate.frequency
    pendingMs = interval
  }

  var requiredMs = stableIndex >= 0 ? TRACK_SWITCH_MS : TRACK_ACQUIRE_MS
  if (pendingMs >= requiredMs) {
    return {
      stableIndex: candidate.index,
      frequency: candidate.frequency,
      pendingIndex: -1,
      pendingFrequency: 0,
      pendingMs: 0,
      pendingMissedMs: 0,
      missedMs: 0
    }
  }

  return {
    stableIndex: stableIndex,
    frequency: Number(current.frequency || 0),
    pendingIndex: pendingIndex,
    pendingFrequency: pendingFrequency,
    pendingMs: pendingMs,
    pendingMissedMs: 0,
    missedMs: 0
  }
}

function inputActivity(level) {
  var value = Number(level)
  if (!isFinite(value) || value <= INPUT_LEVEL_FLOOR) return 0
  var normalized = clamp(
    (value - INPUT_LEVEL_FLOOR) / (INPUT_LEVEL_FULL - INPUT_LEVEL_FLOOR), 0, 1)
  // Low-level acoustic input benefits from a perceptual curve; a square root
  // keeps a quiet pluck visible without moving the measured noise floor.
  return Math.sqrt(normalized)
}

function newPitchSmoother() {
  return { frequency: 0 }
}

function smoothingAlpha(deltaCents, frameMs) {
  var interval = frameInterval(frameMs)
  // Frame-rate corrected, so SMOOTH_TIME_MS is a real time constant.
  var steady = 1 - Math.exp(-interval / SMOOTH_TIME_MS)
  var magnitude = clamp(Math.abs(Number(deltaCents) || 0) / SMOOTH_SNAP_CENTS, 0, 1)
  return clamp(steady + (1 - steady) * magnitude * magnitude, 0, 1)
}

function smoothFrequency(state, frequency, frameMs) {
  var current = state && typeof state === "object" ? state : newPitchSmoother()
  var value = Number(frequency)
  if (!isFinite(value) || value <= 0) return newPitchSmoother()

  var previous = Number(current.frequency || 0)
  if (!isFinite(previous) || previous <= 0) return { frequency: value }

  var delta = centsBetween(value, previous)
  var alpha = smoothingAlpha(delta, frameMs)
  // Interpolate in the log domain so one alpha means the same musical step
  // on the low E as it does on the high E.
  return { frequency: previous * Math.pow(2, (delta * alpha) / 1200) }
}

function measurement(frequency, selectedIndex, autoMode) {
  var value = Number(frequency)
  if (!isFinite(value) || value <= 0) {
    return {
      hasSignal: false,
      index: normalizedStringIndex(selectedIndex, 0),
      note: "–",
      octave: 0,
      label: "",
      frequency: 0,
      targetFrequency: 0,
      cents: 0,
      gaugeCents: 0,
      closeness: 0,
      inTune: false,
      direction: "waiting"
    }
  }

  var index = autoMode ? nearestStringIndex(value)
                       : normalizedStringIndex(selectedIndex, 0)
  var target = STRINGS[index]
  var cents = centsBetween(value, target.frequency)
  var absoluteCents = Math.abs(cents)
  return {
    hasSignal: true,
    index: index,
    note: target.note,
    octave: target.octave,
    label: target.label,
    frequency: value,
    targetFrequency: target.frequency,
    cents: cents,
    gaugeCents: clamp(cents, -50, 50),
    // 0 well away from the target, 1 on it. Lets the gauge show convergence
    // continuously instead of only announcing the result at the end.
    closeness: 1 - clamp(absoluteCents / NEAR_TUNE_CENTS, 0, 1),
    inTune: absoluteCents <= IN_TUNE_CENTS,
    direction: absoluteCents <= IN_TUNE_CENTS
      ? "in-tune" : (cents < 0 ? "up" : "down")
  }
}

function newTuneLock() {
  return { index: -1, heldMs: 0, progress: 0, locked: false }
}

function trackTuneLock(state, result, frameMs) {
  var current = state && typeof state === "object" ? state : newTuneLock()
  if (!result || !result.hasSignal) return newTuneLock()

  var index = Number(result.index)
  var locked = current.locked === true && Number(current.index) === index
  if (Number(current.index) !== index) locked = false

  var band = locked ? LOCK_RELEASE_CENTS : IN_TUNE_CENTS
  if (Math.abs(Number(result.cents) || 0) > band) return newTuneLock()

  var held = (Number(current.index) === index ? Number(current.heldMs || 0) : 0)
    + frameInterval(frameMs)
  return {
    index: index,
    heldMs: held,
    progress: clamp(held / LOCK_HOLD_MS, 0, 1),
    locked: held >= LOCK_HOLD_MS
  }
}

// --- session progress -------------------------------------------------------
// Which strings have been confirmed this session. Tuning a guitar is a loop
// over six strings, not six unrelated readings, so the panel tracks where you
// are in that loop and moves you along it.

function newTuningProgress() {
  return { tuned: [false, false, false, false, false, false] }
}

function withTuned(progress, index, value) {
  var source = (progress && progress.tuned && progress.tuned.length === STRINGS.length)
    ? progress.tuned : newTuningProgress().tuned
  var target = Math.round(Number(index))
  if (!isFinite(target) || target < 0 || target >= STRINGS.length)
    return { tuned: source.slice() }

  var tuned = source.slice()
  tuned[target] = value === true
  return { tuned: tuned }
}

function markTuned(progress, index) {
  return withTuned(progress, index, true)
}

function clearTuned(progress, index) {
  return withTuned(progress, index, false)
}

function isTuned(progress, index) {
  var target = Math.round(Number(index))
  if (!progress || !progress.tuned || !isFinite(target)) return false
  return progress.tuned[target] === true
}

function tunedCount(progress) {
  if (!progress || !progress.tuned) return 0
  var total = 0
  for (var i = 0; i < progress.tuned.length; i++)
    if (progress.tuned[i] === true) total += 1
  return total
}

function allTuned(progress) {
  return tunedCount(progress) === STRINGS.length
}

// Walks forward from the string just finished, wrapping, so the panel hands
// you the next thing to do rather than sitting on a completed string.
function nextUntunedIndex(progress, fromIndex) {
  var start = Math.round(Number(fromIndex))
  if (!isFinite(start) || start < 0 || start >= STRINGS.length) start = -1
  for (var step = 1; step <= STRINGS.length; step++) {
    var candidate = (start + step + STRINGS.length) % STRINGS.length
    if (!isTuned(progress, candidate)) return candidate
  }
  return -1
}

function statusText(result, listening, errorText) {
  var error = String(errorText || "").trim()
  if (error !== "") return error
  if (!listening) return "Tuner paused"
  if (!result || !result.hasSignal) return "Play any string"
  if (result.inTune) return result.note + " is in tune"
  return result.direction === "up" ? "Tune up" : "Tune down"
}

function parseCaptureLine(line) {
  var raw = String(line || "")
  if (raw.length === 0 || raw.length > 2048) return null

  var payload
  try { payload = JSON.parse(raw) } catch (error) { return null }
  if (!payload || typeof payload !== "object") return null

  var state = String(payload.state || "")
  if (["ready", "listening", "error"].indexOf(state) === -1) return null
  var frequency = Number(payload.frequency || 0)
  var level = Number(payload.level || 0)
  var clarity = Number(payload.clarity || 0)
  if (!isFinite(frequency) || frequency < 0 || frequency > 2000) return null
  if (!isFinite(level) || level < 0 || level > 1) return null
  if (!isFinite(clarity) || clarity < 0 || clarity > 1) return null

  // The helper reports its frame interval in seconds; everything downstream
  // reasons in milliseconds. Zero means "unknown", and callers fall back to
  // DEFAULT_FRAME_MS.
  var interval = Number(payload.interval || 0)
  var intervalMs = (isFinite(interval) && interval > 0 && interval <= 0.5)
    ? interval * 1000 : 0

  return {
    state: state,
    frequency: frequency,
    level: level,
    clarity: clarity,
    intervalMs: intervalMs,
    message: String(payload.message || "").slice(0, 240)
  }
}
