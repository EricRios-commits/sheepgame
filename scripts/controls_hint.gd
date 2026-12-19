class_name ControlsHint
extends Control

const ACTIONS := ["move_forward", "move_left", "move_back", "move_right", "camera_left", "camera_right", "jump"]
const KEY_SIZE := Vector2(44.0, 44.0)
const SPACE_SIZE := Vector2(144.0, 38.0)
const PRESS_TRANSITION := 0.16

const KEY_SHADOW := Color(0.07, 0.12, 0.12, 0.95)
const KEY_RIM := Color(0.30, 0.43, 0.38)
const KEY_FACE := Color(0.50, 0.61, 0.52)
const KEY_HIGHLIGHT := Color(0.69, 0.78, 0.68)
const PRESSED_RIM := Color(0.72, 0.78, 0.73)
const PRESSED_FACE := Color(0.98, 0.98, 0.95)
const TEXT_LIGHT := Color(0.96, 0.96, 0.89)
const TEXT_DARK := Color(0.16, 0.25, 0.22)

const REPLAY_AXIS_THRESHOLD := 0.25

var _press_progress: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

var _replay_frame: FrameValues = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var changed := false
	for index in ACTIONS.size():
		var target := 1.0 if _is_action_down(ACTIONS[index]) else 0.0
		var next := move_toward(_press_progress[index], target, delta / PRESS_TRANSITION)
		if next != _press_progress[index]:
			_press_progress[index] = next
			changed = true
	if changed:
		queue_redraw()

func _is_action_down(action: String) -> bool:
	if _replay_frame == null:
		return Input.is_action_pressed(action)
	print("THERES A PLACE IN YOUR HEART")
	match action:
		"move_forward":
			return _replay_frame.p_move_direction.y < -REPLAY_AXIS_THRESHOLD
		"move_back":
			return _replay_frame.p_move_direction.y > REPLAY_AXIS_THRESHOLD
		"move_left":
			return _replay_frame.p_move_direction.x < -REPLAY_AXIS_THRESHOLD
		"move_right":
			return _replay_frame.p_move_direction.x > REPLAY_AXIS_THRESHOLD
		"camera_left":
			return _replay_frame.p_camera_turn > REPLAY_AXIS_THRESHOLD
		"camera_right":
			return _replay_frame.p_camera_turn < -REPLAY_AXIS_THRESHOLD
		"jump":
			return _replay_frame.p_jump
	return false

func set_replay_frame(frame: FrameValues) -> void:
	_replay_frame = frame

func _draw() -> void:
	var offset = Vector2(0,-50)
	
	_draw_key(Vector2(65, 0) + offset, KEY_SIZE, _action_label(0), 0, 22)
	_draw_key(Vector2(15, 50) + offset, KEY_SIZE, _action_label(1), 1, 22)
	_draw_key(Vector2(65, 50) + offset, KEY_SIZE, _action_label(2), 2, 22)
	_draw_key(Vector2(115, 50) + offset, KEY_SIZE, _action_label(3), 3, 22)
	_draw_key(Vector2(15, 100) + offset, SPACE_SIZE, _action_label(6), 6, 15)

	_draw_key(Vector2(203, 50) + offset, KEY_SIZE, _action_label(4), 4, 22)
	_draw_key(Vector2(261, 50) + offset, KEY_SIZE, _action_label(5), 5, 22)


func _action_label(index: int) -> String:
	for event in InputMap.action_get_events(ACTIONS[index]):
		if event is InputEventKey:
			return (event.as_text_physical_keycode() if event.physical_keycode != 0 else event.as_text_keycode()).to_upper()
	return ACTIONS[index].replace("_", " ").to_upper()


func _draw_key(pos: Vector2, key_size: Vector2, label: String, index: int, font_size: int) -> void:
	var amount := smoothstep(0.0, 1.0, _press_progress[index])
	var depth := 2.0 * amount
	var shadow := _cut_corners(Rect2(pos + Vector2(0, 4), key_size), 5.0)
	var rim := _cut_corners(Rect2(pos, key_size), 5.0)
	var face := _cut_corners(Rect2(pos + Vector2(2, 2 + depth), key_size - Vector2(4, 6)), 4.0)

	draw_colored_polygon(shadow, KEY_SHADOW)
	draw_colored_polygon(rim, KEY_RIM.lerp(PRESSED_RIM, amount))
	draw_colored_polygon(face, KEY_FACE.lerp(PRESSED_FACE, amount))
	draw_line(pos + Vector2(8, 3 + depth),
		pos + Vector2(key_size.x - 8, 3 + depth),
		KEY_HIGHLIGHT.lerp(PRESSED_FACE, amount), 1.0, true)
	draw_string(get_theme_default_font(), pos + Vector2(2, key_size.y * 0.7 + depth), label,
		HORIZONTAL_ALIGNMENT_CENTER, key_size.x - 4, font_size,
		TEXT_LIGHT.lerp(TEXT_DARK, amount))


func _cut_corners(rect: Rect2, cut: float) -> PackedVector2Array:
	var x := rect.position.x
	var y := rect.position.y
	var right := rect.end.x
	var bottom := rect.end.y
	return PackedVector2Array([
		Vector2(x + cut, y), Vector2(right - cut, y),
		Vector2(right, y + cut), Vector2(right, bottom - cut),
		Vector2(right - cut, bottom), Vector2(x + cut, bottom),
		Vector2(x, bottom - cut), Vector2(x, y + cut),
	])
