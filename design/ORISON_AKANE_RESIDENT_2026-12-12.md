# Akane, resident of 5D

Evidence class: **INERT**. Character and data note for Akane, written 2026-12-12 from the first-draft brief Lily
approved that day. It records what the data says and which owner rulings it answers. It proves nothing and promotes
no requirement. The brief itself stays outside this repository.

## The rulings

Lily answered three rulings at 17:25 UTC on 2026-12-12. Bible §VIII.5.r records them in her words.

| Ruling | Her answer |
|---|---|
| **akane_canon_reading_20261212** | "Both true: never settled" |
| **akane_flat_and_roster_20261212** | "19th resident, in 5D" |
| **akane_heritage_20261212** | "Not Japanese; the name is a gift" |

Approving the draft also approved the footrace arc, the threads to Cam, Stacy, Adela and Lily, and the period look.

## What landed

| File | What it is |
|---|---|
| `design/ORISON_BIBLE.md` | §IV table row for 5D; the "Future characters" paragraph and §VIII.5.o amended; new §VIII.5.r |
| `design/ORISON_RELATIONSHIP_WEB.md` | Knot §II.10, the ink page; an adjacency row; the oni no longer listed as unbound |
| `design/ORISON_CAST_VOICE_MAP.md` | A 5D row |
| `design/astra/AUTHORITY_HIERARCHY.md` | A dated note under the table: AUTH-13's oni assets are now assigned |
| `art/source/held_characters/creature_index.json` | The oni record names `resident_id` **akane** |
| `game/data/resident_hero_models.json` | The oni's `why` names the ruling. No new field: the file has no reader, and a new key would be a new unread field |
| `game/data/resident_schedules.json` | **akane**, unit 5D: 17 blocks and two proposed special days |
| `game/data/resident_motives.json` | Traits, friends, one shadow, one growth |
| `game/data/apartment_life_profiles.json` | The 5D household; the hero object is the burned wall |
| `game/data/kitchen/cookbook.json` | **hash_for_whoever_lost**, because the larder requires a dish for every resident in the agenda |
| `game/data/door_key_policy.json` | **akane** may authorise a spare, as every resident can |
| `game/data/weather/resident_weather.json` | Nine weather remarks |
| `game/data/music_catalog.json` | Her favourite record and two others she likes |
| `game/data/orison_v2/entry_vestibule.json` | Her line on the tenants' directory reads AKANE, not "A. " |
| `game/data/opinions/akane.json` | 17 dated opinions, prefix **ak_op_** |
| `game/data/dialogue/akane.json` | 29 nodes, 5 entries, prefix **ak_**, integration flag **akane:integration** |
| `game/scripts/game/resident_conversations.gd` | One `TREE_PATHS` and one `OPINION_PATHS` row |
| `tools/audit_opinions.py`, `tools/audit_data_consumption.py` | Prefix **ak**; her two speech files registered like the others |
| `tools/voice/dynamic.py` | The reviewed provider hash for `resident_conversations.gd` renewed; no provider change |
| `tools/orison_spatial_dependency_manifest.json` | Two unit references to 5D, written in the scanner's own record shape |
| `game/tests/resident_keys_test.gd`, `game/tests/resident_conversation_test.gd`, `tools/tests/test_campaign_weather.py` | Roster counts and id lists updated for her |

She has no case, no mystery thread, no dream profile, no walking body and no voice profile yet.

## Her week

- **Every day:**
  - asleep until 05:30;
  - the dawn run on the Queensboro Bridge walkway, out and back before the trucks;
  - a cold shower, then hash from the pan;
  - training at home: the pull-up bar, the sandbags and three hundred darts;
  - the bodega, carrying for anyone on the stairs;
  - an afternoon's rest by the burned wall;
  - darts and pool money at the Harukiya from 19:00.
- **Sunday:** she skips the run.
- **Wednesday and Thursday:** an athletic-club booking, 17:00 to 21:00.
- **Saturday:** the afternoon card, Coney Island in season.
- **Friday and Saturday nights:** the set, at her spot by the rail.
- **Monday:** the bar is dark, and she stays home.

The schedule has no month field, so the season is written into each block's detail. The papers open Coney's season on
1 June 1929, not in May, so the proposed special day **doy 152** follows the papers. The proposed day **doy 90**
(Sun 31 Mar 1929) is the footrace. Its end at 19:00 is a placeholder: whether she turns back at the river is Lily's
scene to choose.

## Her opinions

Each is hung on an item in the Record of its first day. No window covers 14 to 26 July, and none answers an item about
the hum, WORS, the lease, the Moon or 19 July.

| Id | Window | The item |
|---|---|---|
| **ak_op_plaza_walk** | 1928-11-19 to 12-08 | The elevated stalls on the Plaza curve; 1,100 walked off two abreast |
| **ak_op_foul_record** | 1928-12-10 to 12-31 | The armory record played on a disputed foul |
| **ak_op_kissena_mile** | 1929-01-14 to 02-05 | Otto Brehm's mile in 3:21; Miss Clara Dunn's ladies' quarter |
| **ak_op_new_seventh** | 1929-02-06 to 02-22 | Sorrentino and Lusk rematched, "in favor of a new seventh" |
| **ak_op_corrigan** | 1929-02-15 to 03-08 | Mrs. Corrigan dancing alone; "not a couple" |
| **ak_op_ash_fire** | 1929-03-06 to 03-22 | The Flushing ash-dump fire, "in the ash, not on it" |
| **ak_op_by_hand** | 1929-03-16 to 04-05 | Ice and coal carried by hand to 1,312 doors |
| **ak_op_dead_heat** | 1929-04-28 to 05-16 | The marathon's dead heat; the record held "one sound, not two" |
| **ak_op_heavy_track** | 1929-05-19 to 06-06 | Clyde Van Dusen wins the Derby on a heavy track |
| **ak_op_season** | 1929-06-01 to 06-22 | Steeplechase and Luna Park open the Coney season |
| **ak_op_ninety_two** | 1929-06-23 to 07-12 | The hottest day of the year; 600,000 at Rockaway and Coney |
| **ak_op_fireworks** | 1929-07-05 to 07-13 | Queens the loudest borough on the Fourth |
| **ak_op_five_hundred** | 1929-08-12 to 09-08 | Ruth's 500th home run, played in the Jackson Avenue window |
| **ak_op_cradle_song** | 1929-08-16 to 09-06 | The Ridgewood girl and her grandmother's cradle song |
| **ak_op_eighteen_games** | 1929-10-09 to 10-22 | The Athletics eighteen games ahead; Ehmke's thirteen |
| **ak_op_persons** | 1929-10-19 to 11-05 | The Privy Council rules women are "persons" |
| **ak_op_last_price** | 1929-10-29 to 11-09 | The ticker's last price at 6:47 p.m. |

**The footrace is not in the papers.** No issue names Pyle, the Bunion Derby or a transcontinental race. The 31 March
1929 start is historical and is used only in the proposed special day. **ak_op_persons** alludes to the race without
naming a date, and says she ran "as far as I ran", which settles nothing.

## The cross-cast collision test, by reading

The voice map's five steps, run against the nearest mouths:

- **Cam (4C).** The same fact is the bridge walkway iced at five.
  - Cam names a route, a lane and the minutes saved, and wants to get past.
  - Akane says "Glass keeps you honest about your feet", and wants to be tested.
  - Nouns, cadence and next action all differ.
  - Each reads the other's evasion correctly. She knows he would sooner leave than sit down and lose. He knows a question to her gets you a game.
  - Each is wrong about the other's want. She thinks he wants a rematch; he wants to sit down. He thinks she wants to win; she wants a real game. **Pass.**
- **Teresa (1D).** Both deflect personal questions. Teresa converts the question into somebody else's emergency; Akane converts it into a wager. **Pass.**
- **Stacy (the bar).** This is the closest collision: both invent terms on the spot.
  - Stacy's house rule is law that hides a kindness, and it cancels a debt.
  - Akane's bet is a door she keeps shut, and it costs the other person.
  - In a shared scene, Stacy's rule should always land last. **Pass, with that note.**
- **Lily (3C).** Lily is theatrical, long-breathed and says "darling". Akane is flat and short. **Pass.**

The dialogue audit measures her mean sentence at 6.3 words. "Tell you what" appears in three opinions and two tree
nodes; the voice map limits it to once a scene.

## Canon tensions found, not resolved

- **The count.** Lily's words are "19th resident". Bible §IV lists eighteen, but the timetable already holds Lily's own
  tenancy in 3C (**cast3_homes_20261114**), so the data now lists twenty residents. §VIII.5.r records this. The key test
  now expects twenty originals.
- **"Nothing else is added without a further ruling"** (Bible §IV.1) governs the case expansion after Rhea and Nadia.
  Akane adds no case, so that sentence is unchanged. The roster bar is in the "Future characters" paragraph, which is
  amended.
- **5D's other records still say vacant.** `game/data/building_layout.json` lists 5D as "vacant (fire damage)" and 3C
  as "vacant (damaged)". That file is fabrication-hash-bound, so it is left alone, as it was for Lily. The mail-bank
  card atlas is a texture. Both are left for the integration owner.
- **`game/tests/fixtures/bass_current_rig_sources.json`** pins the LF hash of six files changed here. It is an inert
  capture manifest, not a suite, so it is not resealed.
- **The brief says Coney is in season from May.** The papers open it on 1 June, so the schedule follows the papers.

## Not done

- **Her runtime presence.** A walking body, a 5D dressing pass (the pull-up bar, the sandbags, the dartboard, the tally
  books, the scrubbed wall) and a voice profile go to integration.
- **The quiet resident she carries groceries for.** Unnamed until Lily picks one.
- **The footrace scene.** Lily has not chosen it.
- **Akane's Harukiya games** are being built by another agent in its own checkout. This tree does not touch them.
