extends Node

var debug_panel: DebugPanel
var audio_manager: AudioManager
# if replay_file is null it's normal gameplay behaviour
# Otherwise player and level manager will pick from this and go int playback mode
var replay_file: Replay = null

func _ready() -> void:
	var audio_scene = preload("res://scenes/audio_manager.tscn").instantiate()
	add_child(audio_scene)
	audio_manager = audio_scene
