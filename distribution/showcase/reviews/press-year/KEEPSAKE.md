# Worth a penny, worth keeping: an internal editing round (PROPOSED)

Evidence class: **INERT**. This is an editorial proposal for Lily, and every line of copy in it is PROPOSED. Nothing here is game data.

Lily, 17 Dec 2026: "do an internal round of editing of the newspaper, we want a reason for someone to not just want to read it but buy it and look at it later, lean into the new toon world paradigm."

## What the game already gives us

- **Buying:** the Record costs 2¢ at 06:00 and the Speaker 1¢ at 17:00 (`news_desk.gd`). Every copy bought is kept in the carpetbag (`archives`) and can be reopened.
- **Keeping:** keeping costs the player nothing. What is missing is a reason to go back to an old copy.
- **Page furniture:** a front page with a lead, three columns and a late wire on every day. A back page on Fridays only, mostly the Record's. Sunday pictures and a Sunday cartoon. A weekly photo drama. The Night Edition souvenir, which already prints toon-world gag news ("NINE CLOCKS WALK OUT").
- **The quarter:** 21 featured residents and 24 neighbours, each with a home, a shift and a touch that answers. A player can only learn those from walking about. The paper could tell them.

## The idea

The papers become the quarter's **field guide, puzzle book and serial**, in the voices they already have:

- The **Loud Speaker** (evening, puns, joke last) carries the toon world openly: things that answer back, neighbours at work, a riddle every evening.
- The **Borough Record** (morning, sober, no puns) prints the toon world with a straight face, in its Lost and Found. A sober paper reporting a lost shadow is funnier than a comic paper doing it.
- Everything printed points at **something a player can go and find or touch** in the walkable quarter. A copy kept in the carpetbag is then useful later: it says who is where, when, and how to say good morning.
- Three reasons to buy the next paper: tomorrow's answer, the next sighting of a serial, the next card in the set.

**Limits, unchanged:**
- Nothing explains, names, jokes about or pictures the edge of the quarter. No direction of travel is printed for any toon or toon possession.
- Residents are named only by the approved names, at most once a week each.
- The resident is always "Moss of the roof garden", never "Mr. Moss".
- No Nell Highline (she clashes with the ice company's mare) and no Percy Pocket (his wall gag).
- No resident appears in the protected stretch, 13 Jul – 1 Aug.
- The supporting neighbours stay unnamed.
- Edition-time rules apply to every item.
- Residents' own short remarks are allowed (Lily, **press_resident_remarks_20261216**).

## Four features

These are recurring features, not a quota: each runs when there is something worth printing.

| Feature | Paper and place | Length | Rhythm | Why buy it, why keep it |
| --- | --- | --- | --- | --- |
| **Around the Corner** | Speaker front, a small box under the wire | up to 50 words | about three a week | A toon-world item about something real and touchable in the quarter: the plates that sort themselves, the streetcar that kneels. A kept copy is a list of things to find. |
| **Tomorrow's Answer** | Speaker front, two lines under the Corner | riddle up to 25 words; answer up to 25 | daily | Today's riddle, plus the answer to yesterday's. Every answer is a place or a neighbour in the quarter, so the answers add up to a guide. To check your guess you buy the next paper. |
| **Lost and Found** | Record front, one boxed line above the wire | up to 35 words | about twice a week | A straight-faced notice of a toon loss: a shadow, a hat that left its owner, a hiccup. Some run as serials, with sightings at real, findable spots. |
| **Meet the Neighbours** | Speaker, Fridays: a numbered card, 20 in the set | up to 70 words, plus a plate when one is shot | about every second Friday | Each card gives home, hours, "how to say good morning" (the resident's touch, in reader's words) and one remark. The set is completed on 8 Nov 1929 with a printed checklist. This is the reason to keep every Friday Speaker. |

### Runtime this needs (Codex's call)

All four need new reader fields. I've changed no game data.
- `speaker.corner` `{headline, body}`: a box on the Speaker front.
- `speaker.riddle` `{ask, answer}`, where `answer` answers the previous day's `ask`. Two lines on the Speaker front.
- `record.notice` `{body}`: one boxed line on the Record front.
- `speaker.card` `{no, title, residents:[{name, home, hours, greeting, says}]}`, with an optional plate through the existing `features` table (treatment `halftone`, only when a real negative exists). Needs a Friday back page for the Speaker, or a card box on its front.
- Optional, world-side: one black derby hat placed at each sighting in the "hat" serial below, moved on the dates the Record prints them. If it isn't built, the serial still reads as news.
- Optional, carpetbag-side: a "clippings" view listing kept cards and answers. Not required: kept copies already reopen.

## The first week, drafted: Saturday 10 – Friday 16 November 1928

Each item below has been checked against the edition-time rule and the house word lists.

### Around the Corner (Speaker)

**Sat 10 Nov.** *Two clocks, one opinion*
> Two clocks in a shop window on the arcade side lost a beat apiece this week, both on the same tick. They have been wound by hand and spoken to severely. They now keep perfect time, and are not speaking to each other.

**Sun 11 Nov.** *Two minutes off the shelf*
> At eleven this morning, for two whole minutes, the Arcade luncheonette's three plates did not shuffle once. They have sorted themselves into size order at every noon rush since the Arcade opened, smallest on top. The counterman noticed. He says they knew.

**Tue 13 Nov.** *The car that kneels*
> The streetcar that rests at the inner Forty-first Avenue stop kneels for its step, and has done so this week for every passenger but one, a gentleman in spats who said he could manage. He could not. The car waited for him anyway.

**Thu 15 Nov.** *Off duty, on the ball*
> Two policemen, off duty and very round, took their coffee at the Last Cup this week and caught every saucer that rolled off the counter, eleven in all. Neither has made an arrest. The saucers were released with a warning.

### Tomorrow's Answer (Speaker)

| Date | Riddle | Answer, printed the next evening |
| --- | --- | --- |
| Sat 10 | What has two hands and a face, is never late for work, and never leaves the window? | A clock in a shop window. There are two on the arcade side, and they disagree on the details. |
| Sun 11 | What climbs to the roof at five in the morning with a pocketful of washers, and comes down with none? | Mr. Kip Washer, the tank mender. He says yesterday's was too easy. |
| Mon 12 | I am punched every morning and never once hit back. What am I? | A streetcar ticket, at the inner Forty-first Avenue stop. Ask the conductor about the one that jammed. |
| Tue 13 | What has a hem, two sleeves and a waist, and goes out every night without its owner? | An evening dress in the Arcade window. A fresh one goes up at three. |
| Wed 14 | What has four legs, one of them short, and is never asked to dance? | A bar stool. There is always one, at the quiet end of the bar. |
| Thu 15 | What is black and white and read all over the stoop by six? | This paper, on the news stoop. Tomorrow, meet the two who put it there. |
| Fri 16 | What weighs nothing going home and a great deal coming out? | An ice basket. Ask anyone on the inner pavement. (Answered Sat 17.) |

### Lost and Found (Record)

**Sat 10 Nov.**
> Found: one shadow, gentleman's, medium, near the Arcade steps at dusk on Thursday. Answers to a whistle. Apply at News & Cigars.

**Mon 12 Nov.** This starts the serial "the hat".
> Lost: one hat, derby, black, size 7, on Jackson Avenue on Saturday, when it left its owner. Last seen going round a corner of its own accord. Reward for news of it, not for the hat.

**Tue 13 Nov.**
> The shadow found near the Arcade steps has been claimed. The claimant was asked to stand in the light, and did. It fitted.

**Thu 15 Nov.**
> Hat: sighted on Tuesday on the bodega awning, upside down and full of rain. The owner asks that it be left to dry.

**Fri 16 Nov.**
> Hat: sighted on Thursday at five in the morning on the platform of a roof tank. The mender put a washer in it for safekeeping.

### Meet the Neighbours, No. 1 (Speaker, Fri 16 Nov)

> **MEET THE NEIGHBOURS • No. 1 of 20**
> **The two who put this paper in your hand**
>
> **Miss Sylvie Loop.** At home: the attic dormer over Night Edition. At work: the news stoop, four till nine in the morning, folding the bundles. Good morning: lift the twine loop and watch her whiskers follow it. She says: "A paper folded right reads itself."
>
> **Mr. Nibs Kiln.** At home: the little window over the bindery at Spine & Son. At work: the same stoop, five till eight, bringing the paperweights. Good morning: tap the empty brick cradle, but only when Miss Loop is there. He says nothing, and throws underarm. Miss Loop does not mind.

Card body: 89 words across two residents. Single cards stay within 70. Plate: optional. A posed sitting at the stoop would suit (see PICTURES.md rules).

## The year at a glance

### Meet the Neighbours: the set of 20

Each card is placed near that resident's story in the revised year, so the card and the story reward each other.

| No. | Friday | Resident(s) | Near the story of |
| ---: | --- | --- | --- |
| 1 | 16 Nov 1928 | Sylvie Loop and Nibs Kiln | the news stoop itself |
| 2 | 30 Nov | Bram Clover | the Thanksgiving cranberry jars, 29 Nov |
| 3 | 14 Dec | Orlo Ream | his record of the stoop at five, 14 Dec |
| 4 | 28 Dec | Ivor Rivet | the Christmas bill, 22–24 Dec |
| 5 | 11 Jan 1929 | Sol Pendle | the thaw, 8 Jan |
| 6 | 25 Jan | Doc Latch | the valve famine, January |
| 7 | 8 Feb | Della Pleat | the dress suits, 28 Jan |
| 8 | 22 Feb | Skip Punch | the conductor's punch (a card first; his story follows on 31 Mar) |
| 9 | 15 Mar | Kit Coil | the carters' stoppage, same day |
| 10 | 29 Mar | Quill Trace | the palm crate, 25 Mar |
| 11 | 12 Apr | Mabel Glint | the shoe bench, 14 Apr |
| 12 | 26 Apr | Arlo Blot | the bodega window |
| 13 | 10 May | Cap Stan | the evening bundle and the rain (his letter in the foldout) |
| 14 | 31 May | Rufus Fold | after the twelve cups, 24–26 May |
| 15 | 14 Jun | Pip Tread | the tap lessons, 13 Jun |
| 16 | 28 Jun | Kip Washer | the roof sleepers, 23 Jun |
| 17 | 12 Jul | Delia Plume | the first thunderclap, 12 Jul (the last card before the protected stretch) |
| 18 | 9 Aug | Scuff | the storm brushes, 7 Aug |
| 19 | 23 Aug | Moss of the roof garden | the standings on the water tank |
| 20 | 13 Sep | Rafe Splice | the first cold night's stools, 13 Sep |
| Set | 8 Nov 1929 | The checklist | All twenty, numbered, with "Tick the ones you have." The year's last Friday. |

### Serials and banks

- **The hat (Record Lost and Found):** lost 12 Nov 1928. About one sighting a fortnight, always at a spot inside the quarter that a player can stand at, chosen with Codex from what is built (the bodega awning and the roof tank are the first two). It is found on **Sat 9 Nov 1929**, in the last Record of the year: "Hat: returned. It was on its owner's head. He had not looked." No sightings fall between 13 Jul and 1 Aug.
- **Around the Corner bank:** one item per supporting neighbour, never naming them, spread over the year. Already drafted for later weeks:
  - **The barnyard players.** "Two barnyard players in the tank loft answer the washing line at dawn: pluck it once and get two notes back, a hen's and a rooster's. The tank mender asks that it be plucked gently. The hen has an early start."
  - **The practice upright.** "The practice piano asleep against the side wall at the bar woke last night for one key. A customer leaned on middle C. The piano said it back, quietly, and went to sleep again. The band has asked for the same courtesy."
  - **The projection loft.** "Two skeletons in the Arcade's projection loft tap a reel back if you tap it first. The projectionist calls them his best audience. They never cough, and they stay to the end, which in their case is a long time."
  - Still to write: the rooftop bath, the flappers on the gallery tiles, the coat-check skeletons, the radio-shop musicians, the captain's crates.
- **Tomorrow's Answer:** 365 riddles, each answer a place, a thing or a neighbour in the quarter. The first week is drafted above; the rest is written week by week with the batches.

## What this changes in the batches

Nothing yet. These are new slots, not edits to existing ones. If Lily approves the idea and Codex can give the reader the four fields, I'll draft them week by week into the existing batch files as ADD slots (`speaker/corner`, `speaker/riddle`, `record/notice`, `speaker/card`), held to the same checker and edition-time rule.
