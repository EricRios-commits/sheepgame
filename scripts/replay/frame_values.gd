class_name FrameValues
# This is a pure data class, no functions should be here

var time: float
var percentage: float
var p_move_direction: Vector2
var p_jump: bool
var p_camera_turn: float
var p_sprint: bool
var p_finish_level: bool

func to_dictionary():
	return {
		"time": time,
		"percentage": percentage,
		"player": {
			"speed": p_move_direction,
			"jump": p_jump,
			"sprint": p_sprint,
			"camera_turn": p_camera_turn,
			"finish": p_finish_level
		}
	}

static func variant_to_frame_values(frame: Variant) -> FrameValues:
	if frame is not Dictionary:
		return null
	
	var frameAsDict = frame as Dictionary
	var result = FrameValues.new()
	
	# General values
	if not frameAsDict.has("time") || frameAsDict.time is not float:
		return null
	result.time = frameAsDict.time
	#print("Time is valid")
	
	if not frameAsDict.has("percentage") || frameAsDict.percentage is not float:
		return null
	result.percentage = frameAsDict.percentage
	#print("percentage is valid")
		
	if not frameAsDict.has("player") || frameAsDict.player is not Dictionary:
		return null
	#print("player is valid")
	
	# Player inputs
	var player_inputs = frameAsDict.player as Dictionary
	if not player_inputs.has("speed") || player_inputs.speed is not String :
		return null
	
	var regex = RegEx.create_from_string(r"\((.*),(.*)\)")
	var regex_match = regex.search(player_inputs.speed)
	if regex_match == null || regex_match.get_group_count() != 2:
		return null
	
	result.p_move_direction = Vector2(float(regex_match.get_string(1)), float(regex_match.get_string(2)))
	#print("speed is valid")
	
	if not player_inputs.has("jump") || player_inputs.jump is not bool:
		return null
	result.p_jump = player_inputs.jump
	#print("jump is valid")
	
	if not player_inputs.has("sprint") || player_inputs.sprint is not bool:
		return null
	result.p_sprint = player_inputs.sprint
	#print("sprint is valid")
	
	if not player_inputs.has("camera_turn") || player_inputs.camera_turn is not float:
		return null
	result.p_camera_turn = player_inputs.camera_turn
	#print("camera is valid")
	
	if not player_inputs.has("finish") || player_inputs.finish is not bool:
		return null
	result.p_finish_level = player_inputs.finish
	#print("finish is valid")
	
	return result
