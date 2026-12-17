extends "v4_walk.gd"

func story_scope():
	return ["v4_imported_audio", "Compare packed audio imports against local recordings"]

func run():
	if FileAccess.file_exists(folder.path_join("media.zip")):
		verify(false, "unmodified release required")
		_save_checks()
		quit(failures)
		return
	var proof = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("sources.json")))
	if not proof is Dictionary or not proof.has("tracks") or not proof.has("pack_sha256"):
		verify(false, "missing sources.json from prepare_v4_audio.py")
		_save_checks()
		quit(failures)
		return
	var pack := OS.get_executable_path().get_basename() + ".pck"
	verify(FileAccess.get_sha256(pack) == proof.pack_sha256 and proof.pack_sha256.length() == 64, "exact Windows pack")
	verify(proof.tracks.size() == 130, "130 distinct imported sounds")
	for path in proof.tracks:
		compare(path, proof.root.path_join(path), proof.tracks[path])
	compare("assets/audio/music/tony_rawks_ska.ogg", folder.path_join("score.ogg"), proof.rebuilt)
	_save_checks()
	quit(failures)

func compare(path, source, sha):
	var packed = load("res://" + path)
	if path.ends_with(".wav"):
		var cfg := ConfigFile.new()
		verify(cfg.load(source + ".import") == OK, "import options " + path)
		var settings = {}
		for key in cfg.get_section_keys("params"):
			settings[key] = cfg.get_value("params", key)
		var wav = AudioStreamWAV.load_from_file(source, settings)
		verify(FileAccess.get_sha256(source) == sha and packed is AudioStreamWAV and wav != null, "wave source " + path)
		if packed and wav:
			verify(wav.data.size() > 0 and packed.data == wav.data, "wave data " + path)
			verify(packed.format == wav.format and packed.stereo == wav.stereo and packed.mix_rate == wav.mix_rate and packed.get_length() == wav.get_length(), "wave timing " + path)
		return
	var local = AudioStreamOggVorbis.load_from_file(source)
	verify(FileAccess.get_sha256(source) == sha and packed is AudioStreamOggVorbis and local is AudioStreamOggVorbis, "source " + source.get_file())
	if packed == null or local == null:
		return
	var a = packed.packet_sequence
	var b = local.packet_sequence
	var packets = a.get("packet_data")
	var samples = a.get("granule_positions")
	verify(packets != null and packets.size() > 0 and packets == b.get("packet_data"), "packets " + source.get_file())
	verify(samples != null and samples.size() > 0 and samples == b.get("granule_positions") and packed.get_length() == local.get_length(), "timing " + source.get_file())
