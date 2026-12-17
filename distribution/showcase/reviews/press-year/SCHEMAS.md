# Slot schemas for the souvenir papers

Evidence class: **INERT**. Real examples from the batches, one per field shape, for Codex's reader. Decision-level `art` (artist brief) and `layout` (type-size request) are never printed. In a strip only `lettering` prints; `staging` is the artist's brief. A riddle's `answer` is omitted only on 10 Nov 1928. Card shapes: a resident card (`residents`), the Christmas ornament (`kind`, `front`, `back`, `cut`), and the 8 Nov 1929 checklist (`checklist`).

## record.feature

Keys used: caption, date, paper, treatment

`1929-11-09/record/feature`:

```json
{
 "paper": "record",
 "date": "1929-11-09",
 "treatment": "halftone",
 "caption": "The news stoop at a quarter past five yesterday morning, with the morning bundles and the two who fold and weight them."
}
```

## record.front

Keys used: caption, date, form, image, paper, treatment

`1929-07-03/record/front`:

```json
{
 "paper": "record",
 "date": "1929-07-03",
 "form": "column",
 "treatment": "halftone",
 "caption": "At an Elmhurst door on the first day of the inspection.",
 "image": "res://assets/ui/newspaper/pictures/f_inspectors.webp"
}
```

## record.inkaffairs

Keys used: body, headline

`1928-11-12/record/inkaffairs`:

```json
{
 "headline": "Underwriters to exclude 'members detachable at will'",
 "body": "The Queens Mutual Casualty Company has notified its agents that policies written after December 1 will exclude 'any member detachable at the will of the insured,' including ears, tails and, in one stated case, a head. The company states that claims of this class rose from two last year to forty-one this year, 'the borough's population having changed in character.' Agents are to ask applicants to demonstrate."
}
```

## record.notice

Keys used: body

`1928-11-10/record/notice`:

```json
{
 "body": "Found: one shadow, gentleman's, medium, near the Arcade steps at dusk on Thursday. Answers to a whistle. Apply at News & Cigars."
}
```

## record.tradeslip

Keys used: body, headline

`1929-05-25/record/tradeslip`:

```json
{
 "headline": "Wanted: relief property hand, motion picture studio, Astoria",
 "body": "Saturdays and Sundays from 7 a.m., 4 dollars a day. Must lift, carry and count. Apply at the side gate with a reference. No telephone calls."
}
```

## speaker.advice

Keys used: answer, headline, letter

`1928-11-14/speaker/advice`:

```json
{
 "headline": "Dear Doc Latch",
 "letter": "Dear Doc Latch, my left ear arrives at the luncheonette a full second before the rest of me, and orders. The counterman serves it. Am I to pay twice? PUNCTUAL, ARCADE SIDE",
 "answer": "Dear Punctual, pay once and tip the ear. An early ear is a sign of appetite, not illness. Tie a ribbon round it on weekdays so it can be recognised, and if it ever arrives after you, see me at the pharmacy worktop before one. D. L."
}
```

## speaker.card

Keys used: back, checklist, cut, front, kind, no, of, residents, says, title

`1928-11-16/speaker/card`:

```json
{
 "no": 1,
 "of": 20,
 "title": "The two who put this paper in your hand",
 "residents": [
  {
   "name": "Miss Sylvie Loop",
   "home": "the attic dormer over Night Edition",
   "hours": "the news stoop, four till nine in the morning, folding the bundles",
   "greeting": "lift the twine loop and watch her whiskers follow it",
   "says": "A paper folded right reads itself."
  },
  {
   "name": "Mr. Nibs Kiln",
   "home": "the little window over the bindery at Spine & Son",
   "hours": "the same stoop, five till eight, bringing the paperweights",
   "greeting": "tap the empty brick cradle, but only when Miss Loop is there",
   "says": "Nothing. He throws underarm. Miss Loop does not mind."
  }
 ]
}
```

`1928-12-24/speaker/card`:

```json
{
 "title": "The Christmas Number's ornament: the stoop heart",
 "kind": "ornament",
 "front": "A heart of twine, folded the way it is folded at the news stoop every morning, round a small brick, with a loop at the top.",
 "back": "From the Speaker, the stoop and the cat who ties it: a merry Christmas to every reader who folds us, and to the one who throws underarm.",
 "cut": "Cut on the heavy line. Fold on the dotted one. The loop is for the tree. The brick is drawn, not included."
}
```

Not printed:

```json
{
 "art": "One printed card in the paper: a twine heart round a small brick, a loop at the top, a heavy cutting line and a dotted fold line; no figures, no hands. The front and back texts set as type beside it."
}
```

`1929-11-08/speaker/card`:

```json
{
 "no": "Set",
 "of": 20,
 "title": "Meet the Neighbours: the set of twenty",
 "checklist": [
  {
   "no": 1,
   "name": "Sylvie Loop and Nibs Kiln",
   "ran": "16 Nov 1928"
  },
  {
   "no": 2,
   "name": "Bram Clover",
   "ran": "30 Nov 1928"
  },
  {
   "no": 3,
   "name": "Orlo Ream",
   "ran": "14 Dec 1928"
  },
  {
   "no": 4,
   "name": "Ivor Rivet",
   "ran": "28 Dec 1928"
  },
  {
   "no": 5,
   "name": "Sol Pendle",
   "ran": "11 Jan 1929"
  },
  {
   "no": 6,
   "name": "Doc Latch",
   "ran": "25 Jan 1929"
  },
  {
   "no": 7,
   "name": "Della Pleat",
   "ran": "8 Feb 1929"
  },
  {
   "no": 8,
   "name": "Skip Punch",
   "ran": "22 Feb 1929"
  },
  {
   "no": 9,
   "name": "Kit Coil",
   "ran": "15 Mar 1929"
  },
  {
   "no": 10,
   "name": "Quill Trace",
   "ran": "29 Mar 1929"
  },
  {
   "no": 11,
   "name": "Mabel Glint",
   "ran": "12 Apr 1929"
  },
  {
   "no": 12,
   "name": "Arlo Blot",
   "ran": "26 Apr 1929"
  },
  {
   "no": 13,
   "name": "Cap Stan",
   "ran": "10 May 1929"
  },
  {
   "no": 14,
   "name": "Rufus Fold",
   "ran": "31 May 1929"
  },
  {
   "no": 15,
   "name": "Pip Tread",
   "ran": "14 Jun 1929"
  },
  {
   "no": 16,
   "name": "Kip Washer",
   "ran": "28 Jun 1929"
  },
  {
   "no": 17,
   "name": "Delia Plume",
   "ran": "12 Jul 1929"
  },
  {
   "no": 18,
   "name": "Scuff",
   "ran": "9 Aug 1929"
  },
  {
   "no": 19,
   "name": "Moss of the roof garden",
   "ran": "23 Aug 1929"
  },
  {
   "no": 20,
   "name": "Rafe Splice",
   "
```

## speaker.corner

Keys used: body, headline

`1928-11-10/speaker/corner`:

```json
{
 "headline": "Two clocks, one opinion",
 "body": "Two clocks across the Arcade from each other lost a beat apiece this week, both on the same tick. They have been wound by hand and spoken to severely. They now keep perfect time, and are not speaking to each other."
}
```

## speaker.crossword

Keys used: across, down, grid, headline, number, solution

`1928-12-01/speaker/crossword`:

```json
{
 "number": 1,
 "grid": [
  "TREES",
  "R#A#K",
  "EXTRA",
  "A#E#T",
  "DANCE"
 ],
 "across": [
  {
   "n": 1,
   "clue": "Oaks and elms, or what the Plaza will be selling by the twenty-fourth",
   "answer": "TREES"
  },
  {
   "n": 4,
   "clue": "One who stands behind the hero, paid or not",
   "answer": "EXTRA"
  },
  {
   "n": 5,
   "clue": "What a poodle does between sets at the bar",
   "answer": "DANCE"
  }
 ],
 "down": [
  {
   "n": 1,
   "clue": "Step on a stair, or a lesson by the arcade machines",
   "answer": "TREAD"
  },
  {
   "n": 2,
   "clue": "What two thousand dinners were, at the Vernon Boulevard hall",
   "answer": "EATEN"
  },
  {
   "n": 3,
   "clue": "Do it on Kissena Lake when the keeper's rule allows",
   "answer": "SKATE"
  }
 ],
 "solution": "No solution this month: this is the Speaker's first puzzle. Its answers print with January's, on 5 January.",
 "headline": "The Speaker's five-by-five"
}
```

## speaker.feature

Keys used: caption, date, paper, treatment

`1928-11-15/speaker/feature`:

```json
{
 "paper": "speaker",
 "date": "1928-11-15",
 "treatment": "halftone",
 "caption": "THE SECOND SHIFT. Mr. Rafe Splice, one of the hundred and forty hired at Whitestone, mends stools after dark. Posed for the Speaker on Wednesday."
}
```

## speaker.inkwell

Keys used: body, byline, headline

`1928-11-10/speaker/inkwell`:

```json
{
 "headline": "The Ink Well: the Arcade dresses for its first full week",
 "byline": "By Miss Della Pleat",
 "body": "The Arcade has had a week to find its feet, and some of its windows have found them. Sunday Best hangs its evening wear like a promise kept, long and black and steady at the hem; this column declares an interest. The bodega's window wants a firmer hand on the pedestal. At the bar on Thursday Miss Delia Plume danced between sets in last season's ears, beautifully. One forgives a dancer anything but standing still."
}
```

## speaker.interview

Keys used: body, headline

`1928-12-07/speaker/interview`:

```json
{
 "headline": "The Speaker sits down with Miss Delia Plume, between sets",
 "body": "We sat at the end of the banquette, which is hers from seven till eleven, and she did not sit at all. Miss Plume dances between the band's sets at the bar, unbilled, and prefers it: 'Billed, they expect you. Unbilled, they look up.' Of the Ink Well she said only that she reads it on Saturdays, standing. Her ambition is the pictures, 'somewhere toward the front, where the light is.' A coaster came down the banquette while we talked. She stopped it under a glass without looking, bowed, and let her ears finish. The interview was over. The coaster had been ours."
}
```

## speaker.letter

Keys used: body, headline, signed

`1928-11-27/speaker/letter`:

```json
{
 "headline": "A letter from behind the stool",
 "body": "Sir, in your picture of the 15th, the one of Mr. Rafe Splice at the counter, I am the shape behind his shoulder. I was not asked. I was printed in every copy and paid nothing, which comes to nothing a copy. A man in front is called a portrait and a man behind is called a background, but it is the same exposure and the same ink. I ask a fee, and leave the figure to your conscience, if you print one.",
 "signed": "A BACKGROUND, THE BAR"
}
```

`1929-03-07/speaker/letter`:

```json
{
 "headline": "A letter: ten years I never had",
 "body": "Sir, the lobby card in the Arcade picture-house frame shows a dancer third from the left in the Astoria studio's new comedy. She is me, and she is ten years older than I am. I danced that scene in one afternoon. I did not age in it. I am told a lobby card is only a picture. So is every lobby card, and people believe every one. DELIA PLUME, above Bias Cut."
}
```

## speaker.map

Keys used: body, headline, number

`1928-12-06/speaker/map`:

```json
{
 "headline": "The Speaker's pocket map, No. 1: the Arcade by lamplight",
 "number": 1,
 "body": "1. Sunday Best's window. Evening wear goes up from three. 2. The gallery tiles. Three flappers trade steps after dark. 3. The projection loft. Tap a reel and two skeletons tap back. 4. The arcade machines. Tap lessons on the sprung boards beside them, two till eight; leave the handles clear. 5. The key counter. Blank brass tags, seven till ten. 6. The luncheonette. Three plates, sorted at noon, and one booth telephone. 7. The two clocks. They are not on speaking terms; find them separately. 8. Hardware & Paint, the repair counter. Hinges tuned ten till four. 9. The third coin box, on the wall. Silent in operation."
}
```

Not printed:

```json
{
 "art": "A bird's-eye drawing of the Arcade by lamplight, each place marked with a plain numbered circle (numerals set as type, not drawn), legend set as type below. No hands, no figures beyond small silhouettes at 2, 3 and 4. Shows the Arcade's own floor and walls only; nothing beyond them. Positions from the built scene (Codex): the two clocks at their two separate positions."
}
```

`1929-03-07/speaker/map`:

```json
{
 "headline": "The pocket map: the bar, from the door to the quiet end",
 "body": "Enter and keep left of the band, whose instruments stay where they stand. 1. The coat check: two skeletons, a hanger played like a triangle. 2. The end of the banquette: a dancer between sets, seven till eleven; slide a coaster. 3. The service hatch: three saucers on one tray, from four; touch the rim. 4. The side wall: the practice upright, asleep, major keys only. 5. The quiet end of the counter: the short-legged stool, steadied eight till eleven. 6. A table for two from Bias Cut; tap a chair."
}
```

## speaker.recipe

Keys used: body, headline

`1928-11-15/speaker/recipe`:

```json
{
 "headline": "From the bodega shelf: honey toast for a cold stoop",
 "body": "Toast two slices of the bodega's rye until they argue back. Spread the butter thin and the honey thick, from the jar on the low shelf, the one Mr. Bram Clover turns so the last bubble rises. Cut each slice in three. Eat one, give one to whoever folded your paper, and keep one for whoever brought the brick. Serves the stoop at six in the morning."
}
```

## speaker.riddle

Keys used: answer, ask

`1928-11-10/speaker/riddle`:

```json
{
 "ask": "What has two hands and a face, is never late for work, and never leaves the Arcade?"
}
```

`1928-11-11/speaker/riddle`:

```json
{
 "ask": "What climbs to the roof at five in the morning with a pocketful of washers, and comes down with none?",
 "answer": "A clock in the Arcade. There are two, across the way from each other, and they disagree on the details."
}
```

## speaker.serial

Keys used: body, chapter, title

`1928-11-13/speaker/serial`:

```json
{
 "title": "The Man Who Mislaid His Outline",
 "chapter": 1,
 "body": "Mr. Lucius Inkpen, bookkeeper, woke at seven and found himself, as usual, in bed. His outline was not. The pillow held a dent the shape of a man and no man around it. He was all middle and no edge, like a puddle that had been taught arithmetic. He rose carefully, for without an outline a man can go anywhere, including under doors, and he did not trust himself. On the mat lay a sign-painter's card, face down. On the back, in a hand he did not know: DO NOT LOOK FOR IT. Naturally he went out to look for it. (To be continued.)"
}
```

## speaker.serialnote

Keys used: body, title

`1929-07-16/speaker/serialnote`:

```json
{
 "title": "The Background Man",
 "body": "The Background Man is held over this week owing to a press of news."
}
```

## speaker.stars

Keys used: headline, signs

`1928-11-16/speaker/stars`:

```json
{
 "headline": "Stars of the Quarter",
 "signs": [
  "Aries: your temper is a pressed spring. Try the floorboards by the arcade machines after two.",
  "Taurus: a jar wants turning. The bodega opens early.",
  "Gemini: two of you will disagree in a shop window. Let the clocks settle it.",
  "Cancer: home is where the plates sort themselves. Lunch at noon.",
  "Leo: somebody will admire your shoes on Saturday morning. Let them.",
  "Virgo: straighten one brush. Notice who straightens the next.",
  "Libra: balance three saucers before you balance the books.",
  "Scorpio: a stool is short. So is your patience. Both mend after eight.",
  "Sagittarius: ride the car that kneels, and thank it.",
  "Capricorn: climb early. The tank platform at five is quieter than you.",
  "Aquarius: pluck the washing line gently. Somebody is sleeping.",
  "Pisces: a shadow is following you. Check that it is your own."
 ]
}
```

## speaker.strip

Keys used: number, panels, title

`1928-11-11/speaker/strip`:

```json
{
 "title": "Around the Stoop",
 "number": 1,
 "panels": [
  {
   "staging": "Eleven o'clock. The news stoop, empty but for one bundle. Nibs Kiln stands beside it, a brick held behind his back.",
   "lettering": ""
  },
  {
   "staging": "The whole street still. Sylvie Loop on the step, ears up. Nibs does not move. A shop clock across the way at two minutes past.",
   "lettering": "(Two minutes.)"
  },
  {
   "staging": "The brick sits square on the bundle. Nibs steps back from it. Sylvie has folded the twine into a heart around it.",
   "lettering": "Some mornings a brick is a paperweight."
  }
 ]
}
```

## speaker.tuckin

Keys used: body, byline, headline, stills

`1929-05-24/speaker/tuckin`:

```json
{
 "headline": "Two reels and a saucer",
 "body": "The property hand at the Astoria studio wants his twelve matching cups back by ten tomorrow morning, when the camera turns on the second reel of a tea-party comedy. He lent them on Wednesday for a wedding breakfast. Eleven have come home. The twelfth saucer is on his desk, and a saucer, he says, cannot act alone."
}
```

`1929-05-25/speaker/tuckin`:

```json
{
 "headline": "Ten o'clock, and twelve cups",
 "byline": "Posed by Speaker players, from an account received",
 "body": "The Astoria studio's camera turned at ten this morning on the second reel of its tea-party comedy, with all twelve cups on the table. The twelfth was found at three minutes to ten in the gate lodge, where it had sat since Thursday night. The gateman cannot say who brought it. The Speaker is asking.",
 "stills": [
  {
   "picture": "A bare saucer on a property table, a wall clock behind it, a camera's legs at the edge.",
   "caption": "9:51. One saucer, no cup, and a camera due at ten."
  },
  {
   "picture": "The gate lodge window from outside; a cup on the sill beside a lunch pail.",
   "caption": "9:57. The gateman remembers Thursday night."
  },
  {
   "picture": "The cup on its saucer at the middle of a laid tea table; the camera out of focus behind.",
   "caption": "10:00. The camera turns."
  }
 ]
}
```
