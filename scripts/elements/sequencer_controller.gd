extends Control
class_name SequencerController

@export var RECORD_BUS_NAME : StringName = &"Master"

@export_category("Buttons")
@export var SEQUENCER_CONTAINER : Control
@export var PLAY_STOP_BUTTON : Button
@export var LOOPS_SPIN_BOX: SpinBox
@export var CLEAR_BUTTON : Button
@export var SUBDIVISIONS_PER_BEAT_BUTTON : OptionButton
@export var BEATS_PER_BAR_BUTTON : SpinBox
@export var BPM_BUTTON : SpinBox
@export var VOLUME_SLIDER : HSlider
@export var ADD_CHUNK_BUTTON: Button
@export var REMOVE_CHUNK_BUTTON: Button
@export var NAVIGATE_CHUNK_LEFT: Button
@export var NAVIGATE_CHUNK_RIGTH: Button
@export var START_RECORDING: Button
@export var STOP_RECORDING_DOWNLOAD: Button
@export var DOWNLOAD_RECORDING: Button
@export var INFO_TEXT: InfoText
@export var SEQUENCER_SCROLL : ScrollContainer

const ROW_SCENE : PackedScene = preload("res://scenes/elements/sequencer_row.tscn")
const MAX_ROWS : int = 12
const ROW_SCROLL_TIME : float = 0.35
const NEW_ROW_SOUND : Array[String] = ["Tom 05", "Ride 01", "Snare Rim", "Cello", "Trumpet", "Dong 01"]
const ROW_COLORS : Array[Color] = [
	Color("ff1ed7"), Color("ff8a1e"), Color("ffe14d"),
	Color("3dff8a"), Color("2ed9ff"), Color("9d6bff")
]



const SCROLL_TWEEN_DURATION : float = 0.16
const PLAYHEAD_SCROLL_MARGIN : float = 128

const TEMP_RECORDING_PATH : String = "user://a-rhytm-atic-recording.wav"

const TICKS_PER_BEAT : int = 48
const CLOCK_QUANTUM_TICKS : int = 2

var transport_running : bool = false
var transport_bpm : float = 120.0
var transport_anchor_usec : int = 0
var position_at_anchor : float = 0.0
var next_dispatch_tick : int = 0
var sequencer_transport_array : Array[SequencerRow] = []



var next_wav_save_number : int = 1
var record_effect : AudioEffectRecord
var record_bus_index : int = -1
var record_effect_index : int = -1
var completed_recording : AudioStreamWAV
var recording_loop_ticks : int = 0
var recording_end_tick : int = 0
var recording_active : bool = false


var scroll_tween : Tween
var row_scroll_tween : Tween

var scroll_timer : Timer
var held_scroll_value : int = 0

var defaul_info_text : String = "Info Text"

var closing_popups : bool = false






func _process(_delta: float) -> void:
	advance_shared_clock()
	if held_scroll_value != 0:
		return
	
	if is_instance_valid(scroll_tween) and scroll_tween.is_running():
		return
	
	
	
	auto_scroll_playheads()


func _ready() -> void:
	refresh_subdivision_options()
	ready_record()
	
	transport_bpm = BPM_BUTTON.value
	sequencer_transport_array = get_sequencers()
	
	for sequencer in sequencer_transport_array:
		connect_sequencer(sequencer)


func connect_sequencer(sequencer : SequencerRow):
	sequencer.CONTROLLER = self
	sequencer.playback_looped.connect(teleport_sequencer_to_start)
	sequencer.playback_requested.connect(_on_sequencer_playback_requested)
	sequencer.popup_clicked.connect(_on_any_popup_clicked)


func ready_record():
	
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
	if toggled_on:
		PLAY_STOP_BUTTON.text = "STOP"
		start_all_sequencers()
	else:
		PLAY_STOP_BUTTON.text = "PLAY"
		stop_all_sequencers()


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
	var new_bpm : float = clampf(value, 40.0, 240.0)
	if is_equal_approx(new_bpm, transport_bpm):
		return
	
	var now_usec := Time.get_ticks_usec()
	
	if transport_running:
		advance_shared_clock(now_usec)
		position_at_anchor = get_transport_ticks_at(now_usec)
		transport_anchor_usec = now_usec
	
	transport_bpm = new_bpm
	
	for sequencer in get_sequencers():
		sequencer.BPM = roundi(new_bpm)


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
			print_info("Press STOP before adding a chunk.")
			return
	
	for sequencer in sequencers:
		sequencer.add_step_chunk()


func _on_remove_chunk_button_pressed() -> void:
	var sequencers : Array[SequencerRow] = get_sequencers()
	
	for sequencer in sequencers:
		if not sequencer.can_remove_last_step_chunk():
			print_info("Can't delete the last chunk: a row is playing, has only one chunk or has notes in its last chunk")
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
	var largest_scroll : int = 0
	
	for sequencer in get_sequencers():
		if sequencer.running:
			var right_limit : float  = sequencer.beat_scroll.get_global_rect().end.x - PLAYHEAD_SCROLL_MARGIN
			var needed_scroll : int = roundi(sequencer.bar.global_position.x - right_limit)
			
			if needed_scroll > 0:
				scroll_sequencer(sequencer, needed_scroll)
				largest_scroll = maxi(largest_scroll, needed_scroll)
	
	for sequencer in get_sequencers():
		if not sequencer.running and largest_scroll > 0:
			scroll_sequencer(sequencer, largest_scroll)


func scroll_sequencer(sequencer : SequencerRow, scroll_amount : int):
	var old_scroll : int = sequencer.beat_scroll.scroll_horizontal
	sequencer.beat_scroll.scroll_horizontal += scroll_amount
	sequencer.bar.global_position.x -= sequencer.beat_scroll.scroll_horizontal - old_scroll


func _on_navigate_chunk_left_button_down() -> void:
	start_scroll(-72)


func _on_navigate_chunk_rigth_button_down() -> void:
	start_scroll(72)


func _on_navigate_chunk_left_button_up() -> void:
	stop_scroll()


func _on_navigate_chunk_rigth_button_up() -> void:
	stop_scroll()


func _on_start_recording_pressed() -> void:
	if record_effect == null:
		push_error("No AudioEffectRecord is available.")
		return
	
	if record_effect.is_recording_active():
		return
	
	var loops : int = int(LOOPS_SPIN_BOX.value)
	
	recording_loop_ticks = get_longest_loop_ticks()
	recording_end_tick = recording_loop_ticks * loops
	
	record_effect.set_recording_active(true)
	set_recording_state(true)
	set_play_stop_button(true)
	print_info("Recording %d loop(s)." % loops )
	
	start_all_sequencers()


func _on_stop_recording_download_pressed() -> void:
	if not record_effect.is_recording_active():
		print_info("Recording is not active.")
		push_warning("Recording is not active.")
		return
	
	finish_recording()


func set_recording_state(is_recording : bool):
	recording_active = is_recording
	LOOPS_SPIN_BOX.editable = not(is_recording)
	
	for sequencer in get_sequencers():
		sequencer.lock_popups(is_recording)


func cancel_recording():
	set_recording_state(false)
	record_effect.set_recording_active(false)
	print_info("Recording cancelled.")


func finish_recording():
	set_recording_state(false)
	completed_recording = record_effect.get_recording()
	record_effect.set_recording_active(false)
	
	stop_all_sequencers()
	set_play_stop_button(false)
	
	save_recording()


func save_recording():
	if completed_recording == null or completed_recording.data.is_empty():
		push_error("The recording is empty.")
		return
	
	var file_name: String = "A-rhytm-atic-%d.wav" % next_wav_save_number
	
	if OS.has_feature("web"):
		var temp_path: String = "user://temp_recording.wav"
		var save_error: Error = completed_recording.save_to_wav(temp_path)
	
		if save_error != OK:
			print_info("Could not create the WAV file. Error: %s" % save_error)
			push_error("Could not create the WAV file. Error: %s" % save_error)
			return
	
		var wav_bytes: PackedByteArray = FileAccess.get_file_as_bytes(temp_path)
		if wav_bytes.is_empty():
			print_info("Could not read the WAV file for download.")
			push_error("Could not read the WAV file for download.")
			return
	
		JavaScriptBridge.download_buffer(wav_bytes, file_name, "audio/wav")
		print_info("Downloaded: "+ file_name)
	else:
		var downloads_dir: String = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
		if downloads_dir.is_empty():
			print_info("Could not find the Downloads folder.")
			push_error("Could not find the Downloads folder.")
			return
	
		var wav_path: String = downloads_dir.path_join(file_name)
	
		while FileAccess.file_exists(wav_path):
			next_wav_save_number += 1
			file_name = "A-rhytm-atic-%d.wav" % next_wav_save_number
			wav_path = downloads_dir.path_join(file_name)
	
		var save_error: Error = completed_recording.save_to_wav(wav_path)
		if save_error != OK:
			print_info("Could not save the WAV file. Error: %s" % save_error)
			push_error("Could not save the WAV file. Error: %s" % save_error)
			return
		
		print_info("WAV saved to: " + wav_path)
	
	next_wav_save_number += 1


func print_info(information : String):
	INFO_TEXT.set_ticker_text(information)


func _on_any_popup_clicked() -> void:
	for sequencer in get_sequencers():
		sequencer.close_popups()


func get_transport_ticks_at(now_usec : int):
	if not transport_running:
		return position_at_anchor
	
	var elapsed_usec : int = maxi(0, now_usec - transport_anchor_usec)
	return position_at_anchor + float(elapsed_usec) * transport_bpm * TICKS_PER_BEAT / 60_000_000.0


func get_transport_ticks():
	return get_transport_ticks_at(Time.get_ticks_usec())


func start_transport(reset_to_zero : bool = true):
	if reset_to_zero:
		position_at_anchor = 0.0
		next_dispatch_tick = 0
		teleport_sequencer_to_start()
	elif not transport_running:
		next_dispatch_tick = (floori(position_at_anchor / CLOCK_QUANTUM_TICKS) + 1) * CLOCK_QUANTUM_TICKS
	
	transport_anchor_usec = Time.get_ticks_usec()
	transport_running = true
	INFO_TEXT.switch_to_after_play_text()
	advance_shared_clock()


func stop_transport(reset_to_zero : bool = true):
	if recording_active:
		cancel_recording()
	
	if transport_running:
		position_at_anchor = get_transport_ticks()
	
	transport_running = false
	if reset_to_zero:
		position_at_anchor = 0.0


func advance_shared_clock(now_usec : int = -1):
	if not transport_running:
		return
	
	if now_usec < 0:
		now_usec = Time.get_ticks_usec()
	
	var current_tick = get_transport_ticks_at(now_usec)
	var latest_due_tick := (floori(current_tick / CLOCK_QUANTUM_TICKS) * CLOCK_QUANTUM_TICKS)
	
	while next_dispatch_tick <= latest_due_tick:
		if recording_active and next_dispatch_tick >= recording_end_tick:
			finish_recording()
			return
		
		for sequencer in sequencer_transport_array:
			if sequencer.running:
				sequencer.on_shared_clock_tick(next_dispatch_tick)
				
		
		next_dispatch_tick += CLOCK_QUANTUM_TICKS


func _on_sequencer_playback_requested(sequencer : SequencerRow, enabled : bool):
	sequencer.set_transport_enabled(enabled)
	
	if enabled:
		if not transport_running:
			start_transport(true)
		return
	
	for row in sequencer_transport_array:
		if row.running:
			return
	
	stop_transport(true)
	set_play_stop_button(false)


func start_all_sequencers():
	for sequencer in get_sequencers():
		sequencer.set_transport_enabled(true)
	
	start_transport(true)


func stop_all_sequencers(): 
	stop_transport(true)
	
	for sequencer in get_sequencers():
		sequencer.set_transport_enabled(false)
	
	teleport_sequencer_to_start()


func get_longest_loop_ticks():
	var longest : int = 0
	
	for sequencer in get_sequencers():
		var ticks_per_step : int = int(float(TICKS_PER_BEAT) / float(sequencer.SUBDIVISIONS_PER_BEAT))
		var loop_ticks : int = sequencer.generated_step_count * ticks_per_step
		
		longest = maxi(loop_ticks, longest)
	
	return longest


func set_play_stop_button(is_playing : bool):
	PLAY_STOP_BUTTON.set_pressed_no_signal(is_playing)
	PLAY_STOP_BUTTON.text = "STOP" if is_playing else "PLAY"


func _on_add_row_button_pressed() -> void:
	var rows : Array[SequencerRow] = get_sequencers()
	
	if transport_running:
		print_info("Press STOP before adding a row.")
		return
	
	if rows.size() >= MAX_ROWS:
		print_info("You can have up to %d rows." % MAX_ROWS)
		return
	
	var new_row : SequencerRow = ROW_SCENE.instantiate()
	new_row.START_SOUND = NEW_ROW_SOUND[rows.size() % NEW_ROW_SOUND.size()]
	new_row.PRESSED_BEAT_COLOR = ROW_COLORS[rows.size() % ROW_COLORS.size()]
	new_row.BEATS_PER_BAR = floori(BEATS_PER_BAR_BUTTON.value)
	new_row.SUBDIVISIONS_PER_BEAT = SUBDIVISIONS_PER_BEAT_BUTTON.get_selected_id()
	new_row.chunk_count = rows[0].chunk_count
	
	SEQUENCER_CONTAINER.add_child(new_row)
	connect_sequencer(new_row)
	sequencer_transport_array = get_sequencers()
	teleport_sequencer_to_start()
	
	await get_tree().process_frame
	await get_tree().process_frame
	
	scroll_to_last_row()


func _on_remove_row_button_pressed() -> void:
	var rows : Array[SequencerRow] = get_sequencers()
	var last_row : SequencerRow = rows.back()
	
	if transport_running:
		print_info("Press STOP before removing a row.")
		return
	
	if rows.size() <= 1:
		print_info("You need at least one row.")
		return
	
	if not last_row.note_ticks.is_empty():
		print_info("Clear the last row's notes before removing it.")
		return
	
	SEQUENCER_CONTAINER.remove_child(last_row)
	last_row.queue_free()
	sequencer_transport_array = get_sequencers()


func scroll_to_last_row():
	var scroll_bar : VScrollBar = SEQUENCER_SCROLL.get_v_scroll_bar()
	var target_scroll : int = int(scroll_bar.max_value - scroll_bar.page)
	
	if is_instance_valid(row_scroll_tween):
		row_scroll_tween.kill()
	
	row_scroll_tween = create_tween()
	row_scroll_tween.set_ease(Tween.EASE_IN_OUT)
	row_scroll_tween.set_trans(Tween.TRANS_SINE)
	row_scroll_tween.tween_property(SEQUENCER_SCROLL, "scroll_vertical", target_scroll, ROW_SCROLL_TIME)
