extends Control
class_name SequencerController

@export var SEQUENCER_CONTAINER : Control
@export var PLAY_STOP_BUTTON : Button
@export var CLEAR_BUTTON : Button
@export var SUBDIVISIONS_PER_BEAT_BUTTON : OptionButton
@export var BEATS_PER_BAR_BUTTON : SpinBox
@export var BPM_BUTTON : SpinBox
@export var VOLUME_SLIDER : HSlider




func _ready() -> void:
	refresh_subdivision_options()


func get_sequencers() -> Array[SequencerRow]:
	var sequencer_array : Array[SequencerRow] = []
	
	if SEQUENCER_CONTAINER is SequencerRow:
		sequencer_array.append(SEQUENCER_CONTAINER)
	else:
		for sequencer in SEQUENCER_CONTAINER.get_children():
			if sequencer is SequencerRow:
				sequencer_array.append(sequencer)
	
	return sequencer_array


func _on_play_stop_button_toggled(toggled_on: bool) -> void:
	for sequencer in get_sequencers():
		sequencer.set_play_stop_button(toggled_on)
		
		if toggled_on:
			sequencer.start_playback()
		else:
			sequencer.stop_playback()


func _on_clear_button_pressed() -> void:
	for sequencer in get_sequencers():
		sequencer.clear_pattern()


func _on_subdivisions_per_beat_button_item_selected(index: int) -> void:
	var subdivisions : int = SUBDIVISIONS_PER_BEAT_BUTTON.get_item_id(index)
	apply_grid_settings(floori(BEATS_PER_BAR_BUTTON.value), subdivisions)


func _on_beats_per_bar_button_value_changed(value: float) -> void:
	var beats : int = floori(value)
	refresh_subdivision_options()
	apply_grid_settings(beats, SUBDIVISIONS_PER_BEAT_BUTTON.get_selected_id())


func _on_bpm_value_changed(value: float) -> void:
	var sequencers : Array[SequencerRow]  = get_sequencers()
	var should_resume : Array[SequencerRow] = []
	
	for sequencer in sequencers:
		if sequencer.running:
			should_resume.append(sequencer)
		sequencer.stop_playback()
	
	reset_rows_to_master_bpm(roundi(value))
	
	for sequencer in should_resume:
		sequencer.start_playback()


func refresh_subdivision_options():
	var beats := maxi(1, floori(BEATS_PER_BAR_BUTTON.value))
	
	for index in range(SUBDIVISIONS_PER_BEAT_BUTTON.item_count):
		var subdivisions : int = SUBDIVISIONS_PER_BEAT_BUTTON.get_item_id(index)
		var would_exceed_limit : bool = beats * subdivisions > SequencerRules.MAX_STEPS_PER_BAR
		SUBDIVISIONS_PER_BEAT_BUTTON.set_item_disabled(index, would_exceed_limit)
	
	var selected_id : int = SUBDIVISIONS_PER_BEAT_BUTTON.get_selected_id()
	
	if beats * selected_id > SequencerRules.MAX_STEPS_PER_BAR:
		var fallback_index := largest_enabled_subdivisions_index()
		
		if fallback_index >= 0:
			SUBDIVISIONS_PER_BEAT_BUTTON.select(fallback_index)


func largest_enabled_subdivisions_index() -> int:
	var best_index : int = -1
	var best_value : int = -1
	
	for index in range(SUBDIVISIONS_PER_BEAT_BUTTON.item_count):
		if SUBDIVISIONS_PER_BEAT_BUTTON.is_item_disabled(index):
			continue
		
		var subdivisions := SUBDIVISIONS_PER_BEAT_BUTTON.get_item_id(index)
		if subdivisions > best_value:
			best_value = subdivisions
			best_index = index
	
	return best_index


func apply_grid_settings(beats : int, subdivisions : int):
	if beats < 1 or beats > 12:
		return
	
	if not SequencerRules.ALLOWED_SUBDIVISIONS.has(subdivisions):
		return
	
	for sequencer in get_sequencers():
		sequencer.configure_grid(beats, subdivisions)


func reset_rows_to_master_bpm(new_BPM : int):
	for sequencer in get_sequencers():
		sequencer.reset_to_master_settings(new_BPM, sequencer.SUBDIVISIONS_PER_BEAT, sequencer.BEATS_PER_BAR, sequencer.row_volume)


func _on_volume_value_changed(value: float) -> void:
	var master_bus_index := AudioServer.get_bus_index("Master")
	
	if master_bus_index == -1:
		return
	
	AudioServer.set_bus_volume_linear(
		master_bus_index,
		clampf(value, 0.0, 1.0)
	)
