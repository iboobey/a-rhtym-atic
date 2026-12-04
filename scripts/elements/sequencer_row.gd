extends Control
class_name SequencerRow



const TICKS_PER_BEAT : int = 48
const ALLOWED_SUBDIVISIONS : Array[int] = [1, 2, 3, 4, 6, 8, 12]
const SEQUENCER_THEME = preload("uid://bk35nwrorbexp")

@export_category("Beat Metrics")
@export_range(40, 240, 1) var BPM : int = 120
@export var BEAT : AudioStream

@export_range(1, 12, 1) var BEATS_PER_BAR : int = 4
@export_enum("Quarter:1",
 "Eight:2",
 "Triplet:3",
 "Sixteenth:4",
 "Sextuple:6",
 "Thirty-second:8",
 "12 subdivisions:12"
) var SUBDIVISIONS_PER_BEAT : int = 4


@export_category("Beat Appearance")
@export var BEAT_COLOR_A : Color = Color.from_rgba8(63,63,63)
@export var BEAT_COLOR_B : Color = Color.from_rgba8(80, 80, 80, 255)
@export var PRESSED_BEAT_COLOR : Color = Color.WHITE

@export_range(128.0, 1280.0, 1.0) var GRID_LENGHT : float = 1024.0
@export_range(0, 16, 1) var CELL_GAP : int = 0 



@onready var beat_player: AudioStreamPlayer = %BeatPlayer
@onready var tempo_timer: Timer = %TempoTimer
@onready var beat_h_box: HBoxContainer = %BeatHBox
@onready var bar: Sprite2D = $Bar
@onready var play_stop_button: PlayStopButton = %PlayStopButton
@onready var settings_popup_panel: SequencerPopupPanel = %SequencerPopupPanel



const MAX_GRID_STEPS : int = 64


var row_volume : float = 1.0

var beat_array : Array[BaseButton] = []
var note_ticks : Array[int] = []

var index : int = 0
var running : bool = false
var running_global : bool = false
var default_beat_color : Color = Color.from_rgba8(63,63,63)
var default_bar_pos : Vector2 






func _process(_delta: float) -> void:
	move_bar()


func _ready() -> void:
	settings_popup_panel.setting_changed.connect(_on_sequencer_settings_changed)
	settings_popup_panel.set_values(
		SUBDIVISIONS_PER_BEAT,
		BEATS_PER_BAR,
		1.0
	)
	
	GRID_LENGHT /= beat_h_box.scale.x
	apply_grid_width()
	
	default_bar_pos = bar.position
	beat_player.stream = BEAT
	rebuild_grid()
	update_timer()


func get_step_count():
	return BEATS_PER_BAR * SUBDIVISIONS_PER_BEAT


func rebuild_grid():
	for child in beat_h_box.get_children():
		beat_h_box.remove_child(child)
		child.queue_free()
	
	beat_array.clear()
	
	var ticks_per_step : int = int(float(TICKS_PER_BEAT) / float(SUBDIVISIONS_PER_BEAT))
	
	for step in range(get_step_count()):
		var cell : Button = Button.new()
		cell.name = "Step_%02d" % (step + 1)
		cell.text = ""
		cell.toggle_mode = true
		cell.focus_mode = Control.FOCUS_NONE
		cell.custom_minimum_size = Vector2(0.0, 40.0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_vertical = Control.SIZE_FILL
		
		
		cell.theme = SEQUENCER_THEME
		
		var tick_position : int = step * ticks_per_step
		cell.button_pressed = note_ticks.has(tick_position)
		
		cell.toggled.connect(_on_cell_toggled.bind(step))
		
		var beat_group : int = floori(float(step) / float(SUBDIVISIONS_PER_BEAT))
		
		apply_cell_color(cell, cell.button_pressed,beat_group)
		
		beat_h_box.add_child(cell)
		beat_array.append(cell)


func _on_cell_toggled(is_on: bool, step: int) -> void:
	var ticks_per_step : int = int(float(TICKS_PER_BEAT) / float(SUBDIVISIONS_PER_BEAT))
	var tick_position := step * ticks_per_step
	var beat_group : int = floori(float(step) / float(SUBDIVISIONS_PER_BEAT))
	
	if is_on:
		if not note_ticks.has(tick_position):
			note_ticks.append(tick_position)
			note_ticks.sort()
	else:
		note_ticks.erase(tick_position)
	
	apply_cell_color(beat_array[step], is_on, beat_group)


func apply_cell_color(cell : Button, is_on : bool, beat_group : int):
	var color : Color
	
	if is_on:
		color = PRESSED_BEAT_COLOR
	else:
		if beat_group % 2 == 0:
			color = BEAT_COLOR_A
		else: color = BEAT_COLOR_B
	
	cell.modulate = color


func _on_run_toggled(toggled_on: bool) -> void:
	running = toggled_on
	index = 0
	
	if running:
		play_current_step()
		tempo_timer.start()
	else:
		tempo_timer.stop()
		bar.position = default_bar_pos


func start_playback():
	if running:
		return
	
	running = true
	index = 0
	play_current_step()
	tempo_timer.start()


func stop_playback():
	running = false
	tempo_timer.stop()
	index = 0
	bar.position = default_bar_pos


func set_grid(new_beats_per_bar : int, new_subdivisions: int):
	if not ALLOWED_SUBDIVISIONS.has(new_subdivisions):
		push_warning("Unsupported subdivision : %d" % new_subdivisions)
		return
	
	BEATS_PER_BAR = clampi(new_beats_per_bar, 1, 12)
	SUBDIVISIONS_PER_BEAT = new_subdivisions
	index = 0
	
	if is_node_ready():
		tempo_timer.stop()
		rebuild_grid()
		update_timer()
	
	if running:
		tempo_timer.start()


func update_timer():
	tempo_timer.wait_time = 60.0 / float(BPM) / SUBDIVISIONS_PER_BEAT
	if running:
		tempo_timer.start()


func play_current_step():
	var ticks_per_step : int = int(float(TICKS_PER_BEAT) / float(SUBDIVISIONS_PER_BEAT))
	var tick_position : int = index * ticks_per_step
	
	if note_ticks.has(tick_position):
		beat_player.play()


func _on_tempo_timer_timeout() -> void:
	if not running:
		return
	
	index = (index + 1) % get_step_count()
	play_current_step()


func move_bar():
	if not running or tempo_timer.is_stopped() or beat_array.size() < 2:
		return
	
	var progress : float = 1.0 - tempo_timer.time_left / tempo_timer.wait_time
	progress = clampf(progress, 0.0, 1.0)
	
	var current_left : Vector2 = cell_left_in_bar_parent(beat_array[index])
	var next_left : Vector2
	
	if index + 1 < beat_array.size():
		next_left = cell_left_in_bar_parent(beat_array[index + 1])
	else:
		var first_left := cell_left_in_bar_parent(beat_array[0])
		var second_left := cell_left_in_bar_parent(beat_array[1])
		next_left = current_left + (second_left - first_left)
	
	var playhead_left := current_left.lerp(next_left,progress)
	var half_widht : float = 0.0
	
	if bar.texture != null:
		half_widht = bar.texture.get_width() * absf(bar.scale.x) / 2.0
	
	bar.position = playhead_left + Vector2(half_widht, 0.0)


func cell_left_in_bar_parent(cell: Control) -> Vector2:
	var cell_point_on_canvas : Vector2 = cell.get_global_transform_with_canvas() * Vector2(0.0, cell.size.y / 2.0)
	
	var bar_parent := bar.get_parent() as CanvasItem
	
	return bar_parent.get_global_transform_with_canvas().affine_inverse() * cell_point_on_canvas


func apply_grid_width():
	beat_h_box.add_theme_constant_override("separation",CELL_GAP)
	
	if beat_h_box.get_parent() is Container:
		beat_h_box.custom_minimum_size.x = GRID_LENGHT
		beat_h_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	else:
		beat_h_box.size.x = GRID_LENGHT


func set_grid_and_clear(new_beats_per_bar : int = BEATS_PER_BAR, new_subdivisions : int = SUBDIVISIONS_PER_BEAT):
	note_ticks.clear()
	set_grid(new_beats_per_bar, new_subdivisions)


func apply_shared_grid(new_beats_per_bar : int, new_subdivisions : int, clear_notes : bool):
	if clear_notes:
		note_ticks.clear()
	
	BEATS_PER_BAR = new_beats_per_bar
	SUBDIVISIONS_PER_BEAT = new_subdivisions
	rebuild_grid()


func play_step(step_index : int):
	if step_index < 0 or step_index >= beat_array.size():
		return
	
	if beat_array[step_index].button_pressed:
		beat_player.play()


func set_bpm(new_bpm : int):
	BPM = new_bpm
	
	tempo_timer.wait_time = (60 / float(BPM) / float(SUBDIVISIONS_PER_BEAT))


func set_play_stop_button(is_on : bool):
	if play_stop_button.button_pressed == is_on:
		return
	
	play_stop_button.set_pressed_no_signal(is_on)
	play_stop_button.animate(is_on)


func _on_setting_popup_button_pressed() -> void:
	settings_popup_panel.popup()


func _on_sequencer_settings_changed(subdivisions : int, beats_per_bar : int, volume : float):
	if beats_per_bar * subdivisions > MAX_GRID_STEPS:
		settings_popup_panel.set_values(SUBDIVISIONS_PER_BEAT, BEATS_PER_BAR, row_volume)
		return
	
	SUBDIVISIONS_PER_BEAT = subdivisions
	BEATS_PER_BAR = beats_per_bar
	row_volume = volume
	
	rebuild_grid()
	update_timer()
	update_row_volume()


func update_row_volume():
	beat_player.volume_db = linear_to_db(row_volume)


func reset_to_master_settings(
	master_BPM : int = BPM,
	master_subdivisions : int = SUBDIVISIONS_PER_BEAT,
	master_beats_per_bar : int = BEATS_PER_BAR,
	master_volume : float = row_volume
	):
	
	BPM = master_BPM
	SUBDIVISIONS_PER_BEAT = master_subdivisions
	BEATS_PER_BAR = master_beats_per_bar
	row_volume = master_volume
	
	rebuild_grid()
	update_timer()
	update_row_volume()
	
	settings_popup_panel.set_values(
	SUBDIVISIONS_PER_BEAT,
	BEATS_PER_BAR,
	row_volume
	)
