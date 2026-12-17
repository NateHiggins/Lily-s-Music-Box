# Brief for the souvenir writers (second revision)

Evidence class: **INERT**.

You are drafting a week-by-week souvenir layer into an already-reviewed revision of a game's two 1929 newspapers.

- Every line you write is PROPOSED copy for Lily, who owns the game. Lily reads every line herself.
- Do not edit game data.
- Do not run Godot.
- Send no messages to anyone but me.
- Edit only your own batch files.
- Keep scratch scripts in `<local-scratch>/<your range>/`.

## Read first, in this order

All in `press-year/` unless a path is given.
1. **SPINE.md:** the plan. The papers' temperaments, the threads and their batch beats, the features, the hooks, the horror rule and the standing rules.
2. **CALENDAR.md:** your batches' fixed features by date.
3. **SERIALS.md:** the chapter beats for your Tuesdays.
4. **The exemplar week:** run `python dump.py 1`, then read every ADD in `batches/batch01.json` and its `ledger`, `hooks`, `photos` and `verify` lists. Match that standard and that JSON shape exactly.
5. **BRIEF.md:** the house rules, edition-time rule, canon locks and names. Read KEEPSAKE.md for the card calendar.
6. **`C:/PleaseRemainOnTheLine/distribution/showcase/TOON_QUARTER.md`, lines 1–66:** every resident's home, shift and touch, and the supporting neighbours.
7. **Your batches:** run `python dump.py N`. These are the existing papers and decisions.

## What you write in each batch file

Add new decisions with `"status": "ADD"` and slot ids `DATE/paper/part`. The parts are:

| Paper | Parts |
| --- | --- |
| Speaker | `riddle`, `corner`, `inkwell`, `advice`, `serial`, `strip`, `card`, `stars`, `recipe`, `map`, `crossword`, `interview`, `letter` |
| Record | `notice`, `inkaffairs` |

- **Shapes:** copy batch01's shapes.
- **`riddle`:**
  - **Daily.** `ask` is today's riddle. `answer` answers yesterday's ask.
  - **First date of your range:** omit `answer`. I fill it at the seam.
  - **Last riddle of your range:** add a ledger entry `{"thread":"riddles","kind":"plant","fact":"answer due DATE: …"}`.
  - **Answers are places.** Every answer names a place, a thing or a neighbour a player can find in the quarter, per TOON_QUARTER. Vary the forms: riddles, rebuses in words, "who am I".
- **`corner`:** about three a week. A toon-world item about something real and touchable, mostly the unnamed supporting neighbours. Up to 50 words. Each points at a different thing; no thing twice a month.
- **`notice`:** about two a week, in the Record. Up to 35 words, sober and straight-faced. Carry the hat and shadow serials on SPINE's schedule. Other toon losses and finds are welcome.
- **Calendar features** (CALENDAR.md): Ink Affairs, Ink Well, Dear Doc Latch, serial chapters, strips, stars, recipes, maps, crosswords, cards and special numbers.
  - **Crossword:** a 5×5 `grid` of five strings, with `#` for a block. Give `across` and `down` lists of `{"n":1,"clue":"…","answer":"WORD"}`. The checker requires every word of 2+ letters in the grid to be clued, and nothing else. Include the previous month's `solution` as text.
  - **Strip:** three panels `{staging, lettering}`, staged with hands out of frame or hidden. Continuity at the news stoop with Sylvie Loop and Nibs Kiln.
  - **Card:** shape as in batch01. One resident; home, hours, greeting (the touch in reader's words) and "says". Complete alone.
- **Thread beats:** carry every SPINE section 2 beat that falls in your batches. Keep the facts consistent with the ledger.
- **Celebrities:** give the residents careers, reviews, interviews, letters, gossip and rivalries.
  - A resident is named at most twice a week across both papers, approved names only.
  - Never use Nell Highline or Percy Pocket.
  - Moss is always "Moss of the roof garden". Supporting neighbours stay unnamed.
- **The feud:** one paired Record/Speaker flashpoint a month where SPINE puts it. The Record says "an evening paper" and never names the Speaker.
- **Replacing old items:** you may REPLACE at most two generic, non-protected KEEP items a week, when the old item has no reason to exist (interchangeable filler), with toon journalism: an interview, a letter, a cartoon-physics report, a review. Set `source_sha` with `coverage.sha(old)` and say in the reason why the old item had to go.
  - Never touch PROTECT items.
  - Never touch Party Line, WORS, the Hum, the rent case, Adela/Miss A. Voss, Grail's editorials, lien notices or Byrd.
- **Lists in the batch file:**
  - `ledger`: every plant, beat, payoff and correction.
  - `hooks`: gameplay proposals, kept out of the copy.
  - `photos`: shoot requirements for any plate. Real negatives only, at most one `features` plate per paper and date.
  - `verify`: anything Codex must check in play.
  - Also add a short line to `notes`.

## Hard rules

- **Edition time:** the Record goes on sale at 06:00 and may report nothing at or after 06:00 that day. The Speaker goes on sale at 17:00 and may report nothing at or after 17:00. There is no later edition.
- **The line:** nothing explains, names, jokes about, pictures or locates the line around the quarter, or who keeps it. No toon or toon possession is placed beyond the quarter. No direction of travel is given for anything that leaves.
- **The darkness** only through omission, euphemism, economics and discrepancy.
- **The protected stretch, 13 Jul – 1 Aug:** no names, no new features beyond the daily riddle, plain corners and the serial notice. No jokes near the deaths.
- **No sheet music and no lyrics.** Never write in "the animator" of a toon; toons are real performers.
- **No promises in copy:** copy never promises an interaction the game lacks. A coupon, hunt or penny lives only in `hooks`.
- **Quality:**
  - No repeated headline templates.
  - At most one pun a paragraph in the Speaker, none in the Record.
  - No interchangeable anecdotes and no generic historical filler. Every item needs a reason to exist.
  - The Record is meticulous and oblivious; the Speaker is irreverent and intimate.
- **Checker:** never change a word only to satisfy it. It matches whole words. "Barrier" with a capital B is Byrd's.
- **Before you finish:** run `python coverage.py --archive-root C:/PleaseRemainOnTheLine`. It must show 0 errors in your files.

## Report back (concise)

- Counts per batch.
- Thread beats carried, with dates.
- Names used, with dates.
- Replacements made, and why.
- Your last riddle and its answer.
- Anything for Lily's or Codex's decision.
