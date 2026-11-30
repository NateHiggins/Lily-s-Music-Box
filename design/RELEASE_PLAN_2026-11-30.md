# Please Stay on the Line: release plan

Evidence class: **INERT**. A plan, dated 2026-11-30. Lily handed over an outside release strategy ("It's time to
think about release, analyze this strategy and make it happen"); this is the analysis and the plan that replaces it.
Nothing here is published, bought or signed. Every outward step (store accounts, fees, uploads, posts, emails)
waits on her own click, and the decisions in section 6 are filed in her rulings widget. Where this disagrees with
the Bible, the Bible stands.

Checked against main at **c64aaf8d1**: the Bible, the direction proposal of 2026-11-21 and its rulings,
**PHASE_AB_GAPS_2026-11-30**, the cinema plan of 2026-11-26, the August go-to-market, distribution and licence
documents, `TASKS.md`, `game/export_presets.cfg` and the performance matrix receipt of 2026-11-28.

## 1. Verdict on the outside strategy

Its shape is sound and standard for a narrative indie: a store page early, a free demo, Steam Next Fest,
hand-picked creators rather than mass mail, and a launch week tied to one event. Keep that shape. Its picture of the
game is wrong in ways that would put false claims on a store page, and it skips the three things that actually
stand between this game and a public page.

What it gets wrong about the game:

| Strategy says | The game | Source |
|---|---|---|
| A 365-day time-loop whodunnit; choices alter alibis | You have a year to solve your own murder. Eleven dated leads in a gated tree, paid trips, free reruns of a visit's hours, evidence pinned on the 4B wall, deductions by red string. The visited day stays as it was; the killer is fixed canon. | Bible RUL-016; **TEMPORAL_LOOP_TREE_2026-11-10** |
| Vantry is vain and poetic and learns English | Vantry is literal, careful and dry ("Nobody ordered the personality"). His English grows in authored stages unlocked by words the player has witnessed. Every line is fixed in advance and no language model runs in the game (RUL-015). That is worth saying plainly, but not as "written by a person": much of the text was drafted with AI help and must be disclosed (**RELEASE_PROVENANCE_AUDIT_2026-11-30**). | Bible §II, the language stages; `companion.json` |
| Vantry breaks the fourth wall | The fourth-wall addresses belong to the Tenant and the sanity system. Vantry has a few meta jokes. | `game/docs/sanity_system.md` |
| An in-engine YouTube series already exists | It is a plan: a ten-minute pilot in four milestones, which Lily screens before anything is published. Nothing has been uploaded. | **CINEMA_DUAL_PIPELINE_PLAN_2026-11-26** |
| Patreon and itch.io are live, with a Butler pipeline | The tiers were requested in August and never set up. No accounts, no Butler tooling, no uploads. The $25 tier's "prompt logs" perk predates RUL-015 and is dead. | **EARLY_ACCESS_GO_TO_MARKET_PROJECT** |
| A hot/cold sink puzzle, a time-loop snap effect, a toon reticle | The prologue teaches the shower valves by direct handling, not as a puzzle. A rerun has no visual effect yet; the "reset grammar" is film milestone 3. The reticle and the toons are unrelated. | Bible §VIII; cinema plan |
| Lovecraftian noir | Liminal, slow-burn psychological horror with a neon-noir look (RUL-017). The cosmic horror is in the tone and the dreams. The art direction rejects stock tentacle-Lovecraft imagery, so the store page should too. | Bible §I, RUL-017 |
| A launch discount triggers the wishlist emails | Steam emails wishlisters when the game releases, discount or not. A launch discount is still worth having, for the sale emails and the front-page placement. | Steamworks documentation |

The hooks the page should carry instead:

1. **The premise.** It is 1929 in Queens, and you have a year to solve your own murder. You live in the
   apartment house where it happens and travel to the days that hold the evidence, but never into the hours that
   killed you.
2. **The house.** The Orison is a 1929 apartment house you can handle with your hands. The Harukiya bar and its
   stage show are downstairs, and eighteen residents keep their own schedules and opinions. The look is neon noir.
3. **Vantry.** A radio, lamp and printer who keeps you company. He speaks from authored lines and learns the
   building's words as you hear them. Every line is fixed and hand-approved; no AI talks to you in the game.

## 2. What actually stands between the game and a public page

1. **A person has never played it through.** The golden playthrough drives the whole year by script (PR 684). Lily's
   own full play (phase B, order **wbaf0cf72c8cd**) is the gate the direction rulings set before anything else, and
   the prologue is still not accepted for players. A store page that shows things which then change costs more than
   it earns.
2. **Provenance and the AI disclosure.** Steam requires a disclosure of generated content, and so does an honest
   itch.io page. Since the August audit, which was written against V1, the game has gained generated music (the
   title song included), about a thousand generated material sources, generated voices and likeness-trained
   character art. The August audit already marked the music `blocks_release`. There is no LICENSE file for the
   original work.
   - `art/tools/scrub_source_watermarks.py` removed the generator's visible watermark from the material sources on
     2026-08-21. Before anything sells, someone has to read that generator's terms on watermarks and commercial use.
     If the terms forbid it, the fix is to re-derive or replace those sources, not to argue the point.
3. **Performance and load time.** The receipt of 2026-11-28 passes 3 of 11 stations against Lily's 30 fps target,
   and startup takes 115 s. A demo that loads for two minutes loses players before the title screen. The work under
   way (orders **w836d04dd9eb9** and **w6eebc7c1c94b**) is release work, not polish.

Smaller items:
- The tester readme still describes V1 content.
- The runbook still uses the old title. The user-data folder is still `PleaseRemainOnTheLine`; renaming it breaks
  existing saves, so it can stay.
- The Steam accessibility audit is V1-era.
- Only a Windows export preset exists, which is fine: the release is desktop-only.

## 3. The plan, gated by readiness rather than by month

The strategy's months assume a finished game. Here each gate opens when the one before it is met, and the work for
later gates starts now wherever it needs no publication.

**Gate 0: in-house, now, in parallel with phase B.** Nothing goes public.
- A V2 provenance and AI-disclosure audit, with the draft disclosure text and the watermark question answered
  (section 5, session A).
- A demo build candidate: the prologue as a standalone Windows export, its load time measured, the stale readme and
  name fixed (session B).
- A store kit in draft: short and long descriptions, tags, a screenshot list captured from the real game, capsule
  art concepts, and GIF candidates (session C).
- Lily opens a Steamworks partner account and pays the Steam Direct fee for one app. Both are hers to do, and both
  are filed as a ruling.

**Gate 1: the game holds up.** Lily has played the year through, and the prologue is accepted for players. The
prologue runs at 30 fps and loads in under 30 s on this PC.

**Gate 2: the page goes up.** The Steam "Coming Soon" page uses the kit and a 45 to 60 s gameplay trailer. The
trailer opens on the strongest shot (Vantry printing a slip, the neon front of the Harukiya), shows hands on the
house, and closes on the premise line. Steam rewards wishlists gathered over months, so the page goes up as soon as
gate 1 is met, not near launch.
- The itch.io page and Patreon open together, as Lily ruled on 2026-10-30 for the prologue teaser. Tiers are
  re-cut without the dead perk.
- GOG gets a pitch once there is a build to show. Epic is optional extra shelf space.

**Gate 3: the demo and the film.** The free prologue demo goes public at least three to four weeks before the first
Next Fest whose registration can still be met. The exact dates come from Steamworks at the time, not from this
plan.
- The film pilot from the cinema plan becomes the long-form piece, only after Lily has screened it. Short vertical
  clips are cut from real play: Vantry's slips, the stage show, the shower steam, the bar front.
- Creator outreach: hand-picked creators who cover narrative detective games, each sent a personal key and a short
  sheet of what to try.
- Every link carries UTM tags, so Steamworks shows what drives wishlists.

**Gate 4: launch.** Either a full 1.0 after the year is proven in play, or Early Access with the prologue and the
first act. That is section 6's question 4. Launch week gets a 10 to 15 % discount. The soundtrack as a Steam add-on
waits on the music rights question in gate 0, because generated music may not be sellable on its own.

**Targets worth keeping from the strategy:**
- Wishlist velocity after the page and after each episode or clip.
- Demo median play time of 25 to 40 minutes.
- A few thousand wishlists going into Next Fest.

These are aims, not promises.

## 4. What this plan does not do

- It does not reopen side content or move the phase order Lily ruled on 2026-11-21: one playable year first.
- It does not put a language model in the game or in its marketing voice.
- It creates no account, pays nothing, uploads nothing and posts nothing. Each of those is Lily's click.

## 5. Work assigned (Gate 0)

- **Session A: provenance and AI-disclosure audit for V2.**
  - Every generated asset class, with its generator, the generator's commercial terms and its owner fields.
  - The watermark question.
  - The LICENSE file and the third-party attribution bundle.
  - A draft of Steam's AI-content disclosure.
  - Output: a design document and a PR. No lane needed.
- **Session B: demo build readiness.**
  - The scope of a prologue-only build.
  - A Windows export, with its startup and frame time measured on the export rather than the editor.
  - The stale readme and title fixed.
  - Packaging, with no upload.
- **Session C: store kit drafts.**
  - Descriptions grounded in the Bible, and tags.
  - Screenshots from the real game in the strongest views.
  - Capsule art concepts. Lettering is set in layout, never generated (RUL-008).
  - GIF candidates.
  - All of it stays in `C:/ov/reports/release_kit_20261130` until Lily approves it.

## 6. Decisions for Lily (filed as rulings)

1. Reopen release preparation now: in-house only, nothing public until gate 1 (recommended)?
2. Storefronts: Steam "Coming Soon" first, with itch.io and Patreon opening together at gate 2 (recommended)?
3. The provenance audit and AI disclosure before any public page, including the watermark question
   (recommended)?
4. Launch shape: a free prologue demo, then a full release after the year is proven (recommended), or Early Access
   with the prologue and first act?
5. Trailer first: a 45 to 60 s gameplay trailer from real play before the film pilot (recommended)?
6. Steamworks account and the Steam Direct fee: she opens and pays when gate 1 is met (recommended), or now, so the
   page is ready the moment it opens?
