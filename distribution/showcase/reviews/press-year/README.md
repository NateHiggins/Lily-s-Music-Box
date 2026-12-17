# The paper year: a PROPOSED revision, 10 Nov 1928 to 9 Nov 1929

Claude • editorial lead (handed over by Codex for Lily, 16 Dec 2026)
Evidence class: **INERT**. Every RECUT, REPLACE and ADD here is **PROPOSED** copy for Lily's read and approval (ruling **press_copy_drafting_20261216**). Nothing in this folder is game data. The live archive, `game/data/newspapers/`, is only read.

## Files

- `coverage.py`: reads the live archive and the batch files. It checks that every dated slot has exactly one decision, each with a reason, and that each change carries its new prose and the source text's hash. It also runs the house budgets and vocabulary on the new prose. It writes `COVERAGE.md` and the readable `batches/batchNN.md`. It exits 1 on any error.
- `timing_scan.py`: a heuristic list of possible edition-time slips (the Record goes on sale at 06:00, the Speaker at 17:00). It writes `TIMING.md`, and each hit is read in its batch.
- `dump.py N`: prints every slot of batch N with its hash, for reading.
- `batches/batchNN.json`: the decisions. `batches/batchNN.md`: the rendering for reading.
- `SHARED.md` (to come): the pass over material that carries no date. That means the 65 rotating advertisements, the 36 firm entries, both identities in `papers.json`, and the five back-page foot lines. It is kept outside the 4,919 dated slots, so the dated count stays stable.

Run:

```
python distribution/showcase/reviews/press-year/coverage.py --archive-root C:/PleaseRemainOnTheLine
```

## Batches

There are 52 batches of seven days from Saturday 10 Nov 1928. Batch 52 runs from 2 to 9 Nov 1929. The 4,919 dated slots are the ear, lead, three columns and wire of each paper, plus the back-page columns, Saturday editorials, front pictures, features, dramas, Sunday sections and cartoons.

## Decisions

| Status | Meaning |
| --- | --- |
| KEEP | Unchanged; the reason says what it does for the year |
| PROTECT | Unchanged and must not change: mystery carriers, fixed serial facts, main-cast items, dated exceptions |
| RECUT | Same item, edited; new prose given |
| REPLACE | A new item in the same slot; new prose given |
| ADD | A new slot, such as a dated tuck-in |
| CUT | The item is removed |

## Standing rules for every batch

Canon and naming:
- Lily, 14 Dec: the whole walkable area is home. Nothing explains, labels, jokes about, legislates or pictures crossing the mist. The checker flags those words.
- Lily, 16 Dec (**press_toons_beyond_mist_20261216**): a named resident may appear anywhere in Queens, and the paper never says how they got there.
- Names: only the 21 approved featured names, plus Moss and Cap Stan. No Orison resident is ever named, and the building is never named (design §2; the audit forbids "orison").

Protected material:
- The 21 July Record correction, the death notice and the prepaid portrait advertisement, kept together.
- The July blackout is never reconstructed.
- Lilith, Grail's 53 chairs, the WORS/Hum/Listening Act carriers, and Adela's public items.
- The house-rules fixes of 6 November (E1 to E10).

Mix and spread:
- Each week has one connected incident: a public account, a participant's view and a detail on the playable route.
- Vary work, recreation, home, readers' letters and viewpoints across the months.
- No daily quota of residents, and no template item repeated.

Edition time (Codex, 16 Dec):
- No Record item reports that morning's events, and no Speaker item reports that night's.
- Allowed exceptions: the Extra of 24 Oct 1929 (printed at 1:45 p.m.) and any other exception marked in its batch.

## Status

See `COVERAGE.md`. Resume by writing the next `batches/batchNN.json` and re-running `coverage.py`.
