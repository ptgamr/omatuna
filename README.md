# OmaTuna

OmaTuna is a live six-string guitar tuner for the Omarchy Quattro bar. Its
portrait panel borrows the visual rhythm of dedicated mobile tuner apps while
remaining a native, keyboard-friendly Quickshell widget.

![OmaTuna visual preview](docs/omatuna-preview.png)

The panel includes:

- automatic standard-tuning string detection (`E2 A2 D3 G3 B3 E4`)
- manual string selection from the six headstock buttons
- a live ±50-cent pitch-history trace that tracks at 23 readings a second,
  preserving the last 2.6 seconds so you can see whether the string is
  actually converging instead of chasing a single jumping number
- an urgent-to-accent trail, direction pill, centred note rail, and a current
  reading marker that changes into a check when the hold is confirmed
- hold-to-confirm tuning: a reading has to stay inside 5 cents for 700ms
  before it counts, so plucking through the target does not read as success
- per-string progress with auto-advance to the next unfinished string
- linked string and tuning-peg highlights, with completed strings retained as
  accent outlines throughout the pass
- a polished transparent headstock asset with realistic wood and hardware
- a friendly no-microphone/retry state
- persistent auto/manual mode and selected string

Audio is captured only while the panel is open. The bundled Python helper uses
`pw-record` and the Python standard library; it does not send audio anywhere,
write recordings, or require a network connection.

## Install from this checkout

```bash
mkdir -p ~/.config/omarchy/plugins/io.github.ptgamr.omatuna
rsync -a \
  --exclude=.git \
  --exclude=__pycache__ \
  --exclude=.pytest_cache \
  /home/ptgamr/Work/omatua/ \
  ~/.config/omarchy/plugins/io.github.ptgamr.omatuna/
omarchy plugin enable io.github.ptgamr.omatuna right
```

The shell watches plugin files and normally reloads them automatically. If the
widget is not visible after installation, run:

```bash
omarchy restart shell
```

## Use

- Click the `♪` bar widget to open or close the tuner.
- Play any string in **AUTO** mode.
- Click a string button, press `1`–`6`, or use the arrow keys for manual mode.
- Hold a string inside the in-tune band until the bar under the needle fills;
  the peg is then marked `✓` and, in manual mode, the tuner moves to the next
  unfinished string.
- Press `A` or `Enter` to toggle auto mode.
- Press `C` to start the pass over, `R` to retry microphone capture, and `Esc`
  to close. Progress resets each time the panel is opened.

The panel can also be controlled over Omarchy shell IPC:

```bash
omarchy-shell io.github.ptgamr.omatuna open
omarchy-shell io.github.ptgamr.omatuna close
omarchy-shell io.github.ptgamr.omatuna toggle
```

## Validate

```bash
omarchy plugin validate .
for file in BarWidget.qml Panel.qml components/*.qml; do
  /usr/lib/qt6/bin/qmllint -I /usr/share/omarchy/shell "$file"
done
python3 -m unittest discover -s tests -p 'test_*.py'
node tests/model-test.js
node tests/theme-contract-test.js
```
