# Please Stay on the Line: V2 provenance and AI-disclosure audit

Evidence class: **INERT**. A report, dated 2026-11-30, for release gate 0-A (work order **w97ae333c3d72**), from
section 5 of the release plan (**RELEASE_PLAN_2026-11-30**, PR 691). Checked against main at **c64aaf8d1**.
Nothing here is published, bought or signed, and nothing here decides a question. The decisions are filed in
Lily's rulings widget (section 8). This is a reading of published terms, not legal advice. Where it disagrees
with the Bible, the Bible stands.

It replaces the V1-era licence audit of 2026-08-26 (**FRIENDS_BUILD_LICENSE_AND_THIRD_PARTY_AUDIT_2026-08-26**)
for V2. That audit's one `blocks_release` item was the music, and its proposed `game/data/asset_provenance.json`
was never created.

## 0. Summary

- The shipped payload is about 6,170 files and 5.2 GB: tracked files under `game/`, minus the
  `export_presets.cfg` exclude filter, `.import` and `.uid` files not counted.
  - About 3.2 GB of it is Blender-script geometry in `assets/props/`, which is authored by hand. Its textures,
    though, are mostly the generated materials.
- Generated content ships in nine classes: music, material textures, voices, character models (Meshy), newspaper
  and memory art (SDXL), strips (LoRAs and FLUX), book and photo plates (OpenAI), phone plates (Gemini), and the
  title cover. **Most of the authored text was also drafted by AI coding agents** (section 1.10), which Steam
  counts as pre-generated narrative.
- No language model runs in the game (RUL-015), so there is no live-generated content to disclose.
- **The three largest risks are in section 7.**
  1. The store copy's "every word was written by a person" claim.
  2. The 45 shipped textures from watermark-scrubbed Gemini sources.
  3. Music whose commercial terms are unverified and whose records are mostly missing.

## 1. Shipped content by origin

Counts are tracked files that the export packs (`export_filter="all_resources"`), working-tree sizes. Fields are
what the repo's own records carry, and the gaps are the fields they lack.

### 1.1 Hand-authored

| Class | Path | Count, size |
|---|---|---|
| Scripts | `game/scripts/**` | 1,011 files, 9.5 MB |
| Shaders | `game/**/*.gdshader` | 142 files, 0.9 MB |
| Data (text, schedules, campaign) | `game/data/**` | 433 files, 43.8 MB (34 MB `orison_v2`) |
| Blender-script props | `game/assets/props/*.glb` | 368 files, 3.2 GB (textures inside are 1.3) |
| Dream assets | `game/assets/dream/**` | 324 files, 298.5 MB (procedural, plus 216 `T_ai_dream_*` textures) |
| Arcade packages | `game/**/*.swcpkg` | 12 files, 16.4 MB, **no origin record** |

The composed ska track **tony_rawks_ska.ogg** is made in-repo by `art/audio/compose_tony_rawks_ska.py`.

### 1.2 Third-party, not generated

| Class | Path | Licence | Record |
|---|---|---|---|
| Freesound audio | `assets/audio/freesound/processed/**`, 39 files, 14 MB | 12 CC0, 8 CC BY 4.0 sources | `ATTRIBUTION.md` complete; the 3 NonCommercial sources are excluded |
| Fonts | 13 families, 33 files, 3.8 MB | 12 OFL 1.1 (`OFL.txt` beside each), Special Elite Apache 2.0 | Only EB Garamond has a `provenance.json` |
| Milky Way sky | `sky/eso_gigagalaxy_galactic_half_dome_4k.jpg`, 3.4 MB | CC BY 4.0, "ESO/S. Brunier" | **Missing from the notices file** |
| Moon | `moon_lroc_4k.jpg`, `moon_lola_height.png`, `lroc_color_poles_1k.jpg`, 9.8 MB | NASA, public domain, credit requested | Only the poles image has a source note |
| Stars | `stars/bsc5_*.res`, 0.6 MB | Yale Bright Star Catalogue, free data | No record |
| Godot engine | runtime | MIT | In the notices builder |
| Native hose math | `native/hose_math` DLL | godot-cpp MIT, LLVM Apache 2.0 with exceptions | Licence files in `native/hose_math/licenses/`, not in notices |
| Character bodies | `characters/cast/**`, 1,390 files, 305.5 MB | MPFB2/MakeHuman core assets CC0; community clothing and skins | No per-pack licence record in the repo |

There are no CC0 texture-library assets (no Poly Haven or ambientCG references anywhere).

### 1.3 Generated music

| | |
|---|---|
| Files | `assets/audio/music/library/*.ogg` (36, 19.5 MB), `title/*.ogg` (4, 14.5 MB), `music/covers/*.webp` (36, 1.6 MB) |
| Generator | Gemini app, the owner's personal account; Lyria model as shown by the app's UI (not recorded) |
| Records | 3 of 40 tracks have a manifest: `art/audio/Pull_Up_A_Chair.MANIFEST.md` (title song) and `The_Clockwork_Waltz.MANIFEST.md` (2 files) |
| Filled | Source and shipped SHA-256, source length and format, loudness, use sites (Pull Up a Chair) |
| Missing | Now recorded per track in `art/audio/MUSIC_SOURCES.json` (section 5). Before that, **37 tracks had no manifest.** In the manifests, `OWNER:` stands for model, prompt, product, SynthID statement, audition and selection. The 36 covers have no record. `music_catalog.json`'s `provenance` is in-world fiction and says so (`rights_record: null`). |
| Also | `assets/audio/viral_seed.ogg` (see 6.3) |

### 1.4 Generated material textures

| | |
|---|---|
| Files | `assets/building/textures/T_ai_materials_*` 520 PNG, 419.6 MB (the "1,043" counts their `.import` files); `T_library_*` 119, 116.8 MB (AI plates, per `art/textures/README.md`); `T_wallfinish*` 63, 18 MB; `T_fx`/`T_generated`/`T_glass` 32, 8.4 MB; `height/` 81, 12.6 MB; `T_ai_dream_*` 216 |
| Sources | `art/textures/ai_sources/` (298 plates on disk: 51 named `Gemini_Generated_Image_*`, 75 `ChatGPT Image *`, 172 renamed), via `art/textures/ai_materials/<id>/material.json` (238 sets) |
| Generators | Gemini app images (the main set; workflow in `design/MATERIAL_PROMPT_SHEET.md`); ChatGPT images (the `_alt` candidates); OpenAI image generation through Codex since October 2026 (7 dated sidecars, e.g. `zinc_quiet_20261008.source.json`) |
| Filled | `material.json`: `source` (238); `generator` (234, but this is the ingest script's name, not the model); `source_sha256` (7). The dated sidecars carry tool, date, prompt and SHA. |
| Missing | Model, date and provider for about 230 sets, and which renamed plate came from which generator. 15 of the 172 renamed plates hash-match a Gemini file and 14 a ChatGPT file; the rest have no link. `art/data/material_registry.json` (1,092 rows) has no provenance fields. |

### 1.5 Generated voices

| | |
|---|---|
| Files | `assets/audio/companion/speech/*.ogg`, 37 clips, 1.4 MB: 16 resident takes and 21 single words cut from takes or from the original LPC-style voice; 4 companion `.wav` reactions (LPC-style, not generated by a model) |
| Generator | Qwen3-TTS, `Qwen3-TTS-12Hz-1.7B-VoiceDesign` and `-Base` (`game/data/voice/voice_profiles.json`) |
| Filled | 22 of 26 profiles: reference file, SHA-256, text, Lily's approval quote (2026-11-11), studio job, design prompt |
| Missing | No consent or rights field anywhere. The voices are **designed from text descriptions, not cloned from real people**: Stacy's is a designed voice, and Lily's needs a reference she has not given. The reference WAVs are kept outside the repo. `game/data/voice/` ships no audio (its `.gitignore` holds audio until Lily approves). |

### 1.6 Character models and likenesses

| Class | Files | Origin | Record |
|---|---|---|---|
| Cast bodies, clothing, hair | `characters/cast/**` | MPFB2 (CC0 core), community packs, procedural card hair (`build_card_hair.py`, reads no picture) | Pack licences not recorded |
| Old resident shells | `characters/<resident>/*.gltf`, 58 files, 44.9 MB | **Meshy** (`resident_hero_models.json` maps them to `Meshy_AI_*_biped`) | Paid plan: owned outright, no credit owed (Lily, **release_meshy_plan_20261130**) |
| Animation libraries | `*_moves.glb`, `cast/shared/cast_moves.glb`, 18 files, 50.7 MB | Meshy rig and clips via `merge_meshy_animations.py` | As above |
| Adela | `adela_voss/adela_voss.glb`, 16 MB | Model the owner supplied; likely Meshy (inferred) | ZIP SHA in **V2_ADELA_TEMPORARY_FOLLOW_2026-11-03** |
| Lily, Stacy | `lily/` 233 files, 49.1 MB; `stacy/` 184 files, 43.9 MB | MPFB textures plus Blender parts | Stacy's consent is in prose only (**ORISON_STACY_BARTENDER_2026-11-04**); her likeness is public by Lily's ruling |

Every GLB's header names only the Blender exporter, so no model carries its upstream origin.

### 1.7 Newspaper, memory and comic art

| Class | Files | Generator | Record |
|---|---|---|---|
| Newspaper pictures, cartoons, ads, furniture | `ui/newspaper/**`, 590 files, 20.5 MB | Local SDXL base 1.0 (`art/tools/imagegen.py`) | Prompt and seed in `art/data/newspaper_picture_book.json` and `newspaper_cartoon_book.json` (not shipped); no per-picture model field |
| Memory art | `assets/memory_art/*.webp`, 20 files | Local SDXL | Commit message only |
| Daily strips | `ui/comics/strips/*.webp`, 21 files, 3.9 MB | Lily's private LoRAs, then FLUX.2 [klein] edits | `lily_strips.json` has id, date, title and image only; base model and which klein variant not recorded |
| Title cover | `ui/title/pull_up_a_chair_cover_v1.png` | Not recorded | Lily's rulings on putting it in |
| Grand mundane title | `ui/title/*` | OpenAI image generation via Codex | `design/ORISON_GRAND_MUNDANE_TITLE_PROMPT.md` |

### 1.8 Other generated images

| Class | Files | Generator | Record |
|---|---|---|---|
| Book illustrations | `assets/book_illustrations`, 23 files, 74.2 MB | OpenAI via Codex | `art/illustrations/book_plates/provenance.json`: prompt, tool, path; no date or SHA |
| Photo-portrait atlas, clear-sky plates | various | OpenAI via Codex | `art/data/photo_portraits/generation_provenance.json`, `orison_clear_sky_v1.source.md` |
| Phone photo plates | `ui/phone`, 22 files, 42.1 MB | Gemini (commit `1e3aa0538`) | **Not checked for the visible mark** |
| No record at all | `assets/video/clips/*.ogv` (37, 38 MB, with audio), `found_art` atlases, `npcs/*.png` (18), the other sky plates | Unknown | None |

### 1.9 What the build carries for licences

There was **no LICENSE for the original work**, at the root or in `game/` (added since; section 6).

`tools/build_third_party_notices.ps1`, called by `tools/package_friends_build.ps1`, writes `THIRD_PARTY_NOTICES.txt`
beside the build. It covers Godot, Courier Prime and the Freesound `ATTRIBUTION.md`, and leaves out:
- the other 12 font families;
- ESO (CC BY 4.0, which requires the credit);
- NASA;
- godot-cpp and LLVM;
- MakeHuman;
- the star catalogue.

Under `all_resources` the `.md` and `.txt` licence files beside the assets are probably not packed into the
`.pck`. That is inferred, not checked by an export. The notices file is therefore the only place the credits reach
a player.

### 1.10 The authored text

Every line a player reads is fixed text, and no model writes at run time (RUL-015). Much of that text was
**drafted by AI coding agents (Claude, Codex) under Lily's direction and review**:
- 28 of the 29 commits to `game/data/newspapers/` carry an AI co-author line;
- so do 12 of the 24 commits to `game/data/dialogue/`;
- the resident opinions, papers, strips' dialogue and Vantry's lines came through the same sessions.

Steam's survey lists narrative among pre-generated content. The release plan's hook "Every word in the game was
written by a person" (plan section 1, hook 3) is not supportable as written.

## 2. The generators' terms

Read on 2026-11-30 from the vendors' own pages. One short quotation each.

| Generator | Commercial use in a sold game | Output ownership | Watermarks |
|---|---|---|---|
| Gemini app images, personal account ([Google ToS](https://policies.google.com/terms), effective 2026-07-30; [Prohibited Use Policy](https://policies.google.com/terms/generative-ai/use-policy)) | Not expressly granted or barred; no tier difference | "Google won't claim ownership over that content" | Visible sparkle, plus SynthID and C2PA always. No clause names watermarks. The ToS bars removing Google's "branding, logos, or legal notices" (in its Google-content section) and "bypassing our systems or protective measures". Since about 2026-08-17 a [Media Watermark setting](https://support.google.com/gemini/answer/17405358) turns the visible mark off for new images. |
| Gemini API ([Additional Terms](https://aistudio.google.com/docs/terms), 2026-03-23; [Google APIs Terms](https://developers.google.com/terms) §5(e)) | Yes | No ownership claim | SynthID only, no visible mark. The APIs Terms bar deleting "labels of the origin". Not the path used here. |
| Lyria music in the Gemini app ([launch post](https://blog.google/innovation-and-ai/products/gemini-app/lyria-3/), 2026-02-18) | **Unverified**: no official page grants or bars it, standalone sale included | As the ToS | Inaudible SynthID on every track |
| ChatGPT and OpenAI image generation ([Terms of Use](https://openai.com/policies/terms-of-use/)) | Yes | The user owns the output; OpenAI assigns its rights | No visible mark; C2PA metadata. The terms bar presenting output as human-made. |
| Qwen3-TTS ([repo](https://github.com/QwenLM/Qwen3-TTS)) | Yes, Apache 2.0 | No limit on output | None. No consent clause; consent comes from law. |
| SDXL base 1.0 ([Open RAIL++-M](https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0/blob/main/LICENSE.md)) | Yes, within its use restrictions | "Licensor claims no rights in the Output" | None |
| FLUX.2 [klein] 4B / 9B ([4B](https://huggingface.co/black-forest-labs/FLUX.2-klein-4B), Apache 2.0; [9B licence](https://huggingface.co/black-forest-labs/FLUX.2-klein-9B/blob/main/LICENSE.md)) | Yes for both; the 9B licence: "You may use Output for any purpose (including for commercial purposes)" | No ownership claim | The 9B licence requires disclosure where the law requires it |
| Meshy ([Terms](https://www.meshy.ai/terms-of-use) §3.2) | Free plan: CC BY 4.0, credit to Meshy required. Paid: yes | **Free plan: Meshy owns it.** Paid: the user | None. Whether a later upgrade covers older free-plan models is not stated. |
| MPFB2 / MakeHuman ([licence](https://static.makehumancommunity.org/about/license.html), [FAQ](https://static.makehumancommunity.org/mpfb/faq/can_i_sell_models.html)) | Yes; core assets CC0, code GPL/AGPL does not reach exported meshes | User | None; community assets carry their own licences |
| Kohya LoRA on SDXL | Yes; the LoRA is a derivative bound by the RAIL use restrictions | User | None; the restrictions say nothing on likeness |

On the platforms:
- [Steam's content survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey) separates
  pre-generated content (ships with the game: "art, sound, narrative, localization") from live-generated content.
  It asks for a description of each, and development-only efficiency tools are "not the focus".
- [itch.io's quality guidelines](https://itch.io/docs/creators/quality-guidelines) ask for the AI Disclosure
  tag. Mis-tagging "may result in delisting".
- [SynthID](https://deepmind.google/models/synthid/) is said to survive compression and re-encoding. No
  independent test was found, so assume it stays.

## 3. The watermark question

### 3.1 What was done

There are two removal paths.

**The scrub.** `art/tools/scrub_source_watermarks.py`, commit `11d43ca27` (2026-08-21), plus `9f8a5be39` for the
twelve files with spaces in their names:
- It found the Gemini app's visible four-point sparkle at its fixed inset and unblended it from the sources.
- Its record: 278 scanned, 124 corner hits, 72 rewritten, 52 left alone (ChatGPT plates and dream plates had no
  mark).
- 71 tracked source files changed: 43 named `Gemini_Generated_Image_*` and 28 renamed copies.

**The precrop.** Separately, `art/tools/ingest_material_sources.py` crops a Gemini source to 82 % (its `PRECROP`
table), which also cuts the mark off any plate it applies to.

SynthID and C2PA were not touched by either. SynthID survives and C2PA metadata does not survive a re-save, which is
ordinary.

### 3.2 What descends from scrubbed sources and still ships

- 25 material sets were built from scrubbed plates. 10 of them no longer ship (folded or retired).
- **15 sets ship, 45 textures**: albedo, normal and roughness for asphalt, awning_vinyl, bakelite, brass,
  common_brick, fabric_cool, fabric_warm, face_brick, floor_oak, linen, plywood, safety_orange, soil, timber and
  tin_ceiling.
- These are used in:
  - 32 Blender constructions under `art/blender/*_construction.json`: the bar, bodega, diner, laundry, pawn,
    photo, radio, news and hardware fittings, the city bridge, apron and horizon, domestic objects, task lamps,
    surface stock and others;
  - `floor_01.gltf` and 17 floor-one cell glTFs;
  - `floor_b1.gltf`;
  - the passage glTFs;
  - `runtime_material_sets.json`.
- Brass, bakelite and timber are among the most reused finishes in the house.
- Plates trimmed by the precrop, and the 22 Gemini phone plates, are not counted here and need a follow-up check.

### 3.3 What the terms say

- No Google term names watermarks.
- The nearest clause is the ToS bar on removing Google's "branding, logos, or legal notices". Whether a generation
  mark is "branding" is an interpretation.
- Google now ships an official setting that switches the visible mark off for new images. That undercuts any
  reading that the visible mark is a protected notice.
- But that setting did not exist when these sources were made.
- The provenance that Google does protect, SynthID, was never touched.
- The API terms' bar on deleting "labels of the origin" is stronger, but the sources came from the consumer app,
  not the API.

### 3.4 Options (not decided)

1. **Re-derive (recommended).** Regenerate the 15 shipped sets' plates in the Gemini app with the Media Watermark
   setting off, or with the OpenAI generator already used since October, then re-ingest and rebuild.
   - Scope: 15 sources, 45 textures, then the usual rebuild of 32 constructions and the floor glTFs. That is a
     surface and receipt renewal, and the look shifts slightly.
   - It removes the question entirely before anything is sold, and keeps SynthID intact.
2. **Keep, disclosed.** Ship as is under the AI disclosure, relying on the reading that the ToS has no watermark
   clause and that the off setting now exists.
   - Cheapest. The risk is a later reading that the sparkle was Google's branding.
3. **Replace.** Hand-paint or photograph-free procedural finishes for those 15 sets.
   - The most work. It also takes them out of the AI disclosure, which matters little, since many other generated
     textures remain.

Recommendation: option 1, done before gate 2, with the precrop table and the phone plates checked in the same
pass.

### 3.5 Resolution (2026-11-30)

Lily ruled **release_watermark_sources_20261130**: re-derive. Done on branch
**claude/rederive-scrubbed-materials-20261130** (order **wc60b82370a4c**):
- The 15 source plates were regenerated on the local SDXL generator (`art/tools/imagegen.py`), which stamps no
  mark. Each plate was colour-matched to the source it replaces, re-ingested and restaged, and every pin was
  rebound. The record of model, prompt, seed and colour match per source is
  `art/textures/ai_sources/REDERIVE_20261130.json`.
- The shipped **bakelite** key never descended from a scrubbed plate: it maps to the procedural set built by
  `build_bakelite.py`. Only **bakelite_b** did, and it is re-derived. So the shipped count is 14 sets plus
  bakelite_b.
- The four precrop entries that existed only to cut the mark off these plates are removed. The remaining precrop
  entries apply to sources that no longer ship.
- The 22 phone plates in `game/assets/ui/phone` are all Gemini images cropped at 82 % to lose the sparkle, so
  the ruling covers them too. They are re-derived in a separate pull request: 20 on the local generator, and
  `lcd_matrix` and `amiga_stripe` drawn procedurally.
- The other scrubbed sources stay in `art/textures/ai_sources` as history. Nothing in the game reads them.

## 4. Draft disclosures

### 4.1 Steam: AI-generated content disclosure (pre-generated)

> Please Stay on the Line uses generative AI for content made during development. Nothing is generated while you
> play: no language model or other generative model runs in the game.
>
> Pre-generated content in the game:
> - Music: the house radio's records and the title song were generated with Google's Gemini app (Lyria), from
>   lyrics and briefs written for the game.
> - Art: most surface textures, the newspaper and memory pictures, book and photograph plates, comic strips and
>   some title art were generated with image models (Google Gemini, OpenAI, Stable Diffusion XL, FLUX.2) and then
>   edited, tiled and lit by hand.
> - Characters: some character models and animations began in Meshy; the cast's bodies are built from MakeHuman's
>   open assets.
> - Voices: the radio's spoken lines use voices designed with Qwen3-TTS from text descriptions. No real person's
>   voice is cloned.
> - Writing: much of the dialogue, the newspapers, the residents' opinions and the companion's lines were drafted
>   with AI writing assistants (Anthropic's Claude, OpenAI's Codex) and then edited and approved by the developer.
>   Every line is fixed in the game files and is the same for every player; no AI talks to you in the game.
>
> The building, its geometry and every system were built by the developer, with AI coding assistants used as
> development tools.

The "Writing" paragraph follows Lily's ruling **release_writing_disclosure_20261130**. Steam does not require the
development-tool sentence, and it can be dropped. Disclosures in section 4 are drafts for Lily's own submission;
nothing is filed with any store.

### 4.2 itch.io

Tag the project with the AI Disclosure ("contains generative AI": graphics, sound, text). Page line:

> Made by one developer with AI help: generated textures, pictures, music and voices, and writing drafted with AI
> and edited and approved by hand. Every line is fixed; nothing is generated while you play.

### 4.3 Store copy to change

Done: the release plan's hook 3 now reads "every line is fixed and hand-approved; no AI talks to you in the game"
(PR 691, by Lily's ruling **release_writing_disclosure_20261130**).

## 5. Owner-field gaps, by priority

1. **Music.** Recorded on 2026-11-30 in `art/audio/MUSIC_SOURCES.json`: all 40 shipped tracks with shipped and
   source SHA-256, tags, source file, date and generator, each marked in-game use only
   (**release_music_terms_20261130**). 36 library sources were found in the canonical checkout's gitignored
   `game/assets/audio/music/source/`; their generator is inferred from the same MP4 form as the recorded title song
   and their 30 s length, so Lily should confirm it. Prompts are not recorded for those 36, and
   **three_am_radiator.ogg** has no source file. The covers are recorded as the source MP4s' still frames (inferred).
2. **Textures.** About 230 material sets have no generator or model. The renamed plates need linking back to their
   generator, by hash where possible, or by Lily's memory.
3. **Meshy.** Settled: made on a paid plan and owned outright (**release_meshy_plan_20261130**).
4. **Unrecorded classes.** The TV clips (37, with audio), `found_art`, `npcs/*.png`, the arcade packages, the
   other sky plates and the title cover.
5. **Strips.** The base model and which FLUX.2 [klein] variant (output terms allow commercial use for either).
6. **Voices.** A rights note per profile: designed voice, no real-person source.

## 6. What is missing for a release

1. **A LICENSE for the original work.** Added on 2026-11-30 at the repository root: all rights reserved for code and
   content, third-party parts under their own licences (**release_original_license_20261130**). Pass it to
   `tools/package_friends_build.ps1 -LicensePath LICENSE`; it ships as `LICENSE.txt`.
2. **The attribution bundle.** Done on 2026-11-30: `tools/build_third_party_notices.ps1` now writes every item below,
   reading each font family's own licence file and refusing a family without one. It was missing:
   - the 12 other font families (OFL requires the licence to travel with the fonts);
   - ESO/S. Brunier (CC BY 4.0, required);
   - NASA (requested);
   - godot-cpp and LLVM (required for the DLL);
   - MakeHuman (CC0, courtesy);
   - Meshy: not needed, the models are paid-plan owned;
   - the star catalogue.
   The bundle should ship inside the build folder for every store, not only the friends' build. The moon's 4k colour
   map and height map are credited to NASA SVS's CGI Moon Kit, the source of the recorded 1k map; their own source
   pages are not recorded.
3. **The provenance of viral_seed.ogg.**
   - **viral_seed.ogg** (`game/assets/audio/`, 652 KB) is preloaded by `virus_sound_director.gd`.
   - It was first added in `71486e148` (2026-07-30) and is built by `art/audio/build_viral_seed.py` from two
     `.mp4` sources, *Behind_The_Drywall* and *The_Adjacent_Logic*.
   - Neither source has a manifest. The format suggests Gemini output, but that is inference. It needs Lily's
     account of where they came from.
4. **Open voice-rights items in `TASKS.md`.**
   - L200 K-VOICE-PRODUCTION ("Lily's reference … remain open").
   - L1178–1179 TL-VOCAL: "Historical recorded reactions still need individual rights and context review."
5. **Lyria commercial terms.** Lily writes to Google; a draft letter is kept outside the repo in
   `C:/ov/reports/release_licensing_20261130/`. Until Google answers, no standalone soundtrack sale (the plan's gate 4
   add-on).

## 7. Top three risks

1. **The writing claim.** Store copy that says a person wrote every word would be false, and on Steam that is a
   disclosure matter, not only marketing. Fix the copy and disclose AI-drafted writing.
2. **The scrubbed watermark in 45 shipped textures.** No term clearly forbids it, but it is the one place the game
   removed a generator's mark. Re-deriving 15 sets settles it.
3. **Music.**
   - Every record and the title song comes from a generator whose commercial terms are unverified.
   - 37 of 40 tracks have no provenance record.
   - The August audit already marked music `blocks_release`.

## 8. Rulings filed and answered

All five were answered by Lily on 2026-11-30, each with the recommended option; Meshy: paid plan, owned.

- **release_watermark_sources_20261130**: re-derive the 15 scrubbed sets (recommended), keep them disclosed, or
  replace them.
- **release_writing_disclosure_20261130**: disclose AI-drafted writing and change the store hook (recommended), or
  something else.
- **release_original_license_20261130**: all rights reserved for the original work (recommended), or another
  licence.
- **release_meshy_plan_20261130**: which Meshy plan made the shells and animations: paid, so they are owned
  (recommended answer if true); free, so credit is owed; or not sure, so ask Meshy.
- **release_music_terms_20261130**: ship the generated music in-game only and ask Google in writing before any
  soundtrack sale (recommended), or ship without asking.

The existing **release_provenance_20261130** (whether to run this audit before any public page) stays Lily's and is
not answered here.
