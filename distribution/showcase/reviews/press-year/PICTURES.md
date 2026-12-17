# In-game photographs of the toon residents: shoot list (PROPOSED)

Evidence class: **INERT**. This is a review proposal for Lily. Nothing here is game data.

Lily asked (via Codex, 16 Dec 2026) for real in-game photographs of the toon residents in the papers. Each picture below goes with a story already in the year's revision. They are spread across the year instead of forming a roster of every resident. Codex owns the in-engine proof, the negatives and any asset; this file names no asset path.

**Rules for every picture:**
- Use a solo negative with no HUD, at the hour the story gives.
- Shoot only what the scene can show: the resident and the one prop or place from their route detail.
- Never stage a claim of contact. If a hand, shoe or tool and a prop touch in the story, they must read as separate silhouettes in the frame.
- Test each caption against the negative. Keep a date, setting or prop only if it is visible; cut the rest.
- The photograph runs in a paper sold after the hour it was taken: an evening picture runs in the next day's Speaker or later, a morning picture in the same evening's Speaker at the earliest.
- Candid or sitting: if the scene does not show the promised piece of business, change the caption, credit a sitting ("Posed for the Speaker"), or leave the plate out. A posed portrait never claims the act itself.
- Each feature slot carries `treatment: halftone` only; shoot status, shoot list and the no-plate rule live in a separate `review` field.
- A feature without a plate cannot print its own fallback. If no usable negative exists, the story's copy runs alone and the slot stays empty.
- Avoid the protected stretch (13 Jul – 1 Aug), the mystery loci (the roofs as unrecorded, the ash-road walk-up) and the mist line. No picture shows the edge of the walkable quarter.

| # | Paper and slot | Story it goes with | Negative | Draft caption (test against the frame) |
| --- | --- | --- | --- | --- |
| 1 | Speaker, Thu 15 Nov 1928, feature (empty) | 14 Nov, Rafe Splice hired at Whitestone, mends stools after dark (batch 01) | **Internal proof exists (Codex, 16 Dec):** a posed editorial portrait at the counter, Wed 14 Nov 21:00; the NPC moved for the picture only and put back; stool, a second resident and a seated human patron in one exposure. Candid wing angles rejected (stage equipment across him). | THE SECOND SHIFT. Mr. Rafe Splice, one of the hundred and forty hired at Whitestone, mends stools after dark. Posed for the Speaker on Wednesday. |
| 2 | Speaker, Tue 8 Jan 1929, feature (empty) | 8 Jan, the thaw sends Sol Pendle back out onto his stoop (batch 09) | Borrowed Time's stoop, Mon 7 Jan, between 11:00 and 17:00. Sol with his tools; the stopped pendulum in frame. | OPEN AIR REPAIRS. Mr. Sol Pendle on his stoop, Long Island City, Monday afternoon. |
| 3 | Speaker, Fri 15 Mar 1929, feature (empty) | 15 Mar, the carters' stoppage; Kit Coil carries Polar Ice's empty baskets (batch 18) | The inner pavement outside Polar Ice, Thu 14 Mar, between 08:00 and 12:00. Kit with a basket; no wagon needed. | THE BASKETS GO HOME. Mr. Kit Coil on the Polar Ice round, Thursday morning. |
| 4 | Speaker, Thu 13 Jun 1929, feature (empty) | 13 Jun, Ask the Operator sends the children to Pip Tread's tap lessons (batch 31) | Beside the arcade machines, Wed 12 Jun, between 14:00 and 20:00. Pip mid-step on the sprung board; the cabinet inputs clear. | TWO TILL EIGHT. Mr. Pip Tread beside the arcade machines, Wednesday. |
| 5 | Speaker, Fri 2 Aug 1929, feature (empty) | 2 Aug, follow-up to Nibs Kiln bricking the Zeppelin bundles (batch 38) | The shared Long Island City news stoop in the street (Nibs at about (117.7, 65.6), not the Arcade counter), Fri 2 Aug, between 05:00 and 08:00, after the protected range. A follow-up, not yesterday's Zeppelin bundles. | HELD DOWN. Mr. Nibs Kiln on his morning round at the Long Island City news stoop, Friday. |
| 6 | Speaker, Thu 19 Sep 1929, feature (empty) | 19 Sep, Scuff brings the Arcade's brushes home black with coal dust (batch 45) | The bodega threshold, Wed 18 Sep, between 09:00 and 16:00. Scuff with a brush laid parallel to the threshold. | COAL WEATHER. Scuff at the bodega threshold, Wednesday. |

**Not proposed:**
- April's shoe bench (Mabel Glint, 14 Apr): that Sunday already carries the Brown Section and the cartoon.
- July: protected stretch.
- The 25 May cups stills: they are posed by Speaker players and stay drawings.

Picture 1 is also logged in `batches/batch01.json` as the ADD slot `1928-11-15/speaker/feature`, with its shoot list and fallback. Lily approved the list on 16 Dec. Pictures 2–6 are logged as ADD feature slots in batches 09, 18, 31, 38 and 45.
