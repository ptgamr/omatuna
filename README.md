# OmaTuna

OmaTuna is a live six-string guitar tuner for the Omarchy Quattro bar. Its
portrait panel borrows the visual rhythm of dedicated mobile tuner apps while
remaining a native, keyboard-friendly Quickshell widget.

![OmaTuna visual preview](docs/omatuna-preview.png)

The panel includes:

- automatic standard-tuning string detection (`E2 A2 D3 G3 B3 E4`)
- manual string selection from the six headstock buttons
- an animated ±50-cent pitch gauge with flat/sharp guidance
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
- Press `A` or `Enter` to toggle auto mode.
- Press `R` to retry microphone capture and `Esc` to close.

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
