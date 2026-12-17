extends RefCounted
## Only replace a player's last committed copy after the whole new record is
## on disk. The sibling keeps the rename on the same volume.
static func commit(path: String, record: ConfigFile) -> bool:
	if path.is_empty() or DirAccess.dir_exists_absolute(path):
		return false
	var pending := path + ".tmp"
	var text := record.encode_to_text()
	if text.is_empty() or DirAccess.dir_exists_absolute(pending):
		return false
	var stream := FileAccess.open(pending, FileAccess.WRITE)
	if not stream:
		return false
	stream.store_string(text)
	stream.flush()
	var written := stream.get_error() == OK
	stream.close()
	if not written or FileAccess.get_file_as_string(pending) != text:
		return false
	return DirAccess.rename_absolute(pending, path) == OK
