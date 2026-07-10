# Audio Input Guard for macOS

Keep your preferred microphone selected when AirPods or another audio device connects.

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Checks](https://github.com/daniel-p-green/macos-audio-input-guard/actions/workflows/check.yml/badge.svg)](https://github.com/daniel-p-green/macos-audio-input-guard/actions/workflows/check.yml)
[![macOS](https://img.shields.io/badge/macOS-native-black.svg)](#requirements)

## Why this exists

I use AirPods for listening and a RØDE PodMic USB for speaking. Every time the AirPods connected, macOS could switch the system microphone to the AirPods too. Calls suddenly sounded worse until I changed the input back by hand.

Audio Input Guard fixes that small, recurring annoyance. If your preferred microphone is connected, it remains the macOS default input. If it is unplugged, the guard leaves your other inputs alone.

There is no menu bar app, audio capture, analytics, or network access. It is a small native background process built with Apple's Core Audio framework.

## Install

### Requirements

- macOS
- Apple's Command Line Tools (`xcode-select --install` if needed)

Clone the repo and ask the installer to show your connected input devices:

```bash
git clone https://github.com/daniel-p-green/macos-audio-input-guard.git
cd macos-audio-input-guard
./install.sh
```

Then rerun the installer with the exact microphone name in quotes:

```bash
./install.sh "RØDE PodMic USB"
```

That builds the guard locally, starts it immediately, and configures it to start whenever you log in.

## Check it

Open **System Settings → Sound → Input**. Connect your AirPods or choose another system input. If the preferred microphone is connected, it should switch back within about a second.

You can also check from Terminal:

```bash
"$HOME/Library/Application Support/AudioInputGuard/audio-input-guard" \
  --device "RØDE PodMic USB" \
  --status
```

Logs are stored in:

```text
~/Library/Logs/AudioInputGuard/output.log
~/Library/Logs/AudioInputGuard/error.log
```

## Change the preferred microphone

Run the installer again with a different connected input name:

```bash
./install.sh "Studio Display Microphone"
```

## Uninstall

From the cloned repo:

```bash
./uninstall.sh
```

## What it changes

The installer adds only:

- a compiled executable under `~/Library/Application Support/AudioInputGuard/`
- a user LaunchAgent under `~/Library/LaunchAgents/`
- plain-text logs under `~/Library/Logs/AudioInputGuard/`

It does not need administrator access and does not read or record microphone audio. It only watches macOS audio-device and default-input changes.

## Known limitation

This controls the macOS system default. An app explicitly configured to use a different microphone can ignore the system default; choose your preferred microphone inside that app as well.

## Verification

The original RØDE PodMic/AirPods setup was tested on macOS by deliberately changing the default input to AirPods and confirming that the guard restored the PodMic. The repository check compiles with warnings treated as errors and exercises the command-line interface:

```bash
./scripts/check.sh
```

## Contributing

Issues and focused pull requests are welcome. Please run `./scripts/check.sh` before opening a pull request.

## License

MIT. See [LICENSE](LICENSE).
