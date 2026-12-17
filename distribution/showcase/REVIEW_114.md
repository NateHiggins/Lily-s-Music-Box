# Arrival guide during loading

Private Windows test profiles in C:/ov/reports/orison_showcase/qa/v4. The four runs used Shifts-101g and local script overlays. The screenshots and curtain.json show painted frames, including repeated stages. A captured image can lag the progress signal by a frame. The probe includes screenshot overhead.

| Run | Start to controls | Change |
| --- | ---: | --- |
| windows114aCurtain | 55.867 s | Original subtitle still advertised the roof and bar route |
| windows114bTips | 50.789 s | First V4 illustrated tips in fullscreen |
| windows114cWindow | 51.994 s | 1280 × 720 and corrected screenshot sampling |
| windows114dNarrow | 50.278 s | Requested 1024 × 720 with extra space reserved for title text |

All four reached the offline welcome menu. No progress reversal. Reviewed the four illustrated steps for the train, walking, saying hello and picking up a penny. The display reuses the park guide's copy and artwork. V3 retains its own title. The narrow test used the project's proportional canvas, so the physical window size and layout coordinates differ.

These runs do not prove a speedup. Long synchronous pauses and the time before the first presented screen remain visible costs. Check the final scripts in the installed build and ask new players which controls they remember after the first ride.
