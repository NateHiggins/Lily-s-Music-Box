# April concert · counter camera trial

## Why this shot

The [Preview 122 concert report](C:/ov/reports/orison_showcase/qa/v4/checks122a/concert-timing.json) had an interval of 116.26 ms after the bridge cut to the soda siphon in April. The camera saw less than two metres of the actual bar, yet its visibility range still reached 3,200 metres. A full city behind that wall can consume work without affecting the picture.

## Four shows on installed Preview 126

[Run record](C:/ov/reports/orison_showcase/qa/v4/windows126dRange/runtime_contract.json) · [Per-frame counters](C:/ov/reports/orison_showcase/qa/v4/windows126dRange/counter-frames.json)

Four complete performances in the same process passed 132 scripted checks. Only the April siphon shot had its far plane temporarily changed by the test. The probe restores the original range before the next angle. Windows, RTX 4080, Godot 4.7.1 custom, 3440 × 1440, VSync 1. These are engine post-draw intervals outside screenshot readback. Draw counts are frame monitor medians. They may lag the camera by a frame.

| Take | Far plane | Median draws | Intervals | Median ms | p95 ms | Longest ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [First](C:/ov/reports/orison_showcase/qa/v4/windows126dRange/1-04-04-fizz.jpg) | 3200 m | 10823 | 70 | 22.92 | 29.66 | 125.53 |
| [Second](C:/ov/reports/orison_showcase/qa/v4/windows126dRange/2-04-04-fizz.jpg) | 12 m | 2124 | 87 | 19.99 | 21.14 | 22.54 |
| [Third](C:/ov/reports/orison_showcase/qa/v4/windows126dRange/3-04-04-fizz.jpg) | 12 m | 2132 | 88 | 19.99 | 20.55 | 21.38 |
| [Fourth](C:/ov/reports/orison_showcase/qa/v4/windows126dRange/4-04-04-fizz.jpg) | 3200 m | 10816 | 76 | 22.54 | 25.84 | 29.48 |

The shorter range reduced median draw count by about 80 percent and improved typical frame timing. The first-take hitch did not recur on the last long-range take, so this does not prove its cause. The four stills retained the shelf, papers, bottle and flying figure. The animated nozzle and lighting differed between takes.

## Candidate

The source change in live_set.gd applies the short range only to the indoor fizz, dance, till, toast and smoke shots. Other angles and the exit restore the full city range. The player keeps a separate camera. Preview 126 on disk is unchanged.

## Five-show trial

[The second test](C:/ov/reports/orison_showcase/qa/v4/windows127bInserts/runtime_contract.json) ran all five songs in full with the candidate live_set.gd mounted over the installed 126 client. All 181 checks passed. It verified the player camera, the director range on each rendered live frame, the transition back to the full skyline, the final bow and the return to exploration. Visual review covered seven counter stills and the December marquee. January also contains a toast and belongs in the full-year retest.

| Show and insert | Clean intervals | Median ms | p95 ms | Maximum ms |
| --- | ---: | ---: | ---: | ---: |
| April, fizz | 85 | 19.94 | 21.22 | 97.91 |
| June, till | 111 | 19.98 | 20.49 | 21.36 |
| September, dance | 119 | 19.98 | 20.87 | 21.27 |
| October, smoke | 108 | 19.96 | 21.27 | 22.27 |
| December, till | 86 | 19.97 | 20.48 | 20.71 |
| December, toast | 106 | 19.94 | 21.44 | 22.91 |
| December, dance | 117 | 19.98 | 21.15 | 22.07 |

The first April transition still exceeded 90 ms. Keep the range change for sustained cost, especially September's dance. Keep the first-use issue open.

## Windows candidate

The [Preview 128 installer](C:/ov/releases/Orison-V4/Setup-128a/Please-Stay-on-the-Line-V4-Setup.exe) is 2,678,194,438 bytes. The [package comparison](C:/ov/reports/orison_showcase/qa/v4/checks128a/package.json) found only live_set.gd changed across 11,576 entries. Its bytes match the script in the five-show trial. The [observer kit](C:/ov/reports/orison_showcase/qa/v4/checks128a/observer/START-HERE.md) uses this version's hashes.

SHA-256 `2403D3CAED9EE2F80853D491BFC17E840183E9B5E82D4D3643E551D1E63890A2`

Installation verification for the new script is outstanding.
