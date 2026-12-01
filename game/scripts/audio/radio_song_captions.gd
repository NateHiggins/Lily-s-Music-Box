extends Node
## Lyric captions for the house broadcast: when a receiver the player is within earshot of (its own max_distance) is
## playing a sung record that has captions, the nearest one's position drives SongCaptions. Owned by AudioPolicy.

var _captions: Dictionary = {}


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d() if get_viewport() != null else null
	var best: AudioStreamPlayer3D = null
	var best_d := INF
	if camera != null:
		for player in OrisonV2Broadcast.listeners():
			if not player.playing or not SongCaptions.SOURCES.has(str(player.get_meta("broadcast_record", ""))):
				continue
			var reach := player.max_distance if player.max_distance > 0.0 else 12.0
			var d := camera.global_position.distance_to(player.global_position)
			if d <= reach and d < best_d:
				best = player
				best_d = d
	for song: String in _captions:
		if best == null or str(best.get_meta("broadcast_record", "")) != song:
			(_captions[song] as SongCaptions).update(0.0, false)
	if best == null:
		return
	var song := str(best.get_meta("broadcast_record", ""))
	if not _captions.has(song):
		_captions[song] = SongCaptions.new(song)
	(_captions[song] as SongCaptions).update(best.get_playback_position(), true)
