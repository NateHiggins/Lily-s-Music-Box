# Street arrival · source after Preview 129

## First directions

[Roof, keyboard](C:/ov/reports/orison_showcase/qa/v4/windows131fHints/edge.jpg) · [simulated controller](C:/ov/reports/orison_showcase/qa/v4/windows131fHints/edge-pad.jpg) · [street](C:/ov/reports/orison_showcase/qa/v4/windows131fHints/landing.jpg)

The jump prompt takes precedence at the edge. Both hints at landing now point to Half Baked. A separate [station check](C:/ov/reports/orison_showcase/qa/v4/windows131hReturn/play.log) covers the return from the train. A physical controller and first-time players still need a pass.

## Street preparation

Two runs used the same full introduction and recorded the geometry at landing. [Original](C:/ov/reports/orison_showcase/qa/v4/windows131aLanding/play.log) and [staged](C:/ov/reports/orison_showcase/qa/v4/windows131eStaged/play.log) both returned street digest a1ed375868970983cbe64ec8414a339a66769f41f1053e656cb0748d8aaacfb3. The first street frame went from 1888 to 1756 ms. Mean roof frame times were 20.13 ms in both runs. This was a single comparison. The hitch remains open.

The scheduler checks its time allowance between surfaces. Individual surfaces can exceed that allowance. Immediate skips complete pending work synchronously. Run v4_street_clearance.gd with graphics enabled to test the window transforms.

## Installation evidence

The audit checks the Windows client files, shortcut report, launcher record, version and installation receipts. From 130 onward the verifier also records the installer and manifest hashes. [Independent verification on Preview 129](C:/ov/reports/orison_showcase/qa/v4/checks132a/link-check.json). Run test_v4_install_evidence.py to check deliberately mismatched receipts.

## Bodega stock

[Graphics comparison](C:/ov/reports/orison_showcase/qa/v4/windows132dRender/play.log) · [Stale recipe check](C:/ov/reports/orison_showcase/qa/v4/windows132eStale/play.log)

All six surface groups matched the freshly constructed arrays. One isolated graphics comparison measured 6.16 ms to mount and 127.23 ms to construct. Recheck the whole transition in the next package. These changes are absent from Setup 129.

After changing bodega_provisions.gd, run bake_bodega_stock.gd with the Windows release engine against the updated script in a fresh isolated ORISON_SHOWCASE_QA profile. Replace game/showcase/bodega_stock.res with the generated file after v4_stock_fit.gd passes. The library stores the normalized script hash. Changed or missing stock triggers local construction.
