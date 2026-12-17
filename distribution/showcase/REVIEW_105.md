# V4 pass 105 · First errand and household recovery

Source changes for the next private Windows build. Preview 103a is unchanged. Evidence is under C:/ov/reports/orison_showcase/qa/v4. Tests used isolated profiles and the 101g client with script overlays, with no access to a live player profile.

## Half Baked

The quart has a red foil cap, a gold and cream seal, and a matching enamel shelf ticket. The same cap and seal appear on the first-person copy. A player facing away from the register gets a turn cue. Solo reach stays generous. Look back toward the register and the handoff prompt returns. The pair handoff and payout rules are unchanged.

- windows105aMilk passed 36 checks but carried.jpg revealed an immediate delivery prompt while the player still faced the milk shelf. The ticket was also partly hidden.
- windows105eTurn passed 37 checks after moving the ticket forward and changing the cue. Compare shelf.jpg, carried.jpg and till.jpg.
- windows105jMilk passed 37 checks on the combined changes. The menu was ready after 48.412 seconds. Skipped the ride, walked off the roof, delivered the marked milk and completed the arcade relay. On disk the prior generation holds chapter 3 and 5¢, the primary holds chapter 4 and 4¢. Both include the full checkpoint marker.

## Preventing lost progress

A blank settings file could load successfully. An incomplete file could also replace a good backup when progress was saved again. windows105bBefore failed 18 of 22 checks on deliberately damaged profiles. windows105cRecover passed the same 22 after the first fix.

An evening must now have an integer chapter and purse. Known optional fields must be integers if present. New writes include full_checkpoint before the other fields and require all six values. Older files with only chapter and purse still work. This cannot distinguish an old file truncated just after those two fields from a legitimate early save. It does not detect arbitrary edits that leave valid integers.

The title reads valid household history for unlocks without modifying it. When play starts, a valid backup can restore a missing or invalid primary. Damaged primary bytes go to a verified .damaged-<SHA256> copy before replacement. If neither generation can be read, the evening shows a save warning and leaves both files alone. This protection covers the evening checkpoint. The personal phone, wardrobe and ticket files use separate storage.

- windows105fRecovery passed 37 checks covering five damaged primary files, read-only previews, backup retention, the next save, restart and two unusable generations.
- windows105gHousehold passed 27 checks for legacy data, interrupted replacement, failed writes, retries, local multiplayer role changes and duplicate payouts. Its test copy loads the updated table after mounting the package. The two endpoints used loopback.
- windows105hRestore failed three checks. A preload in the walking test could bind the old table before applying the overlay. The household came back with 31¢ and no miniatures. The harness now resolves the table on first use and the recovery test checks the loaded method explicitly.
- windows105iRestore passed 36 checks. The fixture used a copy of the completed windows103eCases household as backup, a primary cut off after the balance and no wardrobe file. Verified the furnishing unlock before entering solo, all six answers, the portrait, six miniatures, 13¢, and all six discovery stops without duplicate pay. Approaches were staged. The resulting save has visits=63. The damaged file matched the hash in its filename.

The final two world tests used the same 14 current source files. The in-memory pack directory passed reverse checks for stale redirects and compiled scripts. Eight packing tests passed. Rebuild and verify a real installer before shipping. A blind session is still needed to assess discoverability and wording.
