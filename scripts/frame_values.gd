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
