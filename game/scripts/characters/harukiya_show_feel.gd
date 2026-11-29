extends RefCounted
## The song's beat and swell, read from the authored map that
## tools/build_harukiya_show_feel.py writes. Pure functions of song time, so a
## film can seek any frame and the bar sees the same motion as the take.
const DATA := "res://data/orison_v2/harukiya_show_feel.json"

var beats := PackedFloat64Array()
var energy := PackedFloat32Array()
var beats_per_bar := 4
var bpm := 66.5


func load_map() -> bool:
	var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if decoded is not Dictionary or int(decoded.get("schema_version", 0)) != 1:
		return false
	# A map made from another recording would put every nod off the beat.
	var song := str(decoded.get("song", ""))
	if not song.begins_with("res://"):
		return false
	if FileAccess.file_exists(song) and FileAccess.get_sha256(song) != str(decoded.get("song_sha256", "")):
		return false
	var rows: Array = decoded.get("beats", [])
	var levels: Array = decoded.get("energy", [])
	if rows.size() < 8 or rows.size() != levels.size():
		return false
	for index in rows.size():
		beats.append(float(rows[index]))
		energy.append(clampf(float(levels[index]), 0.0, 1.0))
		if index > 0 and beats[index] <= beats[index - 1]:
			return false
	bpm = float(decoded.get("bpm", bpm))
	beats_per_bar = maxi(int(decoded.get("beats_per_bar", 4)), 1)
	return true


## Continuous beat count: 3.25 is a quarter of the way past the fourth beat.
func position(seconds: float) -> float:
	if beats.is_empty():
		return seconds * bpm / 60.0
	var period := 60.0 / bpm
	if seconds <= beats[0]:
		return (seconds - beats[0]) / period
	var last := beats.size() - 1
	if seconds >= beats[last]:
		return float(last) + (seconds - beats[last]) / period
	var index := beats.bsearch(seconds, false) - 1
	return float(index) + (seconds - beats[index]) / (beats[index + 1] - beats[index])


## 1 on the beat, falling away through it; `sharpness` shapes how fast.
func pulse(seconds: float, sharpness := 5.0) -> float:
	return exp(-fposmod(position(seconds), 1.0) * sharpness)


## Side to side over two beats, -1..1, eased through each turn.
func sway(seconds: float, offset := 0.0) -> float:
	return sin(PI * (position(seconds) + offset))


## How full the music is, 0..1, eased between beats.
func level(seconds: float) -> float:
	if energy.is_empty():
		return .5
	var at := clampf(position(seconds), 0.0, float(energy.size() - 1))
	var index := floori(at)
	var next := mini(index + 1, energy.size() - 1)
	return lerpf(energy[index], energy[next], smoothstep(0.0, 1.0, at - float(index)))
