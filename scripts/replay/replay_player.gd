extends Node
class_name ReplayPlayer

# Injects the values from the recording to the objects
@export var player: Player
@export var level_manager: LevelManager

var last_simulated_frame: FrameValues = null
var index = 0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if Global.replay_file != null:
		index = 0
		last_simulated_frame = Global.replay_file.frames[index]

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if Global.replay_file == null:
		return
	if index + 1 >= Global.replay_file.frames.size():
		level_manager.on_give_up_button()
		set_process(false)
		return
	
	index += 1
	var next_frame = Global.replay_file.frames[index]
	var recorded_delta = next_frame.time - last_simulated_frame.time
	player._physics_process_replay(recorded_delta, next_frame)
	if next_frame.p_finish_level:
		level_manager.on_give_up_button()
	last_simulated_frame = next_frame
