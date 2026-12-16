# V4 Windows receiver

This extension lives outside the Godot source tree. Keep project audio input
disabled. Only the Windows V4 private table export needs this library.

## Offline build

Run these from the repository root with Python 3.10 or newer. The first
command runs a synthetic PCM test, compiles the DLL, checks its Windows
imports and exported entry point, and writes the build manifest. The second
only compares the current sources, DLL and imports with that manifest.

```powershell
python -B distribution/showcase/receiver/build.py --build
python -B distribution/showcase/receiver/build.py
```

Use the existing clean godot-cpp checkout at `C:/ov/hose-godot-cpp`, the
release profile and library at `C:/ov/v2-hose-sdk-28`, and the Zig 0.16.0
compiler under `tmp/v2-fire-hand-20261019/zig_deps/ziglang`. The builder
pins those inputs by revision and SHA-256. Neither command loads the DLL,
launches Godot or accesses an audio device. The synthetic test only links
the standalone buffer logic. A successful build does not establish live
microphone compatibility.

## Export and use

Copy only the verified `orison_voice_input.windows.x86_64.dll` from
`C:/ov/builds/OrisonReceiver52` beside `Orison.exe`. Add
`res://native/receiver/orison_voice_input.gdextension` to the PCK and
append its path to `res://.godot/extension_list.cfg`. Keep the existing
hose extension and runtime notices.

Instantiate `OrisonVoiceInput` through ClassDB. All calls belong on the
main thread. Loading the extension and constructing the object leave the
input device closed. Call `open_mic()` only on a consented press. A false
return leaves the mic closed. Check `is_open()` while held. Poll
`pull_pcm(max_frames)` every frame for up to 2,560 frames of signed
little-endian mono PCM at 16 kHz. A frame is two bytes. Partial and empty
reads are normal. The receiver discards stale samples after a long frame.

On release, loss of focus, disconnect, revoked consent or exit, call
`close_mic()` immediately and discard any application-side audio backlog.
The receiver never monitors, saves or transmits samples. The caller owns
consent, session state and transport.
