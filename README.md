# MIDIKeys

[![Donate](https://img.shields.io/badge/Donate-PayPal-green.svg)](https://www.paypal.com/donate?business=6QXS8MBPKBTTN&item_name=MIDIKeys+app.&currency_code=USD)

A macOS menubar app that maps **MIDI events** from any controller to macOS system
actions — volume, media keys, keyboard shortcuts, app launch, and more.

![MIDIKeys](img/banner.png)

## What it does

MIDIKeys sits in your menubar and listens to every connected MIDI device.
You define mappings: a MIDI trigger (note, CC, program change) on one side
and a macOS action on the other.  Hit a pad → play/pause.  Turn a knob →
adjust volume.  Press a key → fire a keyboard shortcut.  No drivers, no
background daemons — just CoreMIDI and a handful of system APIs.

**Supported actions**

| Category | Actions |
|---|---|
| Audio | Volume up / down / set from CC, toggle mute |
| Media | Play/Pause, Next, Previous, Fast Forward, Rewind |
| Keyboard | Any key + modifier combination (requires Accessibility permission) |
| Apps | Launch or activate any app by bundle ID |
| Display | Brightness up / down *(experimental, internal display only)* |

**Supported MIDI triggers**

- Note On / Note Off (with optional velocity range filter)
- Control Change — absolute fader or relative endless encoder
- Program Change
- Pitch Bend

## Install

Download the latest signed and notarized DMG from
[Releases](https://github.com/ppiecuch/midikeys/releases), drag
**MIDIKeys.app** into `/Applications`, and launch it.  Gatekeeper opens
it with no warnings.

For keyboard shortcut injection, grant Accessibility permission when prompted
(System Settings → Privacy & Security → Accessibility).

## Build from source

Requirements: macOS 13+, Xcode 15+, [xcodegen](https://github.com/yonaskolb/XcodeGen)

```bash
git clone https://github.com/ppiecuch/midikeys
cd midikeys
xcodegen generate          # creates MIDIKeys.xcodeproj
./build.sh                 # Debug build → build/MIDIKeys.app
./build.sh --install       # build + install to ~/Applications/ + launch
```

### Increment build number

```bash
./build.sh +               # bump build number, then build
./build.sh + --install     # bump, build, install, launch
```

### Distributable build (Developer ID + notarization)

**One-time setup** — store Apple notarization credentials in your keychain:

```bash
xcrun notarytool store-credentials "midikeys-notary" \
    --apple-id  YOU@example.com \
    --team-id   YOUR_TEAM_ID \
    --password  APP_SPECIFIC_PASSWORD   # app-specific password from appleid.apple.com
```

Create a `.build-config` file in the project root (gitignored):

```bash
NOTARIZE_PROFILE="midikeys-notary"
TEAM_ID="XXXXXXXXXX"
BUNDLE_ID="com.yourname.MIDIKeys"
```

Then produce a notarized DMG:

```bash
./build.sh --notarize          # Release archive → sign → DMG → notarize → staple
./build.sh + --notarize        # also bumps the build number first
```

Output lands in `build/MIDIKeys-<version>-<build>.dmg`.

## Project structure

```
MIDIKeys/
├── App/            AppDelegate, entry point
├── MIDI/           CoreMIDI wrapper, hot-plug, event parsing
├── Mapping/        Data model (Trigger/Action/Transform), JSON persistence
├── Actions/        Audio, media keys, keyboard, brightness executors
├── UI/             SwiftUI views (popover, mapping editor, settings)
└── Support/        Launch-at-login, popover event coordinator
```

## Permissions

| Permission | Required for |
|---|---|
| Accessibility (TCC) | Keyboard shortcut injection via CGEvent |
| Apple Events (entitlement) | osascript fallback paths |

MIDIKeys is **not sandboxed** — IOKit brightness control and CGEvent posting
require it.  The app is distributed as a Hardened Runtime, Developer ID–signed,
notarized binary.

## Links

- Repository: <https://github.com/ppiecuch/midikeys>
- Report an issue: <https://github.com/ppiecuch/midikeys/issues>

## License

Copyright © 2025–2026 KomSoft Oprogramowanie. All rights reserved.

## Support

If you find this useful, please consider supporting development:

[![Donate](img/donate.png)](https://www.paypal.com/donate?business=6QXS8MBPKBTTN&item_name=MIDIKeys+app.&currency_code=USD)
