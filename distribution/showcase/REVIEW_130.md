# Private review 130 · street entry and station sound

These are local trials against the Preview 129 Windows client with replacement scripts. They do not change its installer. The installed release run has a separate record.

## Street

The restart trial loads a copied test profile, selects solo, ends the roof immediately, lands, and reopens two purchased papers. It intentionally skips normal exploration. It is useful for finding transition costs, but it cannot describe a first-time player's experience. [Timing and geometry checks](C:/ov/reports/orison_showcase/qa/v4/checks130a/review.json).

* [Instrumented baseline](C:/ov/reports/orison_showcase/qa/v4/windows130kDeep/play.log) recorded 1,492 ms of synchronous street construction and a 2,202 ms street frame. The grocery, station and midground work account for much of construction. Some delays move between adjacent calls. Do not sum per-function maxima from different runs.
* Changing cylinder counts and mesh reads, and assembling the grocery detached, left total construction around 1.46–1.48 seconds. Neither trial is retained. Suspending secondary viewports at startup still left a [4.53 second wait](C:/ov/reports/orison_showcase/qa/v4/windows130jViews/play.log) between render signals. Keep the original startup behavior.
* The optional visit logger now records time in paused interfaces. The reader stayed responsive during six seconds of open-page time. It had previously appeared as one slow frame. The street delay remains measurable.

## Sound

[Station check](C:/ov/reports/orison_showcase/qa/v4/windows130nWave/runtime_contract.json) and [wave comparison](C:/ov/reports/orison_showcase/qa/v4/windows130mChimes/play.log). The 18 station fixtures share six immutable recordings through a bounded bank. Position, volume, pitch and playback remain independent. All eleven sampled frequencies matched the prior PCM byte for byte. Cycling beyond the limit retained the first voice and regenerated its original samples.

The isolated station setup took 16,059 microseconds before and 5,413 after, one measurement each. In a full replay the station mount took 137 ms, down from 151 ms. The slow street frame was still 2,166 ms. These single observations do not establish a general frame rate improvement.

## Stage

The [February and October check](C:/ov/reports/orison_showcase/qa/v4/windows130dGear/) moves the microphone and gramophone out of the piano portrait. A static triangle comparison found no intersections with neighbouring stage equipment. It does not check every frame of animated movement.

## Grocery

The [graphics comparison](C:/ov/reports/orison_showcase/qa/v4/windows130rGPU/play.log) created the original and revised assemblies in the same running client, in that order, four times. It compared all mesh channels for six shelf groups and 37 rear fixture groups on the first pair. All matched. Shelf assembly now transforms positions in bulk and edits existing tangent and index buffers. Rear fittings use bulk positions, colours and finish attributes.

With rendering enabled the middle two shelf times averaged 133 ms before and 82 ms after. The first pair went the other way, 110 ms before and 127 ms after. Rear fixture medians were 46 and 36 ms. [Shelf CPU check](C:/ov/reports/orison_showcase/qa/v4/windows130pBake/play.log) and [rear CPU check](C:/ov/reports/orison_showcase/qa/v4/windows130qRear/play.log) ran separately without rendering. Recheck the complete street transition after packaging. These isolated timings do not predict first-use latency.
