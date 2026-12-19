extends Node
class_name ReplayPlayer

# Injects the values from the recording to the objects
@export var player: Player
@export var level_manager: LevelManager
@export var controls_hint: ControlsHint

var last_simulated_frame: FrameValues = null
var index = 0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if Global.replay_file != null:
		index = 0
		last_simulated_frame = Global.replay_file.frames[index]
		_show_frame(last_simulated_frame)
	if controls_hint == null:
		controls_hint = _find_controls_hint(level_manager.ui)
		if controls_hint == null:
			print("I HATE THIS")

func _find_controls_hint(root: Node) -> ControlsHint:
	for node in root.find_children("*", "", true, false):
		if node is ControlsHint:
			return node as ControlsHint
	return null

func _show_frame(frame: FrameValues) -> void:
	if controls_hint != null:
		controls_hint.set_replay_frame(frame)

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
	_show_frame(next_frame)
	if next_frame.p_finish_level:
		level_manager.on_give_up_button()
	last_simulated_frame = next_frame
