extends SceneTree
func uncompress(path):
	var bytes = FileAccess.get_file_as_bytes(path)
	if bytes.slice(0,4).get_string_from_ascii() != "RSCC" or bytes.decode_u32(4) != FileAccess.COMPRESSION_ZSTD:
		return PackedByteArray()
	var block = bytes.decode_u32(8)
	var length = bytes.decode_u32(12)
	var count = length / block + 1
	var start = 16+4*count
	var data = PackedByteArray()
	for i in count:
		var amount = bytes.decode_u32(16+i*4)
		var expected = mini(block,length-i*block)
		if expected > 0:
			data.append_array(bytes.slice(start,start+amount).decompress(expected,FileAccess.COMPRESSION_ZSTD))
		start += amount
	return data if data.size()==length else PackedByteArray()

func _initialize():
	var d = OS.get_environment("ORISON_SHOWCASE_QA")
	if d.is_empty() or not OS.get_user_data_dir().replace("\\","/").begins_with(d+"/"):
		quit(9)
		return
	var result = {}
	var bad = false
	for name in ["mae_kessler__c_over","teresa_vale__b_over"]:
		var old = uncompress(d+"/"+name+".old")
		var fresh = uncompress(d+"/"+name+".new")
		var changes = []
		if old.size() == fresh.size() and not old.is_empty():
			for i in old.size():
				if old[i]!=fresh[i]:
					changes.append(i)
		var valid = false
		if changes.size() > 0 and changes[-1]-changes[0]<8:
			for offset in range(maxi(0,changes[-1]-7),changes[0]+1):
				if old.decode_u64(offset)==ResourceUID.text_to_id("uid://fovvymtavlun") and fresh.decode_u64(offset)==ResourceUID.text_to_id("uid://ca0yprbc6mnli"):
					valid = true
		result[name] = {"old":FileAccess.get_sha256(d+"/"+name+".old"),"new":FileAccess.get_sha256(d+"/"+name+".new"),"original_size":old.size(),"new_size":fresh.size(),"bytes_changed":changes.size(),"diff":changes.slice(0,12),"only_texture_id":valid}
		bad = bad or not valid
	print(JSON.stringify(result))
	FileAccess.open(d+"/diff.json",FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
	quit(1 if bad else 0)
