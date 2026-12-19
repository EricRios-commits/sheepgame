class_name ReplayRecorder
extends Node

var level_manager: LevelManager # Set by code, not through the inspector

var data: Array[FrameValues] = []
var is_recording = false
var time_reference = 0

var _file_output: FileAccess = null
var _first_entry = true

func start_recording(replay_name: String, level_name: String):
	is_recording = true
	time_reference = 0
	_file_output = FileAccess.open(replay_name, FileAccess.WRITE)
	_first_entry = true
	_file_output = FileAccess.open(replay_name, FileAccess.WRITE)
	if _file_output == null:
		push_error("[ReplayRecorder] Cannot open '%s': %s" % [replay_name, error_string(FileAccess.get_open_error())])
	if _file_output != null:
		_write_prologue(_file_output, level_name)

func _physics_process(delta: float) -> void:
	if (not is_recording) or (_file_output == null):
		return
	
	_write_frame(_file_output)
	time_reference += delta
	_first_entry = false

func stop_recording():
	is_recording = false
	# Flush to file
	if _file_output != null:
		_write_frame(_file_output)
		_write_epilogue(_file_output)
		_file_output.close()
		
func _write_prologue(file, level_name: String):
	file.store_string("{\"level\":\"%s\",\"frames\":[" % level_name)

func _write_frame(file):
	var this_frame = FrameValues.new()
	this_frame.time = time_reference
	this_frame.percentage = level_manager.last_percentage
	this_frame.p_move_direction = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	this_frame.p_jump = Input.is_action_pressed("jump")
	this_frame.p_camera_turn = Input.get_axis("camera_right", "camera_left") 
	this_frame.p_sprint = Input.is_action_pressed("sprint")
	this_frame.p_finish_level = Input.is_action_pressed("finish_level")
	
	if not _first_entry:
		file.store_string(",\n")
	file.store_string(JSON.stringify(this_frame.to_dictionary()))

func _write_epilogue(file):
	file.store_string("]}")
