extends RefCounted
## Tap marks in seconds from the needle drop, keyed by record_shelf.json ID.
## Measured the opening 24 seconds of each library Ogg with four-band spectral
## flux and pulse autocorrelation. Checked the seasonal charts where available.
## Use half-time on fast sides. Keep the pulse through the quiet Canopy break.
const MARKS := {
	"properly_labeled": [2.27, 3.26, 4.25, 5.26, 6.26, 7.26, 8.26, 9.26],
	"kindness_for_the_unseen": [2.03, 2.89, 3.75, 4.60, 5.46, 6.32, 7.18, 8.03],
	"mina_s_midday_quest": [2.46, 3.28, 4.07, 4.88, 5.69, 6.49, 7.29, 8.09],
	"the_third_thread": [1.94, 3.08, 4.22, 5.37, 6.51, 7.65, 8.80, 9.94],
	"that_was_selection": [1.82, 2.65, 3.48, 4.31, 5.15, 5.99, 6.82, 7.65],
	"under_the_canopy": [2.48, 3.23, 3.98, 4.76, 5.49, 6.28, 6.94, 7.71],
	"grease_under_my_nails": [2.19, 3.39, 4.59, 5.79, 6.99, 8.19, 9.39, 10.59],
	"stripes_of_velvet": [1.98, 2.61, 3.24, 3.87, 4.50, 5.13, 5.78, 6.40],
	"the_quarterly_audit": [2.36, 3.50, 4.64, 5.79, 6.93, 8.07, 9.21, 10.36],
	"a_threat_in_the_blue": [2.02, 2.74, 3.47, 4.19, 4.91, 5.64, 6.36, 7.08],
	"felt_correct": [1.99, 2.69, 3.39, 4.09, 4.79, 5.49, 6.18, 6.88],
	"after_the_last_elevator": [2.02, 2.94, 3.86, 4.78, 5.70, 6.62, 7.54, 8.46],
	"a_calculated_deviation": [1.97, 2.84, 3.71, 4.59, 5.46, 6.33, 7.21, 8.08],
	"the_space_between": [2.51, 3.35, 4.19, 5.01, 5.85, 6.67, 7.52, 8.34],
	"glorious_stain": [2.27, 3.13, 3.97, 4.81, 5.61, 6.50, 7.36, 8.20],
	"the_discipline_of_shadows": [2.38, 3.11, 3.85, 4.56, 5.28, 6.01, 6.74, 7.46],
	"no_subject_line": [2.04, 2.98, 3.96, 4.90, 5.88, 6.82, 7.80, 8.74],
	"ancient_angles": [1.91, 2.53, 3.13, 3.74, 4.36, 4.97, 5.58, 6.20],
	"am_maintenance": [2.51, 3.33, 4.15, 4.97, 5.79, 6.60, 7.41, 8.23],
	"amber_rivers": [2.49, 3.26, 4.02, 4.79, 5.56, 6.32, 7.10, 7.89],
	"bloom_in_the_quiet": [2.28, 2.98, 3.69, 4.39, 5.10, 5.81, 6.52, 7.22],
	"desk_lamp_confessions": [2.46, 3.27, 4.47, 5.67, 6.46, 7.25, 8.06, 8.86],
	"glass_orchard": [2.16, 3.14, 4.09, 5.01, 5.92, 6.87, 7.80, 8.65],
	"golden_hour_blinds": [2.51, 3.31, 4.12, 4.93, 5.73, 6.54, 7.35, 8.15],
	"gravity_in_the_grain": [2.17, 2.83, 3.50, 4.17, 4.84, 5.50, 6.17, 6.84],
	"linen_and_salt": [1.93, 2.68, 3.43, 4.18, 4.94, 5.68, 6.43, 7.20],
	"living_with_the_motor": [1.80, 2.53, 3.26, 3.99, 4.72, 5.45, 6.19, 6.91],
	"paper_sleep": [1.87, 2.73, 3.60, 4.45, 5.31, 6.17, 7.03, 7.88],
	"porcelain_blooms": [2.30, 2.93, 3.56, 4.19, 4.82, 5.45, 6.08, 6.70],
	"rest_within_the_tide": [2.28, 3.11, 3.96, 4.80, 5.62, 6.45, 7.28, 8.13],
	"signed_in_white": [2.18, 2.78, 3.38, 3.98, 4.87, 5.48, 6.37, 6.97],
	"slow_stirring_morning": [2.49, 3.26, 4.03, 4.80, 5.57, 6.33, 7.11, 7.89],
	"someone_bigger_is_holding": [2.16, 2.95, 3.80, 4.57, 5.36, 6.16, 6.94, 7.74],
	"velvet_firelight": [2.17, 3.13, 4.10, 5.02, 6.03, 7.04, 8.04, 9.06],
	"waiting_for_the_cloudburst": [2.62, 3.46, 4.32, 5.17, 6.02, 6.88, 7.73, 8.59],
	"wishes_in_the_glass": [2.50, 3.30, 4.11, 4.89, 5.71, 6.49, 7.30, 8.10],
}


static func notes(track_id: String) -> PackedFloat32Array:
	# A new pressing can play normally until its own marks have been added.
	return PackedFloat32Array(MARKS.get(track_id, []))
