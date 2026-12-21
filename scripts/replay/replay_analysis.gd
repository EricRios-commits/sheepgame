class_name ReplayAnalysis extends Node3D

const REPLAY_STEP_METHOD := &"_physics_process_replay"
const AUTO_RECORD_PROPERTY := &"start_recording_automatically"
const STAR_PERCENTAGES_PROPERTY := &"star_percentages"

@export_dir var replay_directory_path := "res://replays"
@export_dir var heatmap_directory_path := "user://heatmaps"
## Element 0 is Level1, element 1 is Level2, and so on.
@export var levels: Array[PackedScene]
@export var heatmap_gradient: Gradient
@export_range(1, 16) var simulation_speed := 8
@export_range(512, 4096) var image_resolution := 2048
@export_range(1, 16) var heat_cell_pixels := 4
@export_range(1, 16) var heat_radius_cells := 3

var replay_dictionary: Dictionary[String, Array] = {}
var run_timestamp := Time.get_datetime_string_from_system().replace(":", "-")


func _ready() -> void:
	recursively_parse_replays(replay_directory_path)
	DirAccess.make_dir_recursive_absolute(heatmap_directory_path)
	var original_ticks_per_second := Engine.physics_ticks_per_second
	var original_max_steps_per_frame := Engine.max_physics_steps_per_frame
	var original_time_scale := Engine.time_scale
	Engine.physics_ticks_per_second = original_ticks_per_second * simulation_speed
	Engine.max_physics_steps_per_frame = original_max_steps_per_frame * simulation_speed
	Engine.time_scale = original_time_scale * simulation_speed
	for level_name in replay_dictionary:
		await analyze_level(level_name)
	Engine.physics_ticks_per_second = original_ticks_per_second
	Engine.max_physics_steps_per_frame = original_max_steps_per_frame
	Engine.time_scale = original_time_scale
	print("Heatmaps saved to %s" % ProjectSettings.globalize_path(heatmap_directory_path))


func recursively_parse_replays(directory_path: String) -> void:
	var directory := DirAccess.open(directory_path)
	if directory == null:
		push_error("Cannot open directory %s: %s" % [directory_path, error_string(DirAccess.get_open_error())])
		return
	for subdirectory_name in directory.get_directories():
		recursively_parse_replays(directory_path.path_join(subdirectory_name))
	for file_name in directory.get_files():
		parse_replay_file(directory_path.path_join(file_name))


func parse_replay_file(file_path: String) -> void:
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		push_error("Cannot open file %s: %s" % [file_path, error_string(FileAccess.get_open_error())])
		return
	var replay := Replay.variant_to_replay(JSON.parse_string(file.get_as_text()))
	if replay == null or not replay.level.begins_with("Level"):
		return
	var empty_level_data: Array[Replay] = []
	var level_data: Array[Replay] = replay_dictionary.get_or_add(replay.level, empty_level_data)
	level_data.push_back(replay)


func analyze_level(level_name: String) -> void:
	var level_index := level_name.trim_prefix("Level").to_int() - 1
	if level_index < 0 or level_index >= levels.size() or levels[level_index] == null:
		push_warning("No scene assigned for %s" % level_name)
		return
	var trajectories: Array[PackedVector3Array] = []
	for replay: Replay in replay_dictionary[level_name]:
		trajectories.append(await simulate_replay(levels[level_index], replay))
	await render_heatmap(level_name, levels[level_index], trajectories)


func create_level_viewport() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(image_resolution, image_resolution)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	return viewport


func find_level_manager(level: Node) -> Node:
	var candidates := level.find_children("*", "", true, false)
	candidates.push_front(level)
	for node in candidates:
		if node.get(STAR_PERCENTAGES_PROPERTY) != null:
			return node
	return null


func instantiate_level(level_scene: PackedScene) -> Node:
	var level := level_scene.instantiate()
	var level_manager := find_level_manager(level)
	if level_manager != null:
		level_manager.set(AUTO_RECORD_PROPERTY, false)
	return level


func find_replay_player(level: Node) -> CharacterBody3D:
	for body: CharacterBody3D in level.find_children("*", "CharacterBody3D", true, false):
		if body.has_method(REPLAY_STEP_METHOD):
			return body
	return null


func simulate_replay(level_scene: PackedScene, replay: Replay) -> PackedVector3Array:
	var trajectory := PackedVector3Array()
	var viewport := create_level_viewport()
	var level := instantiate_level(level_scene)
	viewport.add_child(level)
	var player := find_replay_player(level)
	if player == null:
		push_error("No replayable player in %s" % level_scene.resource_path)
	else:
		player.set_physics_process(false)
		await get_tree().physics_frame
		await get_tree().physics_frame
		trajectory.append(player.global_position)
		for frame_index in range(1, replay.frames.size()):
			await get_tree().physics_frame
			var frame := replay.frames[frame_index]
			var recorded_delta := frame.time - replay.frames[frame_index - 1].time
			player.call(REPLAY_STEP_METHOD, recorded_delta, frame)
			trajectory.append(player.global_position)
	viewport.queue_free()
	await get_tree().process_frame
	return trajectory


func calculate_level_bounds(level: Node) -> AABB:
	var bounds := AABB()
	var has_bounds := false
	for geometry: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		if not geometry.is_visible_in_tree():
			continue
		var geometry_bounds := geometry.global_transform * geometry.get_aabb()
		bounds = bounds.merge(geometry_bounds) if has_bounds else geometry_bounds
		has_bounds = true
	return bounds


func render_heatmap(level_name: String, level_scene: PackedScene, trajectories: Array[PackedVector3Array]) -> void:
	var viewport := create_level_viewport()
	var level := instantiate_level(level_scene)
	level.process_mode = Node.PROCESS_MODE_DISABLED
	viewport.add_child(level)
	var player := find_replay_player(level)
	if player != null:
		player.hide()
	RenderingServer.viewport_set_disable_2d(viewport.get_viewport_rid(), true)
	await get_tree().process_frame
	await get_tree().process_frame
	var bounds := calculate_level_bounds(level)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(bounds.size.x, bounds.size.z) * 1.05
	camera.far = bounds.size.y + 20.0
	viewport.add_child(camera)
	camera.global_position = bounds.get_center() + Vector3.UP * (bounds.size.y * 0.5 + 10.0)
	camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	camera.make_current()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	var heatmap := build_heatmap_image(camera, trajectories)
	image.blend_rect(heatmap, Rect2i(Vector2i.ZERO, heatmap.get_size()), Vector2i.ZERO)
	for trajectory in trajectories:
		if not trajectory.is_empty():
			draw_start_marker(image, Vector2i(camera.unproject_position(trajectory[0])))
			break
	await draw_label(image, describe_replays(replay_dictionary[level_name], find_star_percentages(level)))
	var save_error := image.save_png(heatmap_directory_path.path_join("%s_%s.png" % [level_name, run_timestamp]))
	if save_error != OK:
		push_error("Cannot save heatmap for %s: %s" % [level_name, error_string(save_error)])
	viewport.queue_free()
	await get_tree().process_frame


func draw_start_marker(image: Image, center: Vector2i) -> void:
	var radius := roundi(image_resolution / 100.0)
	var image_area := Rect2i(Vector2i.ZERO, image.get_size())
	for offset_y in range(-radius, radius + 1):
		for offset_x in range(-radius, radius + 1):
			var pixel := center + Vector2i(offset_x, offset_y)
			var distance := Vector2(offset_x, offset_y).length()
			if distance <= radius and image_area.has_point(pixel):
				var is_dark := distance > radius * 0.75 or distance < radius * 0.3
				image.set_pixelv(pixel, Color.BLACK if is_dark else Color.WHITE)


func build_heatmap_image(camera: Camera3D, trajectories: Array[PackedVector3Array]) -> Image:
	var grid_size := ceili(float(image_resolution) / heat_cell_pixels)
	var heat := PackedFloat32Array()
	heat.resize(grid_size * grid_size)
	for trajectory in trajectories:
		for world_position in trajectory:
			var center := Vector2i(camera.unproject_position(world_position)) / heat_cell_pixels
			for offset_y in range(-heat_radius_cells, heat_radius_cells + 1):
				for offset_x in range(-heat_radius_cells, heat_radius_cells + 1):
					var cell := center + Vector2i(offset_x, offset_y)
					if cell.x < 0 or cell.y < 0 or cell.x >= grid_size or cell.y >= grid_size:
						continue
					var falloff := 1.0 - Vector2(offset_x, offset_y).length() / (heat_radius_cells + 1)
					if falloff > 0.0:
						heat[cell.y * grid_size + cell.x] += falloff
	var maximum_heat := 0.0
	for value in heat:
		maximum_heat = maxf(maximum_heat, value)
	var gradient := heatmap_gradient if heatmap_gradient != null else create_default_gradient()
	var heatmap := Image.create_empty(grid_size, grid_size, false, Image.FORMAT_RGBA8)
	for cell_index in heat.size():
		if heat[cell_index] > 0.0:
			var intensity := log(1.0 + heat[cell_index]) / log(1.0 + maximum_heat)
			@warning_ignore("integer_division")
			heatmap.set_pixel(cell_index % grid_size, cell_index / grid_size, gradient.sample(intensity))
	heatmap.resize(grid_size * heat_cell_pixels, grid_size * heat_cell_pixels, Image.INTERPOLATE_BILINEAR)
	return heatmap


func create_default_gradient() -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.65, 1.0])
	gradient.colors = PackedColorArray([Color(0, 0, 1, 0), Color(0, 1, 1, 0.6), Color(1, 1, 0, 0.75), Color(1, 0, 0, 0.9)])
	return gradient


func find_star_percentages(level: Node) -> Array:
	var level_manager := find_level_manager(level)
	if level_manager != null:
		var star_percentages: Array = level_manager.get(STAR_PERCENTAGES_PROPERTY).duplicate()
		if not star_percentages.is_empty():
			star_percentages.sort()
			return star_percentages
	push_error("No star percentages in %s, so no replay counts as completed" % level.name)
	return []


func collect_times_to_percentage(replays: Array, target_percentage: float) -> PackedFloat64Array:
	var times := PackedFloat64Array()
	for replay: Replay in replays:
		for frame in replay.frames:
			if frame.percentage >= target_percentage - 0.00001:
				times.append(frame.time - replay.frames[0].time)
				break
	return times


func describe_times(times: PackedFloat64Array) -> String:
	if times.is_empty():
		return "average n/a, deviation n/a"
	var total_time := 0.0
	for time in times:
		total_time += time
	var average_time := total_time / times.size()
	var deviation_text := "n/a"
	if times.size() > 1:
		var squared_difference_sum := 0.0
		for time in times:
			squared_difference_sum += (time - average_time) ** 2
		deviation_text = "%.2f s" % sqrt(squared_difference_sum / (times.size() - 1))
	return "average %.2f s, deviation %s" % [average_time, deviation_text]


func describe_replays(replays: Array, star_percentages: Array) -> String:
	var star_lines := PackedStringArray()
	var completed_count := 0
	for star_index in star_percentages.size():
		var times := collect_times_to_percentage(replays, star_percentages[star_index])
		if star_index == 0:
			completed_count = times.size()
		star_lines.append("Star %d (%d%%): %d reached, %s" % [star_index + 1, roundi(star_percentages[star_index] * 100.0), times.size(), describe_times(times)])
	var header := "Replays: %d (%d completed)" % [replays.size(), completed_count]
	return "\n".join(PackedStringArray([header]) + star_lines)


func draw_label(image: Image, text: String) -> void:
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.size = image.get_size()
	add_child(viewport)
	var background := StyleBoxFlat.new()
	background.bg_color = Color.BLACK
	background.set_content_margin_all(image_resolution / 128.0)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", background)
	panel.position = Vector2.ONE * (image_resolution / 64.0)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", roundi(image_resolution / 64.0))
	label.add_theme_color_override("font_color", Color.WHITE)
	panel.add_child(label)
	viewport.add_child(panel)
	await get_tree().process_frame
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var overlay := viewport.get_texture().get_image()
	overlay.convert(Image.FORMAT_RGBA8)
	image.blend_rect(overlay, Rect2i(Vector2i.ZERO, overlay.get_size()), Vector2i.ZERO)
	viewport.queue_free()