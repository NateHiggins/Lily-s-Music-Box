# Prologue 4B density survey (2026-12-02)

Evidence class: **INERT**

Order **w0d164fe88837**, step 1 of Lily's brief for the prologue: "we need
density of environment and density of interactions to maximize during the
prologue". This is a read-only survey on main **7df41962c**, after Codex's
PRs 737 to 766, including Lily's mirror gestures in PRs 759 and 761. It
records what 4B holds today, what each of her asks needs, what depends on
leaving the flat or on the desk radio terminal, and a split into parallel
build slices. Nothing here changes the game.

Rulings already given that shape it:
- **prologue_vantry_console_20261202**: "i mean the weird radio like device
  that sits on the desk". Only the 4B desk terminal goes. Vantry's carried set
  stays. Its audio role may come back later.
- **prologue_object_descriptions_20261202**: descriptions are drafted "in
  Lily's and the house's voice, in batches by room". Lily approves or rewrites
  each batch before it ships.

Working notes, with full file:line detail, are in
C:/ov/reports/prologue_survey_20261202/ (asks_map.md, prologue_deps.md and the
agents' tables).

## 1. The flat

The player starts in 4B. A campaign with a prologue save goes through
prologue entry (**campaign_shell.gd** 71-76). The runtime root places the
player at the bed **F04_B_BED** (**orison_v2_runtime_root.gd** 539-617;
**core_loop_director.gd** 34, 417-427). The old street arrival in
**first_shift_director.gd** never runs on this path.

4B's spaces in the V2 blockout: **F04_B_VESTIBULE**, **F04_B_MAIN**,
**F04_B_KITCHEN**, **F04_B_PRIVATE_HALL**, **F04_B_ALCOVE_APPROACH**,
**F04_B_BATH**, **F04_B_CLOSET** and **F04_B_ALCOVE**.

Tooling notes:
- **V2RoomSurvey** runs windowed only. Set SHOT_DIR and pass every 4B room in
  ROOMS: the default pattern skips the closet and the alcove approach. It
  writes a plan and two views per room.
- **tools/room_layout_workbench.py** reads the V1 layout
  (art/data/building_layout.json). It shows six rooms, a 5.94 x 3.83 m main
  room (V2: 8.1 x 7.3 m) and V1-only items such as a television. It does not
  describe what V2 builds. Measure 4B from orison_v2_blockout.json or the
  composed world.

## 2. Inventory

109 objects in 66 rows:
- 45 can be operated today: 38 by direct-manipulation grip, 7 only by a legacy
  click/E action.
- 10 carry real description text: service-note cards on the lamp, toaster,
  radio, clock and answering machine, and readable text on the letter, key
  book, cookbook, kept papers and case wall.
- The rest give at most a verb prompt or the generic "NO CARD ON FILE" note.
- About 83 share a mesh or a script with other flats; about 26 are unique to
  4B.

Two extra findings:
- **prop_service_wire** data registers cards for doors, switches, the mirror
  cabinet, the range, the icebox, radiators and taps, but those scripts never
  request them.
- Notes print only while the carried set is powered.

Legend for the table:
- grip: a hand target via manipulation_area.gd or manipulation_target.
- legacy: a click/E interact or prop control.
- generic: the "NO CARD ON FILE" note.
- Shared Y: the same mesh or script is used in other flats.

| id | kind | room | mesh | operable today | described | shared |
|---|---|---|---|---|---|---|
| **F04_DOOR_03** | entry door | VESTIBULE | procedural leaf, knob and hinge GLBs | grip hinge, legacy E, key; held shut through the prologue | prompt, generic | Y |
| **F04_B_HALL_DOOR**, **F04_B_BATH_DOOR**, **F04_B_CLOSET_DOOR** | doors | hall, bath, closet | same | grip hinge, legacy E | prompt, generic | Y |
| door linings (3) | casing | – | door_lining_mitres.glb | none | – | Y |
| six windows (MAIN S and N, KITCHEN, BATH, ALCOVE W and N) | joinery | MAIN, KITCHEN, BATH, ALCOVE | procedural | none | – | Y |
| window treatments (6) | blind, curtain pair, sheer; kitchen bare; bath cafe curtain | same | window_treatments.glb | grip slide (lift, curtain), grip hinge (slat tilt), legacy controls | prompt | Y |
| ceiling fixtures (8) | flush domes, one pendant | all rooms | fixed_lighting.glb | none (switched) | – | Y |
| light switches (8) | switch | all rooms | light_switch.glb | grip hinge, legacy E | prompt | Y |
| **F04_B_LAMP_01** and supply | task lamp | MAIN desk | task_lamps.glb | grip hinge key, E | card | Y |
| **F04_B_RADIATOR_01** and mounts | radiator | MAIN | radiator_section.glb | grip wheel, retainer, vent float; close look | generic | Y |
| **F04_B_BATH_VENT_REGISTER** | vent | BATH | vent_register.glb | none | – | Y |
| **F04_4B_SHOWER_01** | clawfoot bath and shower | BATH | clawfoot_bath.glb | grip valves, diverter, plug | – | N |
| **F04_4B_SINK_01** | basin | BATH | bath_lavatory GLBs | grip handles and plug; E cycles temperature | generic | Y |
| **F04_4B_MIRROR_01** | mirror cabinet (aspirin, iodine, razor; reflection with Lily's gestures) | BATH | medicine_cabinets.glb, tilted 6 deg | grip hinge door, E | generic | script Y, mesh N |
| **4B_wc** | toilet | BATH | bath water closet GLBs | grip seat, lid, handle, cistern cover, flush ball; close look | generic | Y |
| **4B_bath_shelf** | shelf with tumbler, toothbrush, soap and comb merged | BATH | domestic_objects.glb no. 79 | none | – | N |
| **4B_soap_dish**, **4B_hand_towel**, **4B_toilet_roll** | bath details | BATH | inline, bath_towel.glb, bath_paper_holder.glb | none | – | Y |
| bath wear decals (3) | decals | BATH | textures | none | – | Y |
| **F04_B_STOVE_01** | gas range | KITCHEN | household_stoves.glb | grip doors, knobs, starter; E | generic | Y |
| **F04_B_FRIDGE_01** | icebox (static milk, lager, parcel) | KITCHEN | household_fridges.glb | grip doors; E | generic | Y |
| **F04_4B_KITCHEN_SINK_01** and supply stops | sink | KITCHEN | kitchen_basins.glb, kitchen_faucet.glb, kitchen_plumbing.glb | grip handles, plug, stops | generic | Y |
| **4B_sink_counter**, **4B_wall_cupboard** | storage | KITCHEN | domestic_storage.glb | none | – | N, Y |
| **4B_prep_cabinet** | prep cabinet | KITCHEN | prep_cabinets.glb | grip drawer, legacy E | prompt | Y |
| **F04_B_TOASTER_01** | toaster | KITCHEN | household_toasters.glb | grip lever, E cycle | card | Y |
| KitchenPrep_4B | work table and bowl | KITCHEN | kitchen_prep_stations.glb | grip tools (no pickup) | – | Y |
| Pantry | larder display | KITCHEN | procedural | none | – | Y |
| Cookbook | book | KITCHEN | procedural | legacy read | text | N |
| **4B_mug**, **4B_dishrack**, **4B_p_kettle**, **4B_p_tin**, **4B_trash**, **4B_drip_tray** | loose props | KITCHEN | surface_stock.glb | none (no collision) | – | Y |
| **4B_couch** | sofa | MAIN | domestic_seating.glb | none (not registered as a seat) | – | N |
| **4B_coffee**, **4B_couch_mug**, **4B_couch_slip** | table and props | MAIN | domestic GLBs | none | – | Y |
| **4B_shelf**, ShelfPapers, NewsStack | shelf, kept papers | MAIN | domestic_storage.glb, procedural | papers legacy read/take; stack grip slide | text | N |
| **4B_projector_stand**, **4B_wireless_table** | tables | MAIN | domestic_tables | none | – | Y |
| DomesticRadio_4B and battery leads | household radio | MAIN | active_household_radios.glb | legacy E power | card | Y |
| **4B_meal_table**, **4B_meal_chair_01**, **4B_meal_chair_02** | table, chairs | MAIN | domestic GLBs | chairs: sit gesture | – | Y |
| **4B_desk_chair** | chair | MAIN | ChairDark | only through the desk zone | – | Y |
| **4B_terminal_desk** | desk | MAIN | work_tables.glb | none | – | N |
| **F04_B_MONITOR_01** | desk radio terminal (to be removed) | MAIN | signal_terminal.glb | through the desk zone | – | N |
| **F04_B_DESK_ZONE** | sit and call zone | MAIN | none | legacy E sit/stand, starts calls | prompt | N |
| NightManKeyBook | clue book | MAIN desk | procedural | grip slide, read | text | N |
| ManualSave day-book and alarm clock | save props | MAIN desk, ALCOVE nightstand | manual_save_props.glb | grip slide plunger, grip hinge key | slip on save | N |
| **4B_case_wall** | case wall | MAIN | domestic_objects.glb no. 17 | grip slide (pin, take down) | text | N |
| **F04_B_CLOCK_01** | wall clock | MAIN | witness_clocks.glb | legacy E wind | card | N |
| **4B_hallstand**, **4B_slip_stack** | hallstand, papers | VESTIBULE | domestic GLBs | none | – | Y |
| player_answering_machine | possessed telephone | VESTIBULE | possessed stock | legacy E | card | Y |
| letter | Mina case letter | VESTIBULE | procedural | legacy read | text | N |
| **4B_threshold**, door plate | threshold, sign | edge | domestic, signage | none | – | N, Y |
| **4B_hall_boots** | boot tray | PRIVATE_HALL | domestic_objects.glb | none | – | Y |
| **4B_equipment_shelf**, **4B_capsule_tin**, **4B_bulb_box**, **4B_old_cap**, **4B_closet_rail** | closet | CLOSET | domestic GLBs | none | – | mixed |
| **4B_alcove_runner** | runner | ALCOVE_APPROACH | domestic_objects.glb | none | – | N |
| **4B_wake_bed** | bed, thrown bedding | ALCOVE | bedding.glb | none (return anchor only) | – | N |
| **4B_wake_nightstand**, **4B_wake_slip**, **4B_wake_boots**, wake cover | nightstand, slip, boots, prologue blanket | ALCOVE | domestic GLBs, prologue_wake_cover.glb | none | – | mixed |

Not counted:
- Dynamic dressing: loop-stage papers and copies, occasion and season
  dressing, kitchen roaches, the encroachment effect.
- V1-only fittings V2 does not build: kettle, box fan, door anomaly, ceiling
  light, wall sconce, kitchen linear light.

The runtime walk's node census is section 7.

## 3. Lily's asks: what exists and what is missing

**Lock the door.** Exists.
- **prologue_director.gd** 428-436 holds **F04_DOOR_03** shut from the
  opening (156) and on every phase change (348). It releases it at
  prologue_complete (771).
- **door_prop.gd** 633-656 hold_shut and story_held block only the player.
  Tested at **prologue_tutorial_route.gd** 888 and 914.
- No 4B window opens.
- Gaps: the prompt still reads "Open door" while held, and the keyhole still
  locks and unlocks while held (**door_prop.gd** 323-350).

**Drapes, each panel independently.** Partial.
- **orison_v2_window_treatment.gd** draws two panels per window from one
  shared MultiMesh, driven by one curtain_open value and one grip (138, 142,
  238-264, 302-316).
- Missing: a value and a grip per panel.
- The saved state is exactly three values (191-206), owned by
  **orison_v2_household_state.gd** 77, so it needs a save-format change.
- The script serves every window in the building.

**Blind slat angle.** Exists: venetian slats with a tilt wand, minus 75 to 75
degrees, by hand, saved (window_treatment.gd 130, 233).

**Soap and washing hands.** Props only.
- **4B_soap_dish** is fixed geometry.
- The basin taps (**tap_prop.gd** 896-913) run water, but no wash action
  exists.
- Precedents for a short first-person hand gesture: the hose arm's steadying
  beat (**first_person_hose_arm.gd** 181-186) and the luncheonette lift.
- tap_prop is shared by every basin.

**Toothbrush and brushing.** Prop only.
- The toothbrush is merged into **4B_bath_shelf**'s static mesh.
- There is no paste, no loose brush and no action.

**Sleeping pill from the mirror cabinet.** Missing.
- The cabinet holds fixed aspirin, iodine and a razor
  (**medicine_cabinet_prop.gd** 58-60).
- A new item needs a matching MedicineItem entry in medicine_cabinets.json,
  or the native install fails (**orison_v2_native_medicine_cabinets.gd**
  62-63).
- sleeping_powder exists only as a shop item.
- **item_use.gd** "medicine" only remarks.
- **sleep_pressure_director.gd** has no hook a pill could drive.
- PRs 759/761 add a steadying-hand gesture in the sleep warning, nothing for
  cabinet items.

**Icebox and pantry, combine into a dish, eat it.** Missing for the player.
- **kitchen_larder.gd** (save key household_larders) cooks and eats for
  residents only.
- 4B gets no larder because the player is not a resident (runtime root 1674,
  2082).
- The icebox shows fixed milk, lager and a parcel (**fridge_prop.gd** 84).
- No combine, recipe or hunger system exists for the player.

**Toilet: sit, paper, flush.** Flush and seat exist; sitting and paper are
missing.
- **orison_v2_water_closet.gd** has grips for the seat, lid, handle, cistern
  cover and flush ball (143-200), saved.
- Sitting finds chairs only (**seat_gestures.gd** 55).
- **4B_toilet_roll** is fixed geometry.
- The water closet is shared by every flat.

**Tardi under the bed, with bells.** Partly there.
- Tardi already lives in the waking world, created by the runtime root (1387-1391). It spawns 0.8 m beside the player
  (**dream_critter_controller.gd** 364-376).
- **prologue_tardi_stinger.gd** 70 already stages Tardi at **4B_wake_bed**.
- Under the bed needs a spawn point and a state in
  **tardigrade_companion.gd**.
- The guide bells are created waking (1392-1395). They show only for a
  directional_assistance job (**guide_bell_director.gd** 39-50) and hide in
  scripted presentation (61), so the prologue never shows them.
- "Animate it like a Disney hero": the critter moves by shader deformation
  from a few per-creature values. There is no squash, stretch or expression
  rig yet. Precedents for cartoon timing: the hose arm and the toon avatar.

**Every object gives at least a humorous description.**
- 10 of 109 do today.
- The service-note card path exists (prop_service_wire) but most scripts never
  request their card.
- Cards need the carried set powered.
- Per the ruling, descriptions are drafted by room in Lily's and the house's
  voice and approved by her batch by batch.

## 4. What depends on leaving 4B

Nothing in the prologue leaves 4B:
- All 19 phases (**prologue_state.gd** 4-8) stay in the flat or are
  camera-only. The only room check is **F04_B_BATH**.
- The tutorial route walks bed to bath (**prologue_tutorial_route.gd**
  150-151).
- S01 is typed on the companion keyboard in 4B (**temporal_loop.gd**
  1678-1690, 1855-1878).
- "The first fare" is the typed command JUMP 1 (temporal_loop.gd 1941-1952).
  It refuses, marks the save and ends the demo (**_show_demo_end**). The demo
  never needs the door.
- First-shift work outside 4B (Lena's 2B radiator round, the 2A chirp) is
  issued only from the lobby night register or by talking to a resident.
  Maintenance requests wait for prologue_complete.

After the prologue:
- In the full game, the first lead's first step is "Go up to 6C".
- The golden playthrough walks out to 6C (**route_first_clue.gd** 180-222),
  1D and 4C (stage_deduction.gd).

So the lock must release no later than the first JUMP. Today it releases at
prologue_complete, earlier still.

## 5. What depends on the desk radio terminal

The object:
- It is **SignalTerminalProp** (signal_terminal_prop.gd, native version
  orison_v2_native_signal_terminal.gd), mounted at **F04_B_MONITOR_01** on
  **4B_terminal_desk** (runtime root 835-845).
- Vantry's carried set and the household radio **DomesticRadio_4B** are
  separate objects. No code links the carried set to the terminal.

Independent of it:
- the service-set wireless;
- broadcasts (**orison_v2_broadcast_director.gd** collects radio sets only);
- radio sales, gated on the carried set's power, not the desk;
- **CompanionSession**;
- the field slips and the loading slip;
- the prologue;
- the manual-save day-book, which needs only the desk and
  **F04_B_MONITOR_STANCE**.

The calls do not need the prop. They need:
- the desk zone **F04_B_DESK_ZONE**, built from **F04_B_TERMINAL_USE** and
  the stance;
- **CallInterface**;
- the **F04_B_MONITOR_01** anchor. It is the acoustic and conductor origin for
  case 1, the finale and the virus "high" band. The anchor's own
  set_console_stage stub absorbs the call UI's stage calls.

What breaks on a plain removal:
- Startup: **_compose_call_station** (runtime root 1630-1652) returns false
  with no terminal, and **fit_terminal** (task_lamp_installations.gd 9-16) is
  called right after the mount.
- Tests: **orison_v2_signal_terminal_test.gd** fails, and
  **orison_v2_reading_nook_test.gd** 108-135 aims at the terminal.
- Evidence:
  - The spatial manifest's MUST_PRESERVE record for the terminal mount goes
    stale.
  - The surface packet's signal_terminal frames and six owner rows expire.
  - The matrix station **flat_4b_desk** shifts.

Recommended minimal removal, keeping every owner for a possible return:
1. Stop the mount, the native_ready gate and fit_terminal.
2. Let _compose_call_station accept no terminal.
3. Keep every anchor, the desk zone, the scripts, the GLB and the fixtures.
4. Rehost or retire the terminal test, re-aim the reading-nook check, update
   the one manifest record, then recapture the surface packet and the matrix.

Do not delete signal_terminal_prop.gd: the dream furnisher's
**D05_SERVICE_RISER**, the integrated test, the prop table and hashed fixtures
use it.

With the terminal gone, the day-book can move to the middle of the desk.

## 6. Build slices

Each slice owns its files outright. Two files are touched by more than one
need:
- **orison_v2_runtime_root.gd** belongs to slice A. Any mount another slice
  needs, it asks A to add, or adds after A has merged.
- **seat_gestures.gd** belongs to slice B.

A **Door, flow and desk** (orison_v2_runtime_root.gd, door_prop.gd,
prologue_director.gd, desk_zone.gd, task_lamp_installations.gd,
orison_v2_signal_terminal_test.gd, orison_v2_reading_nook_test.gd, the spatial
manifest):
- Remove the terminal from 4B as in section 5, and re-centre the day-book.
- Show a held prompt and hold the keyhole while the door is story-held.
- Move the release point if Lily rules a later one.
- Mount the pantry, larder and Tardi hooks the other slices need.
- Recapture the surface packet and the matrix after the others land.

B **Bathroom** (tap_prop.gd wash hook, medicine_cabinet_prop.gd,
orison_v2_native_medicine_cabinets.gd, medicine_cabinets.json,
orison_v2_water_closet.gd, bath_details.gd, seat_gestures.gd, item_use.gd,
sleep_pressure_director.gd, a new bath routines script, Blender for a loose
toothbrush, a tube and a pill bottle):
- Wash hands with the soap at the basin.
- Brush teeth.
- Take a pill from the mirror cabinet, with its sleep effect.
- Sit on the toilet.
- Dispense paper.
- Keep the flush.
- Shared scripts gain 4B-scoped behaviour, so other flats stay unchanged.

C **Kitchen** (kitchen_larder.gd for a player larder, fridge_prop.gd,
stove_prop.gd, kitchen_prep_station.gd, cookbook_prop.gd, a new player meal
script, food stock in Blender):
- Real icebox and pantry contents.
- Combine them at the prep table or the stove into a dish.
- Eat it.
- Save the contents and meals.

D **Windows** (orison_v2_window_treatment.gd,
orison_v2_window_treatments.gd, orison_v2_household_state.gd):
- One value and one grip per drape panel, with a save migration.
- Keep the slat tilt.
- Decide whether this applies building-wide or to 4B only.

E **Tardi and the bells** (tardigrade_companion.gd,
dream_critter_controller.gd, prologue_tardi_stinger.gd, guide_bell.gd,
guide_bell_director.gd, the critter renderer, Blender or rig work):
- Tardi under the 4B bed, with a staged reveal.
- An expressive cartoon animation layer.
- Bells placed and ringing in 4B during the prologue.

F **Descriptions** (a new data file of 4B descriptions, the service-card
request path in the functional prop owner, the reticle or inspect presentation;
reads every slice's objects and edits none of their scripts):
- One line for every object in section 2, drafted room by room in Lily's and
  the house's voice and approved per batch.
- Wire the dormant service-wire cards.
- Decide what shows when the carried set is off.

Order:
- A's terminal removal goes first, because it frees the desk and moves
  evidence.
- B, C, D and E can run in parallel.
- F's first batch can start at once from section 2. Its later batches follow
  the objects the other slices add.

## 7. Runtime census

The composed-world walk (probe **survey_4b_probe.gd**, untracked) confirms the
start and lists every node standing in 4B's rooms, with its script, grip,
description methods and how often its script is used across the building.
Results: C:/ov/reports/prologue_survey_20261202/runtime/survey_4b_runtime.json.

The walk composed the world at 20:00 on 10 Nov 1928 and listed every scripted node
or grip area whose position falls in a 4B room. Results:

- **Start.** The probe reset the campaign without a prologue save, so the world placed the
  player on the street apron (**F01_STREET_APRON**). That is the non-prologue arrival. A
  prologue campaign goes to the 4B bed (section 1). The walk does not exercise that path.
- **Count.** 296 nodes: 284 in 4B's eight rooms (MAIN 118, KITCHEN 59, BATH 41, ALCOVE
  22, VESTIBULE 13, ALCOVE_APPROACH 12, PRIVATE_HALL 9, CLOSET 9) and 12 at the edges.
  Each part of an object is its own node, which is why this is larger than section 2's
  object count. 76 of the nodes are layout anchors (**orison_v2_semantic_anchor.gd**),
  not objects.
- **Hand targets.** 136 nodes carry one: 93 grip areas only, 14 legacy interact plus a
  manipulation target, 13 with both, 7 grip plus manipulation target, and 9 legacy
  interact with a prompt only.
- **Descriptions.** 38 nodes expose any description-like method. Almost all of them are
  only an interact prompt, which agrees with section 2's finding that few objects can
  describe themselves.
- **Shared scripts.** 142 of the nodes run a script that is also used elsewhere in the
  building. Examples: stove motion (8), light fixtures (8), switch plates (8), window
  treatments (6) and water valves (4). A change to one of these scripts reaches other
  flats unless it is scoped to 4B.

## 8. Questions for Lily

1. The door: keep releasing it at the end of the prologue, or hold it until
   the first JUMP after S01?
2. The desk without the terminal: leave it bare, add a quiet desk object, or
   centre the day-book there?
3. The dream module's copy of the terminal: keep it?
4. Tardi: how much "Disney hero"? Squash, stretch and anticipation on today's
   creature, or a new rigged animation? When does it come out from under the
   bed, and what does it do?
5. The bells: how many, where in 4B, and what do they do: ring when touched,
   or lead the player to things?
6. The sleeping pill: does taking one put Lily to sleep and start a dream? Is
   the bottle limited?
7. Cooking: which ingredients, which dishes? Does eating do anything (time,
   mood, sleep), or is it for its own sake?
8. The toilet, washing and brushing: a first-person hand gesture like the hose
   arm's, or a short cut away?
9. Drapes per panel: for every window in the building, or 4B only?
10. "Every single object": does that include walls, floor and ceiling? Do
    shared objects in other flats get the same description, or 4B only?
11. The seven legacy click/E objects in 4B (radio, wall clock, answering
    machine, letter, papers, cookbook, desk zone): move them to direct
    manipulation in this pass?
