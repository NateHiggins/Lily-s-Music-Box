# Phase A and B gaps against main, 2026-11-30

Evidence class: **INERT**

A gap table for direction order **waf82e7d1d400** ("one playable year first"). It checks each phase A and B item in
`design/ORISON_DIRECTION_PROPOSAL_2026-11-21.md` (section 5) against origin/main at 998e07526. It certifies nothing:
the verdicts come from reading code, data and tests, not from runs. File references are to that commit.

| Item | Verdict | Evidence | Gap |
|---|---|---|---|
| S01 and the first lead | built | prologue question `game/data/dialogue/prologue.json:23`; **arc.s01** with the commands slip `game/data/temporal/anchors.json:19-25`; offer and print `game/scripts/game/temporal_loop.gd:1663-1671, 1825-1857`; tests `game/tests/temporal_loop_test.gd:321-342`, `game/tests/title_continue_actual_launch_test.gd:471, 587`; PRs 447, 469 | none found |
| Ending: Borough Record correction | built | `anchors.json:74-85`; `temporal_loop.gd:1688-1691, 1730`; `temporal_loop_test.gd:600-604`; PR 448 | none found |
| Ending: last night, **M6** at 23:40, **S16** on the roof, the choice | built | `anchors.json:86-105`; `temporal_loop.gd:1734-1811`; `game/data/mystery/companion_mystery.json:839-844`; `game/scripts/game/finale_director.gd`; tests `temporal_loop_test.gd:865-900`, `game/tests/finale_director_test.gd`; PRs 448, 475, 628 | none found |
| Ending: **S15** at Photo Supplies | partly | Nadia's **nq_telling** thread `game/data/mystery/nadia_quell.json:49-60`, tested `mystery_wiring_test.gd:181-187`; PR 449 | her 9 November block in Photo Supplies is still marked proposed (`game/data/resident_schedules.json:482-484`); whether that schedule runs needs checking |
| Ending: both epilogues through box 4B | partly | both texts name 4B and print after the finale (`anchors.json:101-104`, `temporal_loop.gd:1709-1716`) | no mail is placed in the 4B box at the ending; it lives only in the printed text |
| **M1**-**M6** as received copies tied to deductions | partly | `received_copy` `temporal_loop.gd:1358`, `_attend_copies` `:1325-1356`; wording `anchors.json:26-31, 94`; tests `temporal_loop_test.gd:876, 938-951`; PR 450 | copies fire on place and date, not on deductions; which deduction carries which copy is a design choice (the wording exists) |
| RELEASED slips | built | 15 release rows `anchors.json:33-48`; `_attend_releases` `temporal_loop.gd:1362-1393`; tests `temporal_loop_test.gd:959-1010`; first rows with S15 (PR 449), extended in PRs 451, 477 | none found |
| Anchors **B01** (her window) and **B02** (the roof, 11 July) | built, other ids | **owen_window** `anchors.json:970-990`; **july_roof** `anchors.json:991-1011`, opened from the key book `temporal_loop.gd:1502-1512`; PRs 466, 468 | not checked: whether Adela's treatment lines for both visits are wired |
| 19 July rescue to 21:01, **O2** in the key book | built | rescue block `anchors.json:50-75`; `go_friday` `temporal_loop.gd:1418-1444`, `_close_evening` `:1472-1497`; tests `temporal_loop_test.gd:183-230, 843-855`, `adela_friday_witness_test.gd`; PRs 452, 470 | the evening reruns by calendar, beside the anchor rerun path rather than through it |
| Golden playthrough | built (this PR) | **GoldenPlaythrough** in `game/tests/golden/`: five lane stages, each under the 1,500 s ceiling, handed on by the native save and the real title CONTINUE. **golden_opening** (`GoldenOpening.tscn`): fresh Begin, the whole prologue, S01 and LEADS, tea filed, the second clue and the first deduction. **golden_middle**: notebook, drama, button. **golden_late**: duplicate, drain, bench, plate, box to the closed case. **golden_finished**: LAST, the roof, M6, the 23:57 choice kept, the line sent, the finale, the finished epilogue, its letter in box 4B. **golden_left** (`GoldenResume.tscn` for all four): CONTINUE from that 23:57 checkpoint, the keyboard left alone, the finale, the left epilogue, no letter. Each writes a schema-2 runtime_contract with its input and output save sha256 and the dream seed; `tools/check_golden_lineage.py` confirms one lineage. Built from the 11-29 uninterrupted run (`C:/ov/reports/title_campaign_chain_20261122/uninterrupted_full_main_16/REPORT.md`). | scripted input and fixture-positioned clocks and allowance days, not human pacing; 8 physics steps a frame for the harness only; each continued stage first walks the authored 4B route from the bed, which the one-session run never needed |
| Access sweep per lead's hour | built (this PR) | rerun rewind of one door and one lamp (`v2_loop_stage_test.gd:205-221`); drain clue within reach (`clue_carriers_route_test.gd:69-83`, PR 454); a trade-log carrier (PR 455); hosts and doors for three anchors (`loop_performance_world_test.gd:122-150`) | closed by **V2AccessSweepTest** in this PR (`game/tests/v2_access_sweep_test.gd`): in the V2 world, every lead in tree order at its hour, its flat's entry door (unlocked, the player's key, or a tenant home), every object answering the hand from a clear standing place inside the flat, and the evidence within standing reach, then taken, pinned and strung; 218 checks, 0 failures, about 200 s. Still open: the walks to each flat (route suites) and Continue between leads |

## Candidates for the next piece (no new canon)

1. **Access sweep test**: built in this PR as **V2AccessSweepTest**.
2. **Golden playthrough**: built in the follow-up PR as **GoldenPlaythrough**.

Filed as rulings for Lily on 2026-11-30: which deduction carries each of **M1**-**M5**
(**copies_by_deduction_20261130**), whether the ending places mail in box 4B (**ending_4b_mail_20261130**), and whether
Nadia's 9 November Photo Supplies block becomes canon (**s15_photo_supplies_20261130**).
