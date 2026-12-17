# Writer's brief for a range of batches

Evidence class: **INERT**. This is the brief each batch writer works from. Everything a writer produces is **PROPOSED** copy for Lily (ruling **press_copy_drafting_20261216**).

You are revising the two in-game daily papers, the Borough Record (morning, 2¢, sober) and the Loud Speaker (evening, 1¢, puns), for the year 10 Nov 1928 to 9 Nov 1929. You only write decision files. You never edit game data and never run Godot.

## Your output

For each batch N in your range, write `distribution/showcase/reviews/press-year/batches/batchNN.json` in this worktree (`C:/PleaseRemainOnTheLine/.claude/worktrees/affectionate-benz-6271d8`). Then run:

```
python distribution/showcase/reviews/press-year/coverage.py --archive-root C:/PleaseRemainOnTheLine
```

The check must report **0 errors for your files**. Another writer's batch may be mid-write; ignore errors from files that aren't yours. `python .../dump.py N` prints every slot of batch N with its hash; read it all before deciding.

**Model batch:** `batches/batch01.json`, with `batches/batch01.md` as its rendering. Match its format, its density and the specificity of its reasons.

### JSON shape

```
{"batch": N, "status": "draft",
 "theme": "<one paragraph: the week's threads and its connected incident>",
 "notes": "<markdown: edition-time fixes, carry-overs into the next batch, names used>",
 "decisions": [
   {"slot": "<date>/<paper>/<slot>", "status": "KEEP|PROTECT|RECUT|REPLACE|ADD|CUT",
    "reason": "<specific: what this item does for the year, or why it changes>",
    "source_sha": "<hash from dump.py, required for RECUT/REPLACE>",
    "proposed": {"headline": "...", "deck": "...", "body": "..."}}]}
```

- Every slot printed by `dump.py N` needs exactly one decision.
- `proposed` keeps the slot's own shape:
  - a string for an ear or a wire;
  - headline, deck and body for a lead;
  - headline and body for a column;
  - kind, headline and body for a back column;
  - caption for a front picture.
- Budgets (checked by the script):
  - lead body 50–100 words;
  - column and back body 22–62 words;
  - lead and column headlines under 80 characters, back headlines under 90;
  - editorial 100–140 words;
  - headlines in sentence case;
  - a wire begins `LATE WIRE:`.

## How much to change

**Most slots are KEEP or PROTECT.** The year was already swept by the house rules (`design/ORISON_NEWSPAPER_HOUSE_RULES_2026-11-06.md`; read it).

A typical week has **2 to 6 changes** across its roughly 95 slots. Never replace 730 leads with the same gag. Changes come from:

1. **Edition-time slips (mandatory).**
   - The Record is on sale at 06:00, so no Record item may report as done anything that happened that morning or later that day.
   - The Speaker is on sale at 17:00, so it may not report that night's events as done.
   - Fix a slip by turning the item into a preview and moving the result to the next edition that could carry it.
   - `TIMING.md` lists heuristic hits for every date. Read each hit in your range: fix it, or keep it with a reason (for example, a wire heard at 3:52 a.m. is fine in a 06:00 paper).
   - The 24 Oct 1929 Record is an Extra printed at 1:45 p.m. Its noon events stand.
2. **One connected incident a week.** It has three parts:
   - a public account, usually the Record's;
   - a different participant's view, usually the Speaker's, a letter or an Ask-the-Operator item;
   - a detail the player can find on the playable route.

   Build it mostly by recutting or replacing weak, unthreaded items. Never displace a thread carrier.
3. **The mixed neighbourhood (plan lines 10 and 52).** Give ink residents agency, work, leisure, authorship and tastes, outside entertainment too: deliveries, trades, sport, domestic life. Never make their situation the punchline. Vary the mix across months: work, recreation, home, readers' letters, viewpoints. Rotate the emphasis between roof, street, arcade, bodega, bar and station.

Read `distribution/showcase/V4_PRESS_PLAN.md` for the year plan by season (lines 45–52) and the locks (lines 54–59).

## Canon locks (hard)

**The mist and the barrier**
- Lily, 14 Dec 2026: the whole walkable area is home to the ink residents. Never explain, label, joke about, legislate or illustrate crossing the mist. No guards, permits, boundary talk or directions for travellers.
- The checker flags mist, barrier, boundary, confinement, prisoner and ghetto as whole words. Those words don't belong in this copy at all.
- Lily, 16 Dec: a named resident may appear **anywhere in Queens**. The paper never says how they got there.

**Names**
- Only the approved names. These are the 21 featured residents and their placements, listed in `distribution/showcase/TOON_QUARTER.md` (lines 14–50), plus **Moss** (roof garden, sport) and **Cap Stan** (delivery). Use only the names assigned to your range (below), at most one or two a week, and leave many weeks with none. No daily quota.
- Never use **Nell Highline** (the papers already have Nell the ice company's mare).
- Never use **Percy Pocket** (his wall gag reads as the barrier).
- Never use **Rufus Fold** outside batches 28–29.
- No new names for ink residents. Toon performers already in canon (Mr. Bramble, the Fremont Street company) may appear only as billed performers.
- Never name an Orison resident or the building. The audit forbids "orison" and the residents' names. The building appears at most as "a reopened walk-up on the ash road".
- Never name Adela as the rider or the night man.

**Toons are real** (Bible §VIII.5.q):
- They are performers and neighbours.
- One negative records both casts.
- Sound is cheap and pictures are dear.
- Slumberland's geography and origins and toon biology stay open. Never explain them.

**Protected material**
- The 21 July 1929 Record correction, death notice and prepaid portrait advertisement, together.
- Never reconstruct the July blackout.
- Grail's 53 Saturday Editor's Chairs on Lilith.
- The WORS 1610, Hum and Listening Act carriers, which report and never explain.
- The Signal Ground Rents and Bliss rent case.
- Party Line the exchange cat.
- Adela's (Miss A. Voss's) public items.
- The eclipse as observed weather.
- The last issue stays quiet.
- Open serials stay open.
- No trial reports, case answers, spoiler headlines or retrospective omniscience.

**Style**
- 1928–29 vocabulary only. Prices in cents, Fahrenheit.
- Record: no puns, no editorials, measured facts, attribution in the second sentence (E2).
- Speaker: its joke is the last line. It never ridicules poverty and never lies about the dead (design §1 and §4).
- Picture captions: compose with hands hidden (Lily's comic guideline). Never identify an unknown face.

**Lessons from Codex's review of batch 01**
- Never add an explanatory fact the original did not have. A batch 01 preview invented a "noon gun at the Battery", which cannot start an 11 a.m. silence.
- Never guess a year for a file picture. Write "from the Record's files", not "1927", unless the source says so.

## Reasons

Each KEEP or PROTECT reason says something specific:
- the thread the item carries and where it pays off;
- or the real event and date;
- or what it gives the neighbourhood.

Bad: "Fine." Good: "Opens the Pruitt serial; its 1,912 is a fixed fact through Justice Rourke."

## Seams

- If a fix must move a fact into a batch outside your range, say so in that batch's `notes` under **Carry-over**, and in your final report.
- Read the last batch before yours, if it exists, for a carry-over into your first batch.
- **Batch 02 must take batch 01's carry-over:** the Record of 17 Nov, col2, gains Pruitt's private hearing (16 Nov, 10 a.m., Room 14, 95 minutes, back at his desk at 1 p.m.), which batch 01 turned into a preview.

## Your final report (short)

- The batches written, and the coverage result.
- Each week's incident, in one line.
- The names used, by date.
- The edition-time fixes.
- Any carry-over out of your range.
- Anything that needs Lily's ruling. Don't invent canon to avoid asking.


## Lily's ruling on resident remarks (16 Dec 2026)

**press_resident_remarks_20261216** => "Yes, short remarks in their own voice are fine; I read each one before it ships (recommended)". Residents may have short remarks of their own in the papers. Each one stays marked PROPOSED for her read. This does not license invented quotes from anyone else, who must still be sourced from the archive.
