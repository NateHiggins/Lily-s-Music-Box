# Private Preview 129 · alternate finishes

[Windows pack](C:/ov/reports/orison_showcase/qa/v4/checks129a/package.json) · [Imported materials](C:/ov/reports/orison_showcase/qa/v4/checks129a/finish-review.json) · [Studio light](C:/ov/reports/orison_showcase/qa/v4/windows129aFinishes/key.jpg) · [Grazing light](C:/ov/reports/orison_showcase/qa/v4/windows129aFinishes/rake.jpg)

## Why the old inventory missed these

The release inventory followed the primary surfaces. The apartment also binds alternate finishes through compiled rooms. Of 330 maps changed in 11d43ca27, Preview 128 carried 189 matching import paths. Of those, 101 source files still matched that revision. A shared revision alone cannot identify their source plates.

[Source assignment check](C:/ov/reports/orison_showcase/qa/v4/checks128a/historical-dependencies.json) · [Compiled references](C:/ov/reports/orison_showcase/qa/v4/checks128a/historical-references.json)

Matching the historical generator's slot assignments to changed input paths identified 23 unchanged maps across eight alternate families. I replaced all three maps in each family so colour, relief and gloss use one coherent recipe. The main bakelite finish remains procedural. Concrete and slab moved to the separate trowelled source in 44840e5da. This check covers mapped historical inputs. It cannot establish rights or rule out every indirect reuse.

## What changed in V4

The [generator](generate_v4_finishes.py) produces tileable surfaces from periodic noise and explicit palette values. It reads import settings only. The two lighting views show bakelite, chrome, lacquer and oxblood vinyl above the olive and red bar walls, stair paint and violet felt. A second generation reproduced all 24 PNG hashes. [Negative tests](C:/ov/reports/orison_showcase/qa/v4/checks129a/recipe-test.json) rejected modified inputs, a stale stamp and damaged compiled data.

The Windows pack has 11,576 members. Exactly 24 compressed textures changed relative to 128. The original resource paths and IDs remain intact. No old replacement checksum remains in the directory. File growth equals the sum of the aligned replacement size differences. The base export, previous installers and working game assets were preserved. See [build instructions](README.md) for the isolated import step.

The [staged Windows check](C:/ov/reports/orison_showcase/qa/v4/windows129aFinishes/runtime_contract.json) passed 28 checks including all surface dimensions and loading the compiled first floor and interior. Spheres show how the maps respond to light. They cannot establish the appearance of every finished room.

## Limits and follow-up

The [remaining 114 imports from Preview 128](C:/ov/reports/orison_showcase/qa/v4/checks128a/legacy-check/verified.json) reproduced 106 files exactly. For eight files, [decoded differences](C:/ov/reports/orison_showcase/qa/v4/checks128a/legacy-check/decoded.json) were confined to 16–366 pixels per file across all mip levels. No cause has been established. These eight are separate from the new recipes.

The initial packaging pass retained the prior version label. That copy was withdrawn before installation. The [negative label check](C:/ov/reports/orison_showcase/qa/v4/checks129a/label-result.json) shows the offline verifier rejecting that file despite matching checksums. Require the corrected Windows product version and a complete installed run before promotion. Keep licensing review, real first-time player visits, second-PC testing and performance review open.
