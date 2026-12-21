class_name Replay

var level := ""
var frames: Array[FrameValues] = []

static func variant_to_replay(data: Variant) -> Replay:
	if data is not Dictionary:
		return null
	
	#print("Variant is a dictionary")
	var dataAsDictionary = data as Dictionary
	
	if not dataAsDictionary.has("level") || not dataAsDictionary.has("frames"):
		return null
	#print("Dictionary has .level and .frames")
	
	if dataAsDictionary.level is not String || dataAsDictionary.frames is not Array:
		return null 
	
	#print(".level and .frames have the correct types")
	
	var result = Replay.new()
	result.level = data.level
	
	for frame in dataAsDictionary.frames:
		var parsed_frame = FrameValues.variant_to_frame_values(frame)
		if parsed_frame == null:
			return null
		#print("parsed frame is valid")
		result.frames.append(parsed_frame)
	
	return result
	
