extends Control

@export var main_menu: Control
@export var levels: Array[PackedScene]

@onready var first_focus = $"VBoxContainer/Load Replay"
@onready var file_picker = $FileDialog

#called from main menu
func on_visible():
	first_focus.grab_focus()

func _on_load_replay_pressed() -> void:
	file_picker.popup_file_dialog()

func _on_file_dialog_file_selected(path: String) -> void:
	var file = FileAccess.open(path, FileAccess.READ)
	var data = JSON.parse_string(file.get_as_text())
	var replay = Replay.variant_to_replay(data)
	
	# For now, active only for "puzzle" levels, not for the runner mode
	if replay != null && replay.level.begins_with("Level"):
		var index = int((data.level as String).substr(5)) - 1
		Global.replay_file = replay
		get_tree().change_scene_to_packed(levels[index])
		

func _on_back_pressed() -> void:
	hide()
	main_menu.show()
	main_menu.on_visible()
