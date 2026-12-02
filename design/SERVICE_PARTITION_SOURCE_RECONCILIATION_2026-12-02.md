# Service partition: consumed-source reconciliation

Evidence class: **INERT**

This is authoring provenance, not gameplay qualification or artistic acceptance.

The blockout change from main **74fee0fde** adds only `axis: z` and
`shared_wall_owner: F01_SERVICE_CORE` to the existing service-core door. The
complete parsed JSON is otherwise equal, including every space, dimension,
anchor, floor mask, service port and the separate public entrance door. A
comparison admitting exactly those two fields rejects entrance or floor drift.

The active city closure, streets, ground-apron and front-pavement fixtures now
bind this source projection. Existing **city_registration.derive_city_offsets**
and **city_ground_apron_geometry.street_cut_footprints** produce identical
results for old and new blockouts. The public entrance and every occupied-floor
projection used by the pavement builder/reviewer are equal. All other fixture
dependencies and published asset hashes were verified. Only source bindings
change; complete fixture physical payloads, masks, transforms, bounds, materials,
topology and measured quantities remain equal. The pavement review's original
fixture digest and the active street-paving fixture's two dependency digests
follow the metadata change. Original Blender construction records and historical
runtime receipts remain immutable; no native rebuild is claimed.

The front-trim discovery required actual renewal because it enumerates wall
instances. The existing **front_trim_layout_probe.gd** ran with the rendering
backend: 8,077 old instances become 8,071 actual instances, with changed records
confined to **F01_SERVICE_HALL** and **F01_SERVICE_CORE**. Its emitted snapshot is
preserved in **art/data/orison_v2/front_trim_layout_source.json**. Running the
existing `plan_v2_front_trim.plan` on that actual snapshot produces exactly the
unchanged runtime **front_lighting_trim.json**, including all 12 fittings and
their cut transforms. The focused front-trim suite passes five tests, including
rejection of absent or stale bindings. No fitted trim asset was regenerated.

After the hall-facing finish and small-viewport fallback follow-ups, the same
native discovery was repeated: all 8,071 records remain exactly equal and only
the blockout-script source binding changes. The complete runtime trim projection
and all five focused tests still pass. This second source discovery has its own
fresh native receipt; an earlier private wrapper receipt was accidentally
overwritten and is explicitly recorded as lost, not reconstructed.

Before another composed run, all 13 fixture checks in the surface test's existing
`preflight_spatial_test_bindings.py` admission pass. Fresh runtime and rendered
surface packets must still qualify the candidate; these authoring checks do not
promote any completeness status.
