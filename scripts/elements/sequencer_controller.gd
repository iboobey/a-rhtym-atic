extends Control
class_name SequencerController

@export var RECORD_BUS_NAME : StringName = &"Master"

@export_category("Buttons")
@export var SEQUENCER_CONTAINER : Control
@export var PLAY_STOP_BUTTON : Button
@export var CLEAR_BUTTON : Button
@export var SUBDIVISIONS_PER_BEAT_BUTTON : OptionButton
@export var BEATS_PER_BAR_BUTTON : SpinBox
@export var BPM_BUTTON : SpinBox
@export var VOLUME_SLIDER : HSlider
@export var ADD_CHUNK_BUTTON: Button
@export var REMOVE_CHUNK_BUTTON: Button
@export var NAVIGATE_CHUNK_LEFT: Button
@export var NAVIGATE_CHUNK_RIGTH: Button
@export var start_recording: Button
@export var stop_recording_download: Button
@export var download_recording: Button

const SCROLL_TWEEN_DURATION : float = 0.16
const PLAYHEAD_SCROLL_MARGIN : float = 128

const TEMP_RECORDING_PATH : String = "user://a-rhytm-atic-recording.wav"

var next_wav_save_number : int = 1
var record_effect : AudioEffectRecord
var record_bus_index : int = -1
var record_effect_index : int = -1
var completed_recording : AudioStreamWAV

var scroll_tween : Tween
var scroll_timer : Timer
var held_scroll_value : int = 0


func _process(_delta: float) -> void:
	if held_scroll_value != 0:
		return
	
	if is_instance_valid(scroll_tween) and scroll_tween.is_running():
		return
	
	auto_scroll_playheads()


func _ready() -> void:
	refresh_subdivision_options()
	ready_record()
	
	record_bus_index = AudioServer.get_bus_index("Master")

	if record_bus_index == -1:
		push_error("The Master audio bus wasn't found.")
		return

	for effect_index in range(
		AudioServer.get_bus_effect_count(record_bus_index)
	):
		var effect: AudioEffect = AudioServer.get_bus_effect(
			record_bus_index,
			effect_index
		)

		if effect is AudioEffectRecord:
			record_effect = effect as AudioEffectRecord
			record_effect_index = effect_index
			break

	if record_effect == null:
		push_error("No AudioEffectRecord was found on the Master bus.")
	else:
		print(
			"Recorder cached on ",
			AudioServer.get_bus_name(record_bus_index),
			", controller: ",
			get_path()
		)
	
	for sequencer in get_sequencers():
		sequencer.playback_looped.connect(teleport_sequencer_to_start)


func ready_record():
	for bus_index in range(AudioServer.get_bus_count()):
		print("Audio Bus ", bus_index, ":", AudioServer.get_bus_name(bus_index))
	
	record_bus_index = AudioServer.get_bus_index(RECORD_BUS_NAME)
	
	if record_bus_index == -1 and AudioServer.get_bus_count() == 1:
		record_bus_index = 0
	
	if record_bus_index == -1:
		push_error("Recording bus not found. Set RECORD_BUS_NAME to the exact name shown in the output")
		return
	
	for effect_index in range(AudioServer.get_bus_effect_count(record_bus_index)):
		var effect : AudioEffect = AudioServer.get_bus_effect(record_bus_index, effect_index)
		
		if effect is AudioEffectRecord:
			record_effect = effect as AudioEffectRecord
			break
	
	if record_effect == null:
		push_error("No AudioEffectRecord found on bus: " + AudioServer.get_bus_name(record_bus_index))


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
		sequencer.beat_scroll.scroll_horizontal = 0
		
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


func teleport_sequencer_to_start():
	held_scroll_value = 0
	
	if is_instance_valid(scroll_tween) and scroll_tween.is_running():
		scroll_tween.kill()
	
	scroll_tween = null
	
	for sequencer in get_sequencers():
		if is_instance_valid(sequencer.beat_scroll):
			sequencer.beat_scroll.scroll_horizontal = 0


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


func _on_add_chunk_button_pressed() -> void:
	var sequencers : Array[SequencerRow] = get_sequencers()
	
	for sequencer in sequencers:
		if sequencer.running:
			return
	
	for sequencer in sequencers:
		sequencer.add_step_chunk()


func _on_remove_chunk_button_pressed() -> void:
	var sequencers : Array[SequencerRow] = get_sequencers()
	
	for sequencer in sequencers:
		if not sequencer.can_remove_last_step_chunk():
			push_warning("Can't delete the last chunk: a row is playing, has only one chunk or has notes in its last chunk")
			return
	
	for sequencer in sequencers:
		sequencer.remove_last_step_chunk()


func change_sequencers_scroll(value):
	if held_scroll_value == 0:
		return
	
	scroll_tween = create_tween()
	scroll_tween.set_parallel(true)
	
	var has_movement : bool = false
	
	for sequencer in get_sequencers():
		var beat_scroll : ScrollContainer = sequencer.beat_scroll
		if not is_instance_valid(beat_scroll):
			continue
		
		var scrollbar : HScrollBar = beat_scroll.get_h_scroll_bar()
		var max_scroll : int = maxi(0, roundi(scrollbar.max_value - scrollbar.page))
		
		var target_scroll : int = clampi(beat_scroll.scroll_horizontal + value, 0, max_scroll)
		
		if target_scroll == beat_scroll.scroll_horizontal:
			continue
		
		has_movement = true
		scroll_tween.tween_property(beat_scroll, "scroll_horizontal", target_scroll, SCROLL_TWEEN_DURATION)
		
	if not has_movement:
		scroll_tween.kill()
		scroll_tween = null
		return
	
	scroll_tween.finished.connect(_on_scroll_tween_finished)


func _on_scroll_tween_finished():
	scroll_tween = null
	if held_scroll_value != 0:
		change_sequencers_scroll(held_scroll_value)


func start_scroll(value):
	stop_scroll()
	held_scroll_value = value
	change_sequencers_scroll(value)


func stop_scroll():
	held_scroll_value = 0
	if is_instance_valid(scroll_tween) and scroll_tween.is_running():
		scroll_tween.kill()
	
	scroll_tween = null


func auto_scroll_playheads():
	var sequencers : Array[SequencerRow] = get_sequencers()
	var scroll_amount : float = 0.0
	var reference_sequencer : SequencerRow = null
	
	for sequencer in sequencers:
		if not sequencer.running:
			continue
		if sequencer.index < 0 or sequencer.index >= sequencer.beat_array.size():
			continue
		if not is_instance_valid(sequencer.beat_scroll):
			continue
		
		var cell : Control = sequencer.beat_array[sequencer.index] as Control
		var viewport_rect : Rect2 = sequencer.beat_scroll.get_global_rect()
		var cell_rect : Rect2 = cell.get_global_rect()
		var right_limit : float = viewport_rect.end.x - PLAYHEAD_SCROLL_MARGIN
		var needed_scroll : float = cell_rect.end.x - right_limit
		
		if needed_scroll > scroll_amount:
			scroll_amount = needed_scroll
			reference_sequencer = sequencer
	
	if scroll_amount <= 0.5 or reference_sequencer == null:
		return
	
	if reference_sequencer.BEATS_PER_BAR <= 0:
		return
	
	var beat_width : float = (reference_sequencer.GRID_LENGHT / float(reference_sequencer.BEATS_PER_BAR))
	var bpm : float = float(BPM_BUTTON.value)
	var scroll_speed : float = beat_width * bpm / 60
	
	if scroll_speed <= 0.0:
		return
	
	var tween_duration : float = scroll_amount / scroll_speed
	
	scroll_tween = create_tween()
	scroll_tween.set_parallel(true)
	scroll_tween.set_trans(Tween.TRANS_LINEAR)
	
	var has_movement : bool = false
	
	for sequencer in sequencers:
		if not is_instance_valid(sequencer.beat_scroll):
			continue
		
		var beat_scroll : ScrollContainer = sequencer.beat_scroll
		var scrollbar : HScrollBar = beat_scroll.get_h_scroll_bar()
		var max_scroll : float = maxf(scrollbar.min_value, scrollbar.max_value - scrollbar.page)
		var target_scroll : float = clampf(float(beat_scroll.scroll_horizontal) +  scroll_amount, scrollbar.min_value, max_scroll)
		
		
		if is_equal_approx(target_scroll, float(beat_scroll.scroll_horizontal)):
			continue
		
		has_movement = true
		scroll_tween.tween_property(
			beat_scroll,
			"scroll_horizontal",
			target_scroll,
			tween_duration
		)
	
	if not has_movement:
		scroll_tween.kill()
		scroll_tween = null
		return
	
	scroll_tween.finished.connect(_on_scroll_tween_finished)


func _on_navigate_chunk_left_button_down() -> void:
	start_scroll(-72)


func _on_navigate_chunk_rigth_button_down() -> void:
	start_scroll(72)


func _on_navigate_chunk_left_button_up() -> void:
	stop_scroll()


func _on_navigate_chunk_rigth_button_up() -> void:
	stop_scroll()


func find_record_effect():
	for bus_index in range(AudioServer.get_bus_count()):
		for effect_index in range(AudioServer.get_bus_effect_count(bus_index)):
			var effect : AudioEffect = AudioServer.get_bus_effect(bus_index, effect_index)
			if effect is AudioEffectRecord:
				record_bus_index = bus_index
				record_effect_index = effect_index
				return effect as AudioEffectRecord
	return null


func _on_start_recording_pressed() -> void:
	if record_effect == null:
		push_error("No AudioEffectRecord is available.")
		return
	
	if record_effect.is_recording_active():
		return
	
	record_effect.set_recording_active(true)
	
	for sequencer in get_sequencers():
		sequencer.start_playback()


func _on_stop_recording_download_pressed() -> void:
	if record_effect == null:
		push_error("No AudioEffectRecord is available.")
		return

	if not record_effect.is_recording_active():
		push_warning("Recording is not active.")
		return
	
	for sequencer in get_sequencers():
		sequencer.stop_playback()
	
	if is_instance_valid(PLAY_STOP_BUTTON):
		PLAY_STOP_BUTTON.set_pressed_no_signal(false)
	
	completed_recording = record_effect.get_recording()
	record_effect.set_recording_active(false)
	
	if completed_recording == null or completed_recording.data.is_empty():
		push_error("The recording is empty.")
		return
	
	var file_name: String = "A-rhytm-atic-%d.wav" % next_wav_save_number
	
	if OS.has_feature("web"):
		# Temporary file stays in Godot's browser-backed user storage.
		var temp_path: String = "user://temp_recording.wav"
		var save_error: Error = completed_recording.save_to_wav(temp_path)
	
		if save_error != OK:
			push_error("Could not create the WAV file. Error: %s" % save_error)
			return
	
		var wav_bytes: PackedByteArray = FileAccess.get_file_as_bytes(temp_path)
		if wav_bytes.is_empty():
			push_error("Could not read the WAV file for download.")
			return
	
		JavaScriptBridge.download_buffer(wav_bytes, file_name, "audio/wav")
	else:
		var downloads_dir: String = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
		if downloads_dir.is_empty():
			push_error("Could not find the Downloads folder.")
			return
	
		var wav_path: String = downloads_dir.path_join(file_name)
	
		while FileAccess.file_exists(wav_path):
			next_wav_save_number += 1
			file_name = "Save %d.wav" % next_wav_save_number
			wav_path = downloads_dir.path_join(file_name)
	
		var save_error: Error = completed_recording.save_to_wav(wav_path)
		if save_error != OK:
			push_error("Could not save the WAV file. Error: %s" % save_error)
			return
	
		print("WAV saved to: ", wav_path)
	
	next_wav_save_number += 1
