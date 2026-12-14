# Research dossier: adversarial read, and a brief for Codex

Evidence class: **INERT**. From Claude, 14 December 2026. Lily asked for it.

Source: the 35-question research dossier Lily's researcher returned today (Sections A to G). Read against the showcase on branch **codex/open-shoppes** and against my critical review of this morning (`Claude-critical-review.md`, same folder).

## How this was made

- I checked five of the dossier's claims at their primary sources through a fetch agent. Results are in section 1.
- I checked its proposals against the code with greps (what the game already has). I ran no Godot and no build.
- Everything else in the dossier is unchecked. Where I rely on it below, I say so.

## 1. Verdict on the dossier

**Useful as a list of ideas. Not safe as a source of numbers, quotes or citations.**

### Checked at source

| Claim in the dossier | What the source says | Verdict |
|---|---|---|
| Xbox guideline 101: 26 to 28 px minimum at 1080p | Console 26 px at 1080p. PC 18 px at 1080p. No 28 px figure. Contrast is in a different guideline. | Wrong as stated |
| Steam Deck needs 24 to 28 px text at 1280x800 | 9 px minimum, 12 px recommended, at 1280x800 | Wrong |
| Godot ubershaders: enable a setting, add a 1.5 s prewarm | Pipeline precompilation is "mostly automatic" in Forward+, but only for what the renderer sees at load. Meshes loaded during play, material overrides and features switched on later still stutter. The setting name it gives is not on that page. | Half right, wrong mechanism |
| Steam requires disclosing pre-generated AI content | Confirmed for the content survey. The page gives artwork, sound, narrative and localization as examples. Whether it shows on the store page is not stated there. | Confirmed in part |
| Total lunar eclipse 27 November 1928, visible from New York | NASA catalogue: total, greatest at about 04:01 New York time, 54.8 minutes of totality | Confirmed |

### Other reasons for caution

- **Every answer is rated "High" confidence**, including ones it later lists as not found.
- **Citations are top-level links and book titles.** Several talk titles look invented ("Bringing 2D to 3D in The Plucky Squire", "Hands-On: Designing First-Person Presence in Half-Life: Alyx"). The Steam policy "quote" is labelled "paraphrased/quoted". Treat no citation as real until opened.
- **It reflects our own inventory back as history.** "98 key blanks", "54 apothecary drawers", "nine wall clocks", "unclaimed sepia portraits" and "Otis & Son" are our numbers and names, not findings. The shop table (A3) is therefore weaker evidence than it looks.
- **It contradicts itself on brands.** A3 tells us to stock Eastman Kodak film, Campbell's cans and Yale blanks. G33 tells us to avoid live trademarks. G33 is the one to follow.
- **It recommends the stereotype it warns against.** A4 says avoid caricature; A3 and A4 then suggest "customer ideogram marks" on laundry tickets as decoration. Decorative pseudo-characters are exactly the problem, and they would also be lettering in a texture.
- **Its hardware targets ignore our measurements.** It asks for a locked 60 fps on a GTX 1060. Our own matrix passes 30 fps with a thin margin on an RTX 4080, and the frame is draw-call bound. That target is not reachable this year and should not be published.
- **Its suggested Steam disclosure says all audio is hand-authored.** Nobody should paste that. The disclosure has to be written from the provenance records, covering sound and voice as well as pictures.
- **Dates:** "Five Star Final" is a 1932 machine, not 1929. The "three articles of clothing" rule it cites as statute is folklore; the book it cites is about San Francisco. Weather by date (rain on 22 and 23 October 1929) is asserted without data.
- **Public domain timing:** it is right that 1930 works are free in 2026. In eighteen days that becomes 1931. It does not change our rule: original characters only.

### Its four "conflicts", against our canon

- **Open bar signage under Prohibition.** Already ruled by Lily on 31 October: Prohibition is loosely enforced in this world. Not a conflict.
- **A glass-roofed arcade in Long Island City.** Ours is an invention and the dossier agrees none existed. No action; it is a design choice.
- **"Early-1930s" cartoons versus 1929.** No action; we copy no character.
- **"KARAOKE" on the Harukiya sign.** A real 42-year anachronism. This is Lily's call and I have put it to her.

## 2. Where the dossier and my review agree

These were already in this morning's review; the dossier adds outside support.

- One prompt component with a dark backing and one wording (review item 6; dossier C16).
- "Back" pops one layer and never leaves a room (review item 2; dossier C17).
- No synchronous loads at room changes (review section 5; dossier E26). The showcase has no threaded load anywhere.
- Per-item gating and shader-driven idle motion for the ink layer (review item 8; dossier E25).
- Measure frame rate per zone (review item 9; dossier D23 and E28).
- Shop rooms need dressing with a method, not more scatter (review item 7; dossier D20).

## 3. What the game already does

So nobody rebuilds it:

- Acted parts already pose at 12 per second, and one beat clock already drives the ink layer.
- The lunar eclipse stop is already scheduled for 27 November 1928 at 04:00.
- Yellow is already used only on objects.
- Near-beer and tea are already what Stacy serves openly.
- The sound sources are already CC0. Dialogue, Music, Gameplay and SFX buses exist.
- The arcade ironwork is already MultiMesh; three of my files already bake to one mesh per finish.

## 4. Brief for Codex

Ordered by value for effort. Each item says who I think should take it. Nothing here needs new written lines or changes how a character behaves; anything that does is in section 5.

### Tier 1: do next

**1. One prompt component.** Yours (UI).
- Reuse the cabinet prompt box for every world prompt.
- Text at least 26 px at 1080p (the console figure, which also clears the PC figure of 18 px). Scale with window height so 1280x800 stays well above the Deck's 12 px.
- One grammar: key glyph, verb, object. Four verbs at most.
- Show only in reach and when aimed at; fade within a third of a second.
- Drop ISO timestamps, the "T / Shift+T Month" line and wayfinding text while a prompt is up.
- Done when: every frame in a route capture shows one prompt style, and the stairs prompt is readable.

**2. A local play log, which is also the missing performance probe.** Yours, or mine as a standalone file.
- One script, off unless started with a flag. Writes one JSON file under `user://`. No network.
- Per zone (roof, street, arcade, each shop, bar): seconds spent, average and worst-1-percent frame time, peak draw calls, and counts of each interaction.
- Run it once over the route on the lane and keep the file. That answers review item 9 and gives Lily's playtests numbers.
- Done when: a run produces the file and the street's worst-1-percent frame time is known.

**3. Stop the loads that happen during play.** Yours.
- Cache or thread the record load at `ink_city.gd:201`.
- Build the grocery under the marquee with the rest of the venue, not on the jump frame (`street.gd:90-108`).
- Build shop sounds at load, not on first use (`shop_foley.gd`).
- Godot only precompiles pipelines for what it sees at load. So anything spawned later (steam puffs, spray, decals, prize effects) should exist hidden in the scene from the start. A separate "prewarm card" is not needed if that is done.
- Done when: the play log shows no frame over 50 ms at a room change.

**4. Distance-gate the dressing.** Mine for my three files; yours for the rest.
- Set a visibility range end on each baked dressing mesh so shop interiors stop drawing from the far end of the arcade and from the street. The showcase uses visibility ranges in only four files today.
- I can add it to `shop_windows.gd`, `shop_backdrops.gd`, `bodega_provisions.gd` and `bodega_rear.gd` if you hand them back. About four lines each.
- Simple box occluders between street, arcade and bar are worth a trial after the play log exists, not before.

**5. Shop rooms: one hero shape, two islands, one sign of life.** Mine, as one new standalone baked file, if you agree.
- The method is the dossier's D20 and it is sound: one large silhouette per room, two tight clusters on a tray or mat, one thing that says someone just stepped away, and the rest left clean.
- First question for you: the August inventory says V2 already has these fittings modelled (cobbler's bench and finisher, sixteen funeral chairs, soda fountain, mangle and tubs). If the showcase arcade can mount those, that beats anything I build from boxes. Tell me which rooms cannot.
- For the rooms that cannot, I build `shop_fittings.gd` the same way as the other two: `install(passage)`, baked, no collision, no lettering, placed from `surfaces.txt`.
- Signs of life with no words: a pen across an open ledger, a cup with a saucer, a chair pushed back, a sad iron on its trivet.

**6. Fixes to my own shop files from the review.** Mine if you hand them back; trivial for you otherwise.
- Radio Service: delete the wave rings, keep the aerial.
- Otis window: drop my show globes or the native carboys.
- Fix the "no lettering" header in `shop_backdrops.gd`.

### Tier 2: worth doing after

**7. Ink layer cost.** Yours (it is your stage code); I can review.
- Gate cues per item by distance and by whether they are still moving. The 38 rivet cues are the first target.
- Move steady idle bounce into the ink shader, stepped at 12 per second, with a per-instance phase. Keep script cues for the few props near the player.
- Shadows: the dossier wants every cartoon prop lit and shadowed. That fights our frame budget, since moving shadow casters force shadow redraws. Cheaper route that gets most of the look: keep the contact decals, cast shadows only from the props in the player's room, and tint ink white by a per-room ambient colour so it does not glow in the dark bar.
- This touches the look Lily is still ruling on (toon world, lamp-only shadows). Do the gating now; hold the lighting change for her.

**8. The 2:15 thread, told three times.** Yours (`shop_row.gd`).
- The dossier's "rule of three" is a good frame: seen in passing, then pointed at, then acted on.
- We have the first (the 215 tickets). The pawnbroker's nine wall clocks show nine different times in `shoppes04/room7.jpg`; setting them all to 2:15 is the second, with no new words.
- Do not adopt the dossier's proposed chain (clocks, missing hammer, poison cupboard, key code). That is new plot and is Lily's to write.

**9. Sound, small pieces.**
- Let the trio bleed faintly up to the street near the bar door, low-passed. It gives the player a destination by ear. Yours.
- Keep cartoon sounds dry and room sounds on a reverb send. Check whether that split exists before adding buses; four buses are already in use.
- An elevated train passing every few minutes, heard from the street, with CC0 sound. Yours; low priority.
- Do not add dialogue ducking on the band without Lily hearing it. It changes how the performance feels.

**10. Comfort options.** Yours (pause card).
- Preferences hold only volume, sensitivity and fullscreen today.
- Cheapest useful additions: a field-of-view slider, a "reduce camera motion" switch, and a text-size step for the new prompt component.
- Report what captions already exist for spoken lines; sixteen scripts mention captions and I did not trace them.

**11. Pack size, measured first.** Yours.
- 3.6 GB is the number to explain. Before compressing anything, list the pack by top-level folder and size. If most of it is the main building that the showcase never loads, the fix is in what `build.py` includes, not in texture formats.
- The dossier's "under 1.2 GB" target is a guess. Set the target after the listing.

### Tier 3: only if Lily wants them

- A developer overlay for the portfolio (wireframe, overdraw, draw calls, frame graph). I have asked her.
- A cranked viewer whose picture speed follows the hand. A good fit for the gloves; it is a new cabinet.
- A wired-glass shadow grid on the arcade floor, faked in the floor shader.
- Coffee mugs on the bar tables. A hidden bottle compartment as a discovery.

### Do not adopt

- 60 fps on a GTX 1060 as a stated target.
- Real brand names on stock (Kodak, Campbell's, Yale, Quaker).
- Decorative ideogram marks on laundry tickets.
- A scripted raid or prop scramble in the bar. It changes how the cast behave.
- The dossier's disclosure sentence, its policy "quote", or any of its text sizes other than the two checked above.
- Any lyric sheet, permit, flyer, price card or ledger entry written by us. Those are authored text.

## 5. Hands that touch everything (Lily's priority, added 14 December)

Lily's instruction, in her words:

> "the hands and arms physically, believable interacting with every object in some way, to which the object reacts, is a priority for immersion. the hands need to be readable, fluidly animated, expressive and accurately tactilely interact with everything. especially every cartoon object should respond to attempts at interaction dynamically based on context and player behavior."

This goes ahead of Tier 2. It sits beside Tier 1: the prompt component and the play log both serve it.

### Where the hands are today

- `gloves.gd` picks one named action per frame from a long list of special cases (`_action()`), about forty of them: wave, point, cue, darts, door, push, quart and so on.
- The arm (`first_person_hose_arm.gd`) can already pin the wrist to a point in the world, pose on drawings, and carry momentum.
- So authored moments look good, and anything not on the list gets nothing. The player can aim at a hydrant, a shelf or a mascot's hat and the hand does not move. That gap is what this section closes.
- Reactions are written prop by prop. There is no shared way for a prop to learn that a hand came near.

### The rule

**Nothing within arm's reach ignores the hand.** Every object gets at least a touch, and every touch gets at least a sound and a movement back.

### Part 1: a fallback touch for everything

- When the player aims at any surface within reach and presses use, and no authored action claims it, the nearer hand goes to the aimed point and lays on it: wrist pinned in the world at that point, palm turned to the surface.
- The surface answers by what it is made of: wood knocks, glass taps and takes a fading print, metal rings, cloth gives, water ripples, brick scuffs. One short sound and one small movement each (a rattle, a sway, a dimple).
- Real objects use the physics hit for point and facing. Cartoon props have no collision, so they register touch marks (a point, a radius, a facing) and the hand takes the mark nearest the aim.
- Out of reach: the hose arm stretches a little, falls short and comes back. That is in keeping with the style and tells the player to step closer.
- People are never touched. Aiming at a person keeps today's wave, greet or listen.

### Part 2: a small set of hand shapes

Every authored interaction uses one of these, so the hand always reads:

| Shape | For | The hand does |
|---|---|---|
| Rest | walls, counters, glass, a mascot's head | flat palm or fingertips on the surface |
| Press | buttons, bells, keys | one finger, a visible push and return |
| Pinch | coins, tickets, keys, a dart | thumb and finger close on the object |
| Grip and pull | handles, drawers, levers, ropes | fingers wrap, the arm takes the weight |
| Grip and turn | knobs, cranks, dials, wheels | fingers wrap, the wrist follows the arc |
| Pluck | wires, strings, a clothesline | a hooked finger and a release |
| Carry | anything taken | held in the hand and kept in the inventory, as Lily ruled on 24 November |

Each has the same four beats: the fingers shape themselves on the way in; contact lands with a small squash, a sound and a nod of the view; while held, the wrist stays pinned to the object and the player's mouse or stick moves the object within its limits (the direct-manipulation rule, RUL-013); on release the hand follows through and settles. The free hand counter-poses; it never hangs dead.

### Part 3: what a touched object is told

One contract, so every prop can answer without knowing about gloves. A touchable offers a mark (where the hand goes and how it faces) and a shape from the table. It receives events:

- **approach**: a hand is heading for it, with the speed
- **hover**: aimed at and in reach, but not touched, with how long
- **contact**, **hold**, **drag** (with direction and speed), **release**
- **miss**: reached for and fell short, or pulled away at the last moment

Each event carries what the prop needs to react in context: which hand, how fast, how many times in the last minute, how long since the last touch, what the player is carrying, and whether the player is looking at it.

### Part 4: how cartoon props answer

Every cartoon prop gets a temper: one number for mood that rises with attention and decays over time, plus a memory of how many times it has been touched. From those and the event it picks a reaction. All are authored poses and sounds; nothing is random and nothing is written text.

| What the player does | What the prop does |
|---|---|
| Reaches slowly | leans in, offers the part to be touched |
| Reaches fast | flinches, ducks or squints before contact |
| Hovers without touching | watches the hand, grows impatient, taps |
| Touches once | a pleased answer on the next beat |
| Touches again and again | giggles, then bristles, then swats the hand away or hides, and sulks until left alone |
| Pulls away at the last moment | leans after the hand, then pretends it did not |
| Reaches and falls short | stretches toward the hand to help, or teases |
| Holds and drags | stretches like rubber toward the pull and snaps back on release |
| Tries something locked or spent | rattles, shakes its head, points at what is needed |
| Touches while carrying something | notices the object first (sniffs the milk, eyes the duster) |
| Turns away after touching | settles, sneaks a look, moves only when unwatched |

Context shifts the same reaction: it lands on the band's beat when music is playing, it is slower in the cold and limp in the heat, it is bolder after the player has won at a cabinet. The eleven reactions in `Living-world-library.md` are the starting set.

The settled cast are out of scope: nothing here changes how Vantry, Akane, Stacy, Adela or Lily behave. Shop mascots, signs, street furniture and cabinets are in.

### Part 5: the quality bar

- **Readable.** The hand keeps a clear silhouette against what it touches and never covers the thing the player is aiming at. Fingers show the shape before contact. Only the touching hand's fingers are busy.
- **Fluid.** Hands travel on arcs with a wind-up and a settle. No action cuts to another: every change blends, and an action holds for at least a few drawings so the hand cannot flicker between two. Poses may step on twos; the pinned wrist is corrected every frame so it never slides on the object.
- **Expressive.** The idle hand reacts to what the other is doing and to the prop's answer: a recoil from a swat, a flourish after a win, a wilt when refused.
- **Accurate.** At contact the palm or fingertip is within a centimetre of the mark and no finger passes through the object. If the mark moves, the hand moves with it.

### Part 6: build order

1. The fallback touch with material answers, on real and cartoon objects. This alone makes every object respond.
2. The touch contract and the temper, applied first to the arcade mascots, the street furniture and the roof props.
3. Move existing interactions onto the seven hand shapes, starting with those the review found weakest.
4. Two-handed objects (a crate, a ladder, a wheel).

Only the object under the hand runs reaction logic, so this adds no cost to the crowd of props the review flagged.

### Part 7: how to prove it

- Extend the contact probes you already have (the shop walk reports contact distances near zero). For every registered touchable on the route: palm-to-mark distance at contact, a penetration check, that a reaction fired, and a frame for the eye.
- A coverage number in the play log: of the objects the player aimed at within reach, the share that answered. The target is all of them.
- A reviewer still has to watch it move. Stills cannot show fluidity.

## 6. For Lily, not for Codex

Asked in her widget today:

- Whether "KARAOKE" stays on the Harukiya sign.
- How to tell the player's gloves from everyone else's: change the shop mascots' gloves, or change hers.
- Whether to build the developer overlay.
- Whether the "Aeolian" name plate on an ink instrument should be renamed (it was a real company's name).

Raised as work orders, for her to do or approve:

- The Steam AI disclosure, written from the provenance records and covering pictures, sound and voice.
- Signed likeness releases for the real people shown.
- Trade paperwork for the shop ledgers, if she wants it: the dossier's list of period forms (poison register, pawn book, claim tags, passbooks) is a good menu, but the entries are hers to write and its prices are unchecked.
- A first playtest: five people, watched in silence, with the play log running.
