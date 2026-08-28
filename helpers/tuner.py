#!/usr/bin/env python3
"""Small dependency-free PipeWire guitar-pitch listener for OmaTuna."""

from __future__ import annotations

import argparse
import array
import json
import math
import shutil
import signal
import statistics
import subprocess
import sys
from collections import deque
from typing import BinaryIO, Sequence


DEFAULT_RATE = 48_000
DEFAULT_WINDOW = 4_096
DEFAULT_HOP = 2_048
MIN_FREQUENCY = 65.0
MAX_FREQUENCY = 420.0
# The live classical-guitar capture on the target machine peaked around
# 0.0056 RMS while the median room floor was 0.0002. The old 0.006 gate could
# therefore reject an entire normal pluck before YIN ever saw it. Clarity is
# still the second gate, so this lower level admits quiet strings without
# treating broadband room noise as pitch.
SILENCE_RMS = 0.001
YIN_THRESHOLD = 0.16
# Bluetooth headset microphones are speech-processed and produced guitar
# frames around 0.28-0.60 in the live capture. Broadband room noise measured
# about 0.17; the consumer still requires two consistent, open-string-range
# frames before presenting a new note.
MIN_CLARITY = 0.25

# Just wide enough to drop a single octave-flipped estimate. Steadying the
# reading is the consumer's job: a median long enough to be smooth is also
# long enough to be laggy, and it cannot tell a jitter from a real move.
MEDIAN_WINDOW = 3

_stopping = False
_recorder: subprocess.Popen[bytes] | None = None


def emit(state: str, *, frequency: float = 0.0, level: float = 0.0,
         clarity: float = 0.0, message: str = "", interval: float = 0.0) -> None:
    payload = {
        "state": state,
        "frequency": round(max(0.0, frequency), 3),
        "level": round(max(0.0, min(1.0, level)), 4),
        "clarity": round(max(0.0, min(1.0, clarity)), 4),
    }
    if interval > 0:
        payload["interval"] = round(interval, 4)
    if message:
        payload["message"] = message[:240]
    print(json.dumps(payload, separators=(",", ":")), flush=True)


def pcm16_samples(data: bytes) -> list[float]:
    usable = len(data) - len(data) % 2
    values = array.array("h")
    values.frombytes(data[:usable])
    if sys.byteorder != "little":
        values.byteswap()
    return [sample / 32768.0 for sample in values]


def signal_level(samples: Sequence[float]) -> float:
    if not samples:
        return 0.0
    return math.sqrt(sum(value * value for value in samples) / len(samples))


def decimate(samples: Sequence[float], factor: int = 4) -> list[float]:
    """Average groups while downsampling to suppress high-frequency aliases."""
    usable = len(samples) - len(samples) % factor
    return [sum(samples[index:index + factor]) / factor
            for index in range(0, usable, factor)]


def detect_pitch(samples: Sequence[float], sample_rate: int = DEFAULT_RATE,
                 min_frequency: float = MIN_FREQUENCY,
                 max_frequency: float = MAX_FREQUENCY,
                 min_clarity: float = MIN_CLARITY) -> tuple[float, float]:
    """Return (frequency, clarity) using a compact YIN-style estimator."""
    if len(samples) < 1_024:
        return 0.0, 0.0

    mean = sum(samples) / len(samples)
    centered = [value - mean for value in samples]
    if signal_level(centered) < SILENCE_RMS:
        return 0.0, 0.0

    factor = 4
    values = decimate(centered, factor)
    rate = sample_rate / factor
    min_tau = max(2, int(rate / max_frequency))
    max_tau = min(len(values) // 2, int(rate / min_frequency) + 1)
    if max_tau <= min_tau:
        return 0.0, 0.0

    differences = [0.0] * (max_tau + 1)
    for tau in range(1, max_tau + 1):
        total = 0.0
        limit = len(values) - tau
        for index in range(limit):
            delta = values[index] - values[index + tau]
            total += delta * delta
        differences[tau] = total

    cumulative = [1.0] * (max_tau + 1)
    running = 0.0
    for tau in range(1, max_tau + 1):
        running += differences[tau]
        cumulative[tau] = (differences[tau] * tau / running) if running else 1.0

    tau = min_tau
    while tau <= max_tau:
        if cumulative[tau] < YIN_THRESHOLD:
            while tau + 1 <= max_tau and cumulative[tau + 1] < cumulative[tau]:
                tau += 1
            break
        tau += 1

    if tau > max_tau:
        tau = min(range(min_tau, max_tau + 1), key=cumulative.__getitem__)

    clarity = 1.0 - cumulative[tau]
    if clarity < min_clarity:
        return 0.0, max(0.0, clarity)

    refined_tau = float(tau)
    if min_tau < tau < max_tau:
        left = cumulative[tau - 1]
        middle = cumulative[tau]
        right = cumulative[tau + 1]
        denominator = left - 2.0 * middle + right
        if abs(denominator) > 1e-12:
            refined_tau += 0.5 * (left - right) / denominator

    frequency = rate / refined_tau if refined_tau > 0 else 0.0
    if not min_frequency <= frequency <= max_frequency:
        return 0.0, clarity
    return frequency, clarity


def read_exact(stream: BinaryIO, size: int) -> bytes:
    chunks: list[bytes] = []
    remaining = size
    while remaining > 0 and not _stopping:
        chunk = stream.read(remaining)
        if not chunk:
            break
        chunks.append(chunk)
        remaining -= len(chunk)
    return b"".join(chunks)


def capture_command(rate: int) -> list[str]:
    return [
        "pw-record",
        "--raw",
        "--rate", str(rate),
        "--channels", "1",
        "--format", "s16",
        "--latency", "50ms",
        "-",
    ]


def stop_handler(_signum: int, _frame: object) -> None:
    global _stopping
    _stopping = True
    if _recorder and _recorder.poll() is None:
        _recorder.terminate()


def listen(rate: int = DEFAULT_RATE, window_samples: int = DEFAULT_WINDOW,
           hop_samples: int = DEFAULT_HOP) -> int:
    """Stream a pitch reading every `hop_samples`, analysing a sliding window.

    Analysing overlapping windows decouples the update rate from the amount of
    audio each estimate needs, so the gauge can move at a rate a player reads
    as continuous instead of stepping once per capture block.
    """
    global _recorder, _stopping
    _stopping = False
    if not shutil.which("pw-record"):
        emit("error", message="PipeWire recorder (pw-record) is not installed")
        return 2

    signal.signal(signal.SIGTERM, stop_handler)
    signal.signal(signal.SIGINT, stop_handler)
    recent: deque[float] = deque(maxlen=MEDIAN_WINDOW)

    try:
        _recorder = subprocess.Popen(
            capture_command(rate),
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        )
    except OSError as error:
        emit("error", message=f"Could not start microphone capture: {error}")
        return 2

    assert _recorder.stdout is not None
    emit("ready", interval=hop_samples / rate)
    window: list[float] = []
    try:
        while not _stopping:
            data = read_exact(_recorder.stdout, hop_samples * 2)
            if len(data) < hop_samples * 2:
                break
            window.extend(pcm16_samples(data))
            if len(window) > window_samples:
                del window[:len(window) - window_samples]
            if len(window) < window_samples:
                continue
            # Meter the newest hop so the level bar tracks playing dynamics
            # rather than lagging across the whole analysis window.
            level = signal_level(window[-hop_samples:])
            frequency, clarity = detect_pitch(window, rate)
            if frequency > 0:
                if recent:
                    median = statistics.median(recent)
                    cents = abs(1200.0 * math.log2(frequency / median))
                    if cents > 120:
                        recent.clear()
                recent.append(frequency)
                frequency = statistics.median(recent)
            else:
                recent.clear()
            emit("listening", frequency=frequency, level=level, clarity=clarity)
    finally:
        if _recorder.poll() is None:
            _recorder.terminate()
        try:
            _recorder.wait(timeout=1)
        except subprocess.TimeoutExpired:
            _recorder.kill()
            _recorder.wait(timeout=1)

    if _stopping:
        return 0

    stderr = ""
    if _recorder.stderr is not None:
        stderr = _recorder.stderr.read(2048).decode("utf-8", "replace").strip()
    message = stderr.splitlines()[-1] if stderr else "Microphone capture stopped"
    if "no target node available" in message.lower():
        message = "No microphone source is available"
    emit("error", message=message)
    return _recorder.returncode or 1


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="OmaTuna pitch listener")
    subparsers = parser.add_subparsers(dest="command", required=True)
    listen_parser = subparsers.add_parser("listen", help="stream JSON pitch readings")
    listen_parser.add_argument("--rate", type=int, default=DEFAULT_RATE)
    listen_parser.add_argument("--window-samples", type=int, default=DEFAULT_WINDOW)
    listen_parser.add_argument("--hop-samples", type=int, default=DEFAULT_HOP)
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    if args.command == "listen":
        rate = max(8_000, min(96_000, args.rate))
        window = max(2_048, min(16_384, args.window_samples))
        hop = max(256, min(window, args.hop_samples))
        return listen(rate, window, hop)
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
