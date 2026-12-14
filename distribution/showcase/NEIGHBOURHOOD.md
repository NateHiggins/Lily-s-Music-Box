# The quarter as a sandbox

Evidence class: **INERT**

Design review, December 14, 2026. The packaged player and test receipts are the authority on runtime behaviour.

## What a second visit should change

The strongest part of the grocery is the chain of physical reactions after picking up a bottle. The arcade has more objects but much weaker connections between them. The stage, weather tour and apartment cases are large, well-defined events. Between them, a new visitor mostly follows prompts. The original purse reset made an hour spent exploring nearly indistinguishable from a first visit.

Claude's review put neighbourhood memory first. Astra's capture review found that a player can stand in front of one person while reading an invitation from another. Both issues affect a single question. When I come back here, does anyone know what we did together?

## Implemented loop

- Aim at a resident within glove reach and press E or A. Listen, then talk again for an item clue. The speech and sound cue begin from glove contact. The resident takes the conversation away from incidental chatter.
- Look for the named item in the carpetbag. If it is missing, the slot names its shop. The bag shows up to two familiar residents interested in that item. A purchase costs one penny. A borrowed errand parcel also works.
- Hold the item, return and greet the resident. The third response recognizes the object. The first correct showing per resident earns a penny. No item is consumed. Several neighbours can care about one purchase.
- The purse, goods, accepted errand, collected parcel, customer counts, encounters and favours live in user://orison_neighbourhood.json. Version 1 keeps one backup and refuses to overwrite an unknown version. The held pose, physical location, band, case progression and live matches do not resume. Campaign files are separate.

## Next playtest questions, in priority order

1. Can someone find three favours without being told the controls? Test with a new profile and a controller. Check target priority around tables, the lunch counter and human customers. Test returning with a parcel after changing venues and after a restart.
2. Does anyone appear to have a life between greetings? Give the existing shift schedule one off-duty destination per resident. Start with one pair. Keep one physical actor, a walkable route and a visible hand-off. Check time jumps and the street frame budget before expanding.
3. Can a purchase change a place? Start with a persistent display at one shop, paid for through favours. Give the beneficiary a visible action there. Keep travel, shows and all shops available from the outset.
4. Can a player learn a cabinet by watching? Stage a skeleton finishing a real round and stepping aside. Hand the same machine to the player. Test against the attract loop and preserve cabinet records.
5. Can an evening at the bar affect tomorrow's street? Let the selected show influence who attends and which object is sought. Preserve player time travel and prevent repeat rewards from clock scrubbing.

## Voice workshop

The 45 parts use written scripts and offline synthetic review recordings. No microphone capture, cloned performer reference, runtime speech engine or network service is used by the game. The cue generator uses oscillators and seeded noise. The two positional players are shared by the cast. Gameplay and Dialogue receive the two streams. The speech envelope is RMS energy at 12 drawings per second, not phoneme alignment. The large dinosaur uses neck movement. Short conversations lower World, Music and Diegetic through removable effects, leaving the user's volume settings intact.

Use Python 3.12 with kokoro-onnx 0.4.9, soundfile and FFmpeg with libvorbis. Run `python art/tools/render_quarter.py BOOTH` with the two model-files-v1.0 assets from thewh1teagle/kokoro-onnx. SHA-256 values follow.

- kokoro-v1.0.onnx 7D5DF8ECF7D4B1878015A32686053FD0EEBE2BC377234608764CC0EF3636A6C5
- voices-v1.0.bin BCA610B8308E8D99F32E6FE4197E7EC01679264EFED0CAC9140FE9C29F1FBF7D

For replacement takes use mono 24 kHz Vorbis, then run with `--lips` and run `python distribution/showcase/test_quarter_audio.py`. Keep the row order aligned with quarter.gd. Run quarter_probe.gd with `-- --company` on an isolated packaged player with a fresh profile, then repeat with that same profile. The probe stages the viewpoint, injects E, supplies the test paper and seeds a collected milk errand. Never use a personal save. Review mix captures as well as the contract. Text direction, pronunciation and redistribution review remain open before release.
