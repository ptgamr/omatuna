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
var TRACK_ACQUIRE_FRAMES = 2
var TRACK_SWITCH_FRAMES = 3
var TRACK_HOLD_FRAMES = 4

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
    pendingFrames: 0,
    missedFrames: 0
  }
}

function missedPitchTracker(state) {
  var missed = Number(state.missedFrames || 0) + 1
  if (missed < TRACK_HOLD_FRAMES) {
    return {
      stableIndex: Number(state.stableIndex),
      frequency: Number(state.frequency || 0),
      pendingIndex: -1,
      pendingFrequency: 0,
      pendingFrames: 0,
      missedFrames: missed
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

function trackOpenString(state, frequency, forcedIndex) {
  var current = state && typeof state === "object" ? state : newPitchTracker()
  var forced = Number(forcedIndex)
  var hasForced = isFinite(forced) && forced >= 0 && forced < STRINGS.length
  var stableIndex = Number(current.stableIndex)

  if (hasForced && stableIndex !== Math.round(forced)) {
    current = newPitchTracker()
    stableIndex = -1
  }

  var candidate = openStringCandidate(
    frequency,
    hasForced ? Math.round(forced) : stableIndex,
    hasForced ? Math.round(forced) : -1)
  if (!candidate.valid) return missedPitchTracker(current)

  if (candidate.index === stableIndex && stableIndex >= 0) {
    return {
      stableIndex: stableIndex,
      frequency: candidate.frequency,
      pendingIndex: -1,
      pendingFrequency: 0,
      pendingFrames: 0,
      missedFrames: 0
    }
  }

  var pendingIndex = Number(current.pendingIndex)
  var pendingFrequency = Number(current.pendingFrequency || 0)
  var pendingFrames = Number(current.pendingFrames || 0)
  var continuesPending = candidate.index === pendingIndex
    && pendingFrequency > 0
    && Math.abs(centsBetween(candidate.frequency, pendingFrequency))
       <= TRACK_PENDING_CENTS

  if (continuesPending) {
    pendingFrames += 1
  } else {
    pendingIndex = candidate.index
    pendingFrequency = candidate.frequency
    pendingFrames = 1
  }

  var requiredFrames = stableIndex >= 0 ? TRACK_SWITCH_FRAMES : TRACK_ACQUIRE_FRAMES
  if (pendingFrames >= requiredFrames) {
    return {
      stableIndex: candidate.index,
      frequency: candidate.frequency,
      pendingIndex: -1,
      pendingFrequency: 0,
      pendingFrames: 0,
      missedFrames: 0
    }
  }

  return {
    stableIndex: stableIndex,
    frequency: Number(current.frequency || 0),
    pendingIndex: pendingIndex,
    pendingFrequency: pendingFrequency,
    pendingFrames: pendingFrames,
    missedFrames: 0
  }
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
    inTune: absoluteCents <= 3,
    direction: absoluteCents <= 3 ? "in-tune" : (cents < 0 ? "up" : "down")
  }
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

  return {
    state: state,
    frequency: frequency,
    level: level,
    clarity: clarity,
    message: String(payload.message || "").slice(0, 240)
  }
}
