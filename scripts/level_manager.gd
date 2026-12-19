class_name LevelManager
extends Node3D

@export var boid_system: BoidSystem
@export var star_percentages: Array[float] = [0.6, 0.8, 1]
@export var ui: UI
@export var recorder: ReplayRecorder
@export var start_recording_automatically = true
@export var level_name: String

var last_percentage = 0
var last_inside_overall = 0
var stars_achieved = -1
var elapsed_time = 0

class AmountPerSpecies:
	var total: int
	var insideCorrectBarn = 0
	var insideWrongBarn = 0
	
	func _init(total_: int):
		self.total = total_

var stats : Dictionary[int, AmountPerSpecies] # Species id to Amount

func _ready() -> void:
	star_percentages.sort()
	for star_percentage in star_percentages:
		ui.setup_star(star_percentage)
	# This is a bit roundabout because ui does not have all the data to show
	ui.on_finish_attempt.connect(on_give_up_button)
	
	# BoidPen registers itself to the system on the first frame of execution, so 
	# depending on execution order not all pens will be present in the system when this starts
	# For this reason we delay for one frame
	call_deferred("_get_pens_from_system")
	Global.audio_manager.next_bgm()
	
	elapsed_time = 0
	
	if Global.replay_file == null:
		recorder.level_manager = self
		if start_recording_automatically:			
			if not DirAccess.dir_exists_absolute("replays"):
				DirAccess.make_dir_absolute("replays")
			var timestamp = Time.get_datetime_string_from_system(true).replace(":", "-")
			var recording_file = "replays/%s_%s.json" % [level_name, timestamp]
			recorder.start_recording(recording_file, level_name)

func _get_pens_from_system():
	if boid_system == null:
		push_warning("[Level Manager] '%s' has no system assigned; The level cannot be completed." % name)
		return
	boid_system.boid_penned.connect(_on_boid_penned)
	
	# Get info from pens
	if len(boid_system.storages) <= 0:
		push_warning("[Level Manager] Boid system has no pens assigned.")
		return;
	for storage in boid_system.storages:
		var species_id = boid_system.vocab.species_id(storage.correct_species)
		if stats.has(species_id):
			stats[species_id].total += storage.number_of_spots
		else:
			stats[species_id] = AmountPerSpecies.new(storage.number_of_spots)
		print("%d has total of %d" % [species_id, storage.number_of_spots])

func _on_boid_penned(storage_index: int, species_id: int):
	if boid_system == null:
		return
	var pen := boid_system.storages[storage_index]
	if pen == null:
		return # Plain storage, not part of scoring
	var pen_species_id = boid_system.vocab.species_id(pen.correct_species)
	
	if !stats.has(pen_species_id):
		push_error("[Level Manager] Pen with species id %d not found" % pen_species_id)
		return
	
	if pen_species_id == species_id:
		stats[species_id].insideCorrectBarn += 1
	elif stats.has(species_id):
		stats[species_id].insideWrongBarn += 1
		ui.show_wrong_barn_label()
	
	Global.audio_manager.trigger_sfx("sheep_baa")

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	elapsed_time += delta
	
	var score = 0
	var total_overall = 0
	var inside_overall = 0
	
	for key in stats.keys():
		var stat = stats[key]
		# So that the player is less scammed
		score += stat.insideCorrectBarn + float(stat.insideWrongBarn) * 2 / 3 
		inside_overall += stat.insideCorrectBarn
		inside_overall += stat.insideWrongBarn
		total_overall += stat.total
	
	if total_overall == 0:
		return
	
	var percentage = float(score) / total_overall
	if (percentage == 1.0 && last_percentage < 1.0) or (inside_overall == total_overall && last_inside_overall < inside_overall):
		# We have finished the level
		# I was too lazy to add another variable for the rising edge detection
		end(percentage)
	
	
	var next_cutoff_idx = stars_achieved + 1
	if next_cutoff_idx < star_percentages.size():
		# We can get more stars
		var next_cutoff = star_percentages[next_cutoff_idx]
		if percentage >= next_cutoff:
			Global.audio_manager.trigger_sfx("star_achieved", next_cutoff_idx)
			stars_achieved += 1
	
	ui.update_progress(percentage)
	
	last_percentage = percentage
	last_inside_overall = inside_overall

# This part is a bit of a mess, i know

func end(percentage: float):
	ui.should_show_results(percentage, star_percentages, elapsed_time)
	last_percentage = percentage
	if recorder.is_recording:
		recorder.stop_recording()

func on_give_up_button() -> void:
	end(last_percentage)
	
func _input(event: InputEvent) -> void:
	if Input.is_action_pressed("finish_level"):
		on_give_up_button()
	
