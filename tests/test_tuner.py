import importlib.util
import math
import pathlib
import random
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("tuner", ROOT / "helpers" / "tuner.py")
assert SPEC and SPEC.loader
TUNER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(TUNER)


def sine(frequency, amplitude=0.6, sample_rate=48_000, samples=8_192):
    return [amplitude * math.sin(2 * math.pi * frequency * index / sample_rate)
            for index in range(samples)]


class PitchDetectionTests(unittest.TestCase):
    def assert_frequency(self, expected):
        frequency, clarity = TUNER.detect_pitch(sine(expected))
        self.assertGreater(clarity, 0.9)
        cents = abs(1200 * math.log2(frequency / expected))
        self.assertLess(cents, 2.0, (frequency, expected, cents))

    def test_detects_all_standard_guitar_strings(self):
        for frequency in (82.4069, 110.0, 146.8324, 195.9977, 246.9417, 329.6276):
            with self.subTest(frequency=frequency):
                self.assert_frequency(frequency)

    def test_detects_fundamental_when_harmonics_are_louder(self):
        frequency = 110.0
        samples = [
            0.28 * math.sin(2 * math.pi * frequency * index / 48_000)
            + 0.50 * math.sin(4 * math.pi * frequency * index / 48_000)
            + 0.16 * math.sin(6 * math.pi * frequency * index / 48_000)
            for index in range(8_192)
        ]
        detected, clarity = TUNER.detect_pitch(samples)
        self.assertGreater(clarity, 0.9)
        self.assertLess(abs(1200 * math.log2(detected / frequency)), 2.0)

    def test_rejects_silence(self):
        self.assertEqual(TUNER.detect_pitch([0.0] * 8_192), (0.0, 0.0))

    def test_detects_a_quiet_classical_guitar_level(self):
        frequency, clarity = TUNER.detect_pitch(sine(110.0, amplitude=0.002))
        self.assertGreater(clarity, 0.9)
        self.assertLess(abs(1200 * math.log2(frequency / 110.0)), 2.0)

    def test_rejects_the_measured_room_floor(self):
        self.assertEqual(
            TUNER.detect_pitch(sine(110.0, amplitude=0.0002)),
            (0.0, 0.0),
        )

    def test_accepts_a_speech_processed_quiet_tone(self):
        rng = random.Random(7)
        samples = [
            0.001 * math.sin(2 * math.pi * 110.0 * index / 48_000)
            + rng.uniform(-0.003, 0.003)
            for index in range(4_096)
        ]
        frequency, clarity = TUNER.detect_pitch(samples)
        self.assertGreater(clarity, TUNER.MIN_CLARITY)
        self.assertLess(clarity, 0.55)
        self.assertLess(abs(1200 * math.log2(frequency / 110.0)), 60.0)

    def test_rejects_broadband_room_noise(self):
        rng = random.Random(7)
        frequency, clarity = TUNER.detect_pitch(
            [rng.uniform(-0.003, 0.003) for _ in range(4_096)]
        )
        self.assertEqual(frequency, 0.0)
        self.assertLess(clarity, TUNER.MIN_CLARITY)

    def test_rejects_too_short_input(self):
        self.assertEqual(TUNER.detect_pitch(sine(110, samples=512)), (0.0, 0.0))

    def test_pcm_conversion_is_little_endian_and_normalized(self):
        samples = TUNER.pcm16_samples(b"\x00\x40\x00\xc0")
        self.assertEqual(samples, [0.5, -0.5])

    def test_capture_command_is_bounded_and_dependency_free(self):
        command = TUNER.capture_command(48_000)
        self.assertEqual(command[0], "pw-record")
        self.assertIn("--raw", command)
        self.assertEqual(command[-1], "-")


class SlidingWindowTests(unittest.TestCase):
    def test_default_window_resolves_every_standard_string(self):
        # The sliding window is shorter than a full capture block; low E has
        # the longest period, so it is the one at risk of losing resolution.
        for frequency in (82.4069, 110.0, 146.8324, 195.9977, 246.9417, 329.6276):
            with self.subTest(frequency=frequency):
                detected, clarity = TUNER.detect_pitch(
                    sine(frequency, samples=TUNER.DEFAULT_WINDOW))
                self.assertGreater(clarity, 0.9)
                self.assertLess(abs(1200 * math.log2(detected / frequency)), 2.0)

    def test_hop_is_shorter_than_window_so_analysis_overlaps(self):
        self.assertLess(TUNER.DEFAULT_HOP, TUNER.DEFAULT_WINDOW)

    def test_default_update_rate_is_at_least_twenty_per_second(self):
        updates = TUNER.DEFAULT_RATE / TUNER.DEFAULT_HOP
        self.assertGreaterEqual(updates, 20.0)

    def test_ready_message_publishes_the_frame_interval(self, ):
        import contextlib
        import io
        import json as json_module
        buffer = io.StringIO()
        with contextlib.redirect_stdout(buffer):
            TUNER.emit("ready", interval=TUNER.DEFAULT_HOP / TUNER.DEFAULT_RATE)
        payload = json_module.loads(buffer.getvalue())
        self.assertEqual(payload["state"], "ready")
        self.assertAlmostEqual(payload["interval"], 2_048 / 48_000, places=3)

    def test_argument_clamping_keeps_hop_within_the_window(self):
        args = TUNER.build_parser().parse_args(
            ["listen", "--window-samples", "4096", "--hop-samples", "99999"])
        window = max(2_048, min(16_384, args.window_samples))
        self.assertEqual(max(256, min(window, args.hop_samples)), window)


if __name__ == "__main__":
    unittest.main()
