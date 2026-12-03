# Cast animation and close-up performance cycle

Evidence class: **INERT**

This cycle applies the owner's *AI Stage-Acting & Close-Up Performance System* brief to the installed cast. It keeps the expressive timing and close-up craft from the brief under the game's authored systems and the Bible's RUL-015. Dialogue, timings and acting choices are authored or derived offline from approved takes. The shipped game evaluates deterministic pose inputs.

## First repair the parts the player reads closest

| Work | Existing owner | Acceptance in the game |
| --- | --- | --- |
| Hands and arms | The contact slot of PosePipeline, PricePropGrip, seated handwork and the Harukiya contact author | A relaxed hand, point, reach, paper pinch, cup grip and instrument grip work on both sides. The wrist stays aligned to the prop, the elbow bends in a plausible plane and each digit curls through its own local hinge. Skin and cuff clear the contact. |
| Deformation | Blender cast builder and exporter, Godot imported skin and morphs | Skin and clothing move together under shoulder lift, elbow flex, forearm twist and wrist flex. Keep the established bone hierarchy, bind pose, facial keys, wardrobe and surface contract. Inspect the motion as well as the extremes. |
| Stance and walking | Resident route, move library, ClipGait, WalkingFeet and existing seated support | A weight shift precedes the step. Walk, turn, stop and stairs keep visual contacts without jogging in place or snapping knees. Compare short and long-legged rigs. The route still owns position, doors and timing. |
| Face and voice | FaceController, ResidentAttention, PosePipeline and LoopVoicePlayback | Speech still tracks the audible take. An interrupted line releases its mouth and cue. Lip closures survive a smile or a frown. Eye and head lead the body without fixed-rate eye darts. |
| Readable stagecraft | LoopPerformances and the scene's current attention and camera owner | A silent glance can draw attention to a prop. Anticipation, a held beat and one decisive response read in the normal player view. Scripted camera framing remains within its current interaction lease. |

Start with both sides of the arm rigs. Use the same actor, wardrobe, camera, light, target and take for each pair. Test both lean and broad shoulders and compare fitted and loose sleeves. Use the Cal radio reach and a Price scene for exact handholds, then Iris and Rhea for eye-line and open-hand contrast. Use seated Lena and the trio as held-contact controls. Keep their individual grips and poses until the replacement reproduces contact through the whole action. Follow the original walk, stairs, seated transitions and face tests after the arm pilot.

The CPU audit traced 241 installed models across 18 entries in the rebuilt resident roster. Cal's pilot uses a bounded elbow weight change and two pose-space shape keys. It keeps vertex positions unchanged at rest. At 90 degrees the prototype removed the worst compression and stretch measured at both elbows. The pitch sweep still has some inner sleeve compression. This is an editable Blender prototype with a matching numerical test. Native comparison footage and wardrobe rollout are open.

## Rehearsal evidence so far

The hand solver passed 84 native checks across both hands of Cal, Nadia, Lena, Omar, Mae and Mina. It preserves the phalanx lengths, moves the finger in the intended closing direction and maintains the shape when the wrist is rotated. The bench uses the shipped skeletons and an external solver. Ten capture checks cover paired renders of Cal's light flex and Noel's closed grip on their shipped bodies. The wrist has the same transform in both shots. Cal's difference is subtle. Noel's thumb folds across his palm. His cuff still shows an irregular edge, and the tight thumb needs a check with the real cup in place. Both shots are rehearsal angles with no fitted prop. The first installed pilot enables local finger hinges only on Cal's radio reach.

The deterministic close-up sampler passed 13 native checks for a brief bilabial seal, neighboring vowels, silence, anticipatory rounding, a continuous transition, stable seek and the order of body cues. Recorded take binding, expression interaction and in-scene camera evidence are still open. The first Cal replay passed 21 installed checks. The original contact writer owned all fifteen right-hand finger joints and released them on Leave.

Cal's weights and elbow keys reduced severe stretch from 176 edges to zero across the six evaluated bend poses. Severe compression fell from 151 to 74. The twist test improved with revised weights alone. All counts describe the jacket elbow region in the Blender sweep, including both sides and repeated mesh edges across different angles. The experimental sleeve import retains both corrective shapes and the original elbow pivot. The fixed-angle Vulkan comparison shows a subtler crease at the inside of the elbow. The test displays the sleeve in isolation. Neither deformation technique is shipped.

## Add acting cues through the existing owners

- Author active tactics per existing dialogue node. Assign an intention such as deflect, inspect, challenge or reassure. Give the action a physical target and decide which body part leads. Use status, masking and effort to choose a few specific motion controls. Allow a neutral default for unmarked lines.
- Author timelines against existing recorded span markers where available. Use the audible presentation clock and a short per-line phase fallback for text or untimed lines. Mark silence explicitly. Keep the audio and subtitle owners as the authority for playback, interruption and continue.
- Separate speech from expression inside FaceController. Blend neighboring visemes through a short bounded overlap. Give the center of a bilabial closure priority over conflicting jaw and mouth-stretch curves. Ease emotion into and out of the upper face, with small left-right differences where the rig supports them. Use the existing blink owner to delay a blink briefly on a hold and resume promptly on release.
- Let eyes take a deliberate mark first. Follow with head, chest, then wrist and fingers using calibrated offsets. Start from the installed eye and head timing. Make the gaps longer or shorter by action as needed. Add a preparatory motion before large movements and bounded settling afterward. Keep props, planted feet and task contacts locked within their constraints.
- Use the Laban effort dimensions in the brief as direction controls. Direct movement uses a cleaner path. Heavy movement settles with intent. Sudden and sustained actions use different acceleration. Free movement may leave small follow-through. Contrast an active gesture with a short held pose on important beats. Reserve matching left-right gestures for intentional readings.
- Favor an unobstructed hand and chest silhouette at the real viewing mark. A soft clearance hint may shape free gestures. A hand holding a cup, opening a fitting or playing an instrument follows the actual contact. Resolve gaze to the existing installed target. The player retains the current look and movement authority outside the existing dialogue lease.
- Restrict additional facial and limb detail to the actors and moments that display it. Continue the current use of view and activity budgets, cached rest data and unchanged blend weights. Sample near and crowded scenes before adding corrective maps or secondary movement at scale.

Use a single active cue per owned channel. A cue is presentation state. It ends on Leave, Say nothing, line replacement, actor departure, lease loss or a clock boundary. It cannot keep a player locked, extend the underlying visit, grant a clue or write a save field. The mechanical and story tests remain the source for those behaviors.

## Reference poses for an authored cue

Use the supplied Laban chart on the rehearsal sheet. Name an effort when it helps the director and record the underlying controls so the same gesture can be tuned in game.

| Effort | Path | Weight | Timing | First rehearsal |
| --- | --- | --- | --- | --- |
| Float | Indirect | Light | Sustained | Iris leaves her hand open as she offers Rhea space. |
| Glide | Direct | Light | Sustained | Cal begins a small straight reach toward the radio. |
| Press | Direct | Strong | Sustained | Lena settles the fabric onto its support before she works. |
| Slash | Indirect | Strong | Sudden | Keep as a rehearsal extreme to test arm clearance and settling. |

Record bound and free flow independently. Cal checks the motion before reaching the knob, so the wrist settles and the fingers stay readable. A free flourish can carry movement into the fingers after the forearm stops. In every grip, let the object and surface determine the contact.

Use the supplied FACS grid to compare combinations on the installed faces. Eight checked bodies share 67 morphs. The table names approximate rig equivalents. Review them as shapes, including the effect on the actual eyelids, teeth and speech.

| Acting reference | Existing morphs to audition | How to judge it |
| --- | --- | --- |
| AU6 + AU12 | cheekSquint and mouthSmile, with a small side bias where appropriate | The eyes support a warm smile. A smile offered as cover can leave tension in the eyelids. |
| AU1 + AU4 + AU15 | browInnerUp, browDown and mouthFrown | The inner brow rises while the medial brow draws in. Keep the corner shapes small through speech. |
| AU1 + AU2 + AU5 + AU26 | browInnerUp, browOuterUp, eyeWide and jawOpen | Let the eyes take the surprise first. Preserve the next consonant's lip closure. |
| AU4 + AU5 + AU7 + AU23 | browDown, eyeWide and eyeSquint in different proportions, with mouthPress as a rough lip-tension stand-in | Tension belongs in a directed look. Compare low and high intensity before moving the camera. |
| AU9 + AU10 + AU17 | noseSneer, mouthUpperUp and a mild mouthShrugLower approximation | Audit the chin in profile. The installed controls approximate this combination. |

The attached face art is a visual reference and the chart is a direction aid. Test combinations on the actual faces under game lighting, in silence and through a recorded line. Preserve asymmetry for selected performances. Review a character thinking, concealing something or listening before adding broader expressions.

## Rehearsing a pivot on the dialogue clock

The final technical reference adds a worked transition from performed warmth to a still threat. Treat its numbers as marks to audition. Start with a 0.3–0.5 second hold, an eye lead, a head follow, then a later chest or limb response. The release lands on an authored word or sound. Pace the action to the prepared voice take. In text-only play, stage the pause within the current line and respect an immediate player advance. The clock, audio transport and player input continue through the hold. Only the selected actor's optional idle motion is damped.

Apply that structure to existing lines without importing the worked example's words or a generic threat pose.

| Existing beat | Authored action | What the player should see |
| --- | --- | --- |
| Juno opens with “Don't turn it up.” | Catch the attempt. | Eyes register the reach. Cal's elbow leads a small, direct move. The hand stops short of the knob. |
| Cal says “I was considering.” | Maintain face, abandon the reach. | Hold the hand briefly. Let his mouth deliver the answer while the shoulder and fingers start to soften. |
| Juno says “There.” | Locate the real sound. | The creak breaks the quiet. Cal's eyes and head follow the chair from his own standing mark. |
| Cal says “That was the chair.” | Deflect. | Ease contact and body effort back toward the listener. Hold the answering beat long enough to read at normal conversation distance. |

Use a hand clearance hint only during free reaches. Ease overshoot in after checking the actual prop and nearby body. Maintain small breathing or blink recovery where a full freeze looks like a dropped frame. Confirm that a silence selection does not produce mouth motion and a branch change cannot carry the previous gesture or expression into the new speaker.

## Rollout and review

1. Qualify hand opening, asymmetric grip, safe elbow bend and wrist alignment on actual shipped bodies. Run a matched close-up before changing any scene. Compare the skinned positions and contact targets.
2. Prove the sleeve correction on at least two bodies and a fitted and loose garment. Use the rest pose, intermediate bend, full bend and twist plus a real interaction. Check dress changes, correctives at zero, current tangent conventions and skin weights.
3. Route one authored scene through the existing dialogue owners. Reuse the Saturday exchange's line and chair marks. Exercise both player replies, Silence and Leave with the resumed campaign matching the original. Record speech closures on a released voiced scene in parallel with the radio scene's physical cue evidence.
4. Review one normal approach and one close-up with identical cuts for the before/after. Record what reads poorly at game distance, feet slipping, eye-line errors, hands obscuring faces and missed button releases. Confirm player play and artistic review independently of technical qualification.
5. Apply the accepted approach in small groups. Start with close ordinary exchanges, then dated visits and finally the ensemble. Check each scheduled variation, route arrival, spoken and silent paths, shared props and correctives within the same scene view. Preserve the option and clue behavior visible in the prior receipts.
6. Recheck steady-state animation cost and native clearances in a populated Harukiya and one public circulation route. Publish each implemented slice with its measured scope and keep open review work in the tracker.

## Extend the cycle to the first-person player

Use Lily's *First-Person Rubber-Hose Narcolepsy & Uncanny Stage-Acting System* brief as an acting reference. The first-person glove and Toon Lily's standing mirror are already installed. Keep the current player identity, outfit and ink-and-paint treatment under the Bible and current art direction. The brief's maid costume and facial redesign are visual examples.

| Layer | Apply to the current system | Installed proof |
| --- | --- | --- |
| Free hand acting | Begin with one existing authored beat. Give the glove an anticipation, a held silhouette in the lower frame, then a wrist-led release. Audition a light indirect arc and a small weighted droop using the existing rubber-hose spline. Keep wrist and shoulder endpoints pinned. Suppress decorative motion under an active reach, grab or held-item lease. | Compare the lower-frame silhouette in one interior in motion and at rest. Use the real click, travel and release on a fitting. Verify that prop contact, reach, target selection and inventory custody stay exact. |
| Body and reflection | Share the authored pose intent with `ToonPlayerAvatar` while the installed mirror is active. Start with shoulder and wrist timing and the existing eye/lid shapes where the installed rig exposes them. Let the glove or the reflected face carry the beat. Use existing lighting and reflection ownership. | Compare glove, held item and reflection together on the same beat. Check that the reflected body follows normal turns, the held item keeps its established attachment and the mirror resumes its idle budget after leaving. |
| Film cadence | Trial pose stepping only for unoccupied expressive channels through **K-V2-FILM-CADENCE**. The brief's 12, 18 and 24 fps are review rates. Keep camera, cursor, mechanical hands, input, simulation and event timing responsive at their existing rates. Keep clear silhouettes at both the natural and reduced-motion settings. | Compare native motion and stepped presentation under identical input. Include a held fitting and a readable object. Verify that an optional effect never delays contact or makes the camera move. |
| Sleep onset acting | Read gradual and sudden progress from `SleepPressureDirector`. Audition a softer wrist, a lower idle glove and a restrained eyelid shape on the existing presentation path. Respect Always Warn, protected calls and conversations, and safe release locations. Use the existing wake transition and audio ownership. Keep the Tenant's effects distinct from the medical condition. | Replay both legal onset forms, an interrupted onset during a protected conversation, and recovery. Check ordinary control restoration, committed work, held-item custody, camera orientation and accessibility settings. |

Use the existing first-person presentation and `PlayerAvatarHeldItems` for contact and held-item continuity. Start with free-hand anticipation and recovery on a normal V2 approach, then compare the same authored impulse in the mirror. Treat the reference's spline count, stretch ratio, bounce tempo and hold times as audition values. Reuse the current arm rig and rendered pose before adding complexity.

The proposal adds presentation to the animation queue. Independent emotion-triggered collapse, loss of control, forced floorward camera motion, a Fight Sleep binding, pressure reduction from player input and hallucination changes would alter current game rules. Keep those outside this pass. Use authored deterministic cues within the current view and onset owners. Any cue must release on interruption and may never spend time, displace the player, drop an item, suspend physical controls or grant a clue.

Advance from an existing glove and mirror comparison to one authored onset presentation only after the contact and camera behavior are verified. Record native playback, reduced-motion playback and the normal save/resume route separately from artistic acceptance.
