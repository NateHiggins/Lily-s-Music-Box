extends "v4_year_live.gd"

# Run all five counter setups in complete songs, through the final bow.
const TARGETS = ["fizz", "dance", "till", "toast", "smoke"]
var observed = {}
var mismatches = 0
var player_range = 0.
var director


func story_scope():
	return ["v4_counter_inserts", "Counter inserts, full skyline, unchanged player eye and restored range after exit"]


func _start_voice_check(bar):
	super(bar)
	mismatches = 0
	director = bar.director
	player_range = director.player_eye.far
	RenderingServer.frame_post_draw.connect(_inspect)


func _inspect():
	var k = director.mark
	if k < 0:
		return
	var label = director.cuts[k][1]
	var insert = label in TARGETS and not director.is_outside(k)
	if not is_equal_approx(director.far, 12.0 if insert else 3200.0) or not is_equal_approx(player_range, director.player_eye.far):
		mismatches += 1
	if insert:
		observed[label] = true


func _end_voice_check(song):
	RenderingServer.frame_post_draw.disconnect(_inspect)
	verify(mismatches == 0, song + " camera ranges on live frames")
	verify(is_equal_approx(director.far, 3200.), song + " range after bow")
	super(song)


func _save_checks():
	for label in TARGETS:
		verify(observed.has(label), label + " present in live set")
	super()
