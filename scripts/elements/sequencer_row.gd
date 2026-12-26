extends Control
class_name SequencerRow

signal playback_requested(row : SequencerRow, enabled : bool)
signal playback_looped
signal popup_clicked

const TOTAL_GAP_WIDHT_PER_CHUNK : float = 32.0
const TICKS_PER_BEAT : int = 48
const SEQUENCER_THEME = preload("uid://bk35nwrorbexp")
const SCROLL_TWEEN_DURATION : float = 0.16
const LONG_SOUND_SECONDS : float = 2.8

@export_category("Beat Metrics")
@export_range(40, 240, 1) var BPM : int = 120
@export_enum(
	"Acoustic Bass Drum 02",
	"Bass Drum",
	"Bass Slap 01",
	"Bass Slap 02",
	"Cello",
	"Church Organ 04",
	"Crash 01",
	"Crash 02",
	"Dong 01",
	"Dong 02",
	"Dong 03",
	"Flute",
	"Harpsichord",
	"Hit 01",
	"Hit 02",
	"Muffled Snare",
	"Open Hi-Hat 02",
	"Piano",
	"Ride 01",
	"Ride 02",
	"Snaph",
	"Snare 04",
	"Snare 07",
	"Snare Rim",
	"Soft Kick 02",
	"Steel Guitar",
	"Tom 05",
	"Trumpet",
	"Violin Double Stop",
	"Violin Fingered",
	"Violin Pizzicato"
) var START_SOUND : String = "Bass Drum"

var BEAT : AudioStream

@export var STARTER_NOTES : Array[int] = []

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
@export var BEAT_COLOR_A : Color = Color.from_rgba8(42, 45, 48)
@export var BEAT_COLOR_B : Color = Color.from_rgba8(51, 54, 57)
@export var PRESSED_BEAT_COLOR : Color = Color("ff1ed7")

@export_range(128.0, 1280.0, 1.0) var GRID_LENGHT : float = 1024.0
@export_range(0, 16, 1) var CELL_GAP : int = 0 

@export var CONTROLLER : SequencerController

@onready var beat_player: AudioStreamPlayer = %BeatPlayer
@onready var beat_h_box: HBoxContainer = %BeatHBox
@onready var bar: Sprite2D = $Bar
@onready var play_stop_button: PlayStopButton = %PlayStopButton
@onready var settings_popup_panel: SequencerPopupPanel = %SequencerPopupPanel
@onready var beat_scroll: ScrollContainer = %BeatScroll
@onready var setting_popup_button: Button = %SettingPopupButton
@onready var sound_popup_panel: SoundPopupPanel = %SoundPopupPanel
@onready var sound_popup_button: ScrollingButton = %SoundPopupButton



var generated_step_count : int = 0
var chunk_count : int = SequencerRules.INITIAL_CHUNK_COUNT

var row_volume : float = 1.0

var beat_array : Array[BaseButton] = []
var note_ticks : Array[int] = []

var index : int = 0
var running : bool = false
var default_bar_pos : Vector2 

var playback_end_step : int = 0

var scroll_tween : Tween



func _process(_delta: float) -> void:
	move_bar()


func _ready() -> void:
	settings_popup_panel.setting_changed.connect(_on_sequencer_settings_changed)
	settings_popup_panel.set_values(
		SUBDIVISIONS_PER_BEAT,
		BEATS_PER_BAR,
		1.0
	)
	
	settings_popup_panel.note_color_changed.connect(_on_note_color_changed)
	settings_popup_panel.set_note_color(PRESSED_BEAT_COLOR)
	
	GRID_LENGHT /= beat_h_box.scale.x
	apply_grid_width()
	
	default_bar_pos = bar.position
	
	BEAT = SoundPopupPanel.SOUNDS[START_SOUND]
	
	sound_popup_button.set_scrolling_text(sound_popup_panel.selected_sound_name(BEAT))
	beat_player.stream = BEAT
	
	rebuild_grid()


func get_step_count():
	return BEATS_PER_BAR * SUBDIVISIONS_PER_BEAT


func rebuild_grid():
	for child in beat_h_box.get_children():
		beat_h_box.remove_child(child)
		child.queue_free()
	
	beat_array.clear()
	generated_step_count = 0
	index = 0
	
	for chunk in range(chunk_count):
		append_step_chunk()
	
	beat_scroll.scroll_horizontal = 0


func get_beats_per_chunk():
	return SequencerRules.BEATS_PER_CHUNK


func get_steps_per_chunk():
	return get_beats_per_chunk() * SUBDIVISIONS_PER_BEAT


func append_step_chunk():
	if BEATS_PER_BAR <= 0 or SUBDIVISIONS_PER_BEAT <= 0:
		return
	
	var steps_to_add : int = get_steps_per_chunk()
	if steps_to_add <= 0:
		return
	
	var ticks_per_step : int = int(float(TICKS_PER_BEAT) / float(SUBDIVISIONS_PER_BEAT))
	
	var chunk_width : float = (GRID_LENGHT * float(get_beats_per_chunk()) / float(BEATS_PER_BAR))
	
	var chunk_width_pixels : int = roundi(chunk_width)
	var base_cell_width : int = floori(float(chunk_width_pixels) / float(steps_to_add))
	
	var extra_pixels : int = chunk_width_pixels - base_cell_width * steps_to_add
	
	
	for step in range(steps_to_add):
		var step_index = generated_step_count
		var cell : Button = Button.new()
		var cell_width : int = base_cell_width
		
		if step < extra_pixels:
			cell_width += 1
		
		cell.name = "Step_%04d" % (step_index + 1)
		cell.text = ""
		cell.toggle_mode = true
		cell.focus_mode = Control.FOCUS_NONE
		
		cell.custom_minimum_size = Vector2(cell_width, 80.0)
		cell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		cell.size_flags_vertical = Control.SIZE_FILL
		
		cell.theme = SEQUENCER_THEME
		
		var tick_position : int = step_index * ticks_per_step
		cell.button_pressed = note_ticks.has(tick_position)
		cell.toggled.connect(_on_cell_toggled.bind(step_index))
		
		var beat_index : int = floori(float(step_index) / float(SUBDIVISIONS_PER_BEAT))
		var beat_in_bar : int = beat_index % BEATS_PER_BAR
		
		apply_cell_color(cell, cell.button_pressed,beat_in_bar)
		
		beat_h_box.add_child(cell)
		beat_array.append(cell)
		generated_step_count += 1


func _on_cell_toggled(is_on: bool, step: int) -> void:
	var ticks_per_step : int = int(float(TICKS_PER_BEAT) / float(SUBDIVISIONS_PER_BEAT))
	var tick_position := step * ticks_per_step
	
	var beat_index : int = floori(float(step) / float(SUBDIVISIONS_PER_BEAT))
	var beat_in_bar : int = beat_index % BEATS_PER_BAR
	
	if is_on:
		if not note_ticks.has(tick_position):
			note_ticks.append(tick_position)
			note_ticks.sort()
	else:
		note_ticks.erase(tick_position)
	
	apply_cell_color(beat_array[step], is_on, beat_in_bar)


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
	playback_requested.emit(self, toggled_on)


func start_playback():
	if running:
		return
	
	playback_end_step = generated_step_count
	
	set_play_stop_button(true)
	running = true
	index = 0
	play_current_step()


func stop_playback():
	set_play_stop_button(false)
	running = false
	index = 0
	bar.position = default_bar_pos


func play_current_step():
	var ticks_per_step : int = int(float(TICKS_PER_BEAT) / float(SUBDIVISIONS_PER_BEAT))
	var tick_position : int = index * ticks_per_step
	
	if note_ticks.has(tick_position):
		beat_player.play()
	elif BEAT.get_length() > LONG_SOUND_SECONDS:
		beat_player.stop()


func move_bar():
	if CONTROLLER == null or beat_array.is_empty():
		return
	if SUBDIVISIONS_PER_BEAT <= 0:
		return
	
	var ticks_per_step : float = float(TICKS_PER_BEAT) / float(SUBDIVISIONS_PER_BEAT)
	var loop_ticks : float = ticks_per_step * float(beat_array.size())
	if loop_ticks <= 0.0:
		return
	
	var row_tick : float = 0.0 
	if running:
		row_tick = fposmod(CONTROLLER.get_transport_ticks(), loop_ticks)
	
	var step_position : float = row_tick / ticks_per_step
	var current_step : int = mini(floori(step_position), beat_array.size() - 1)
	var progress : float = step_position - floorf(step_position)
	
	var current_left : Vector2 = cell_left_in_bar_parent(beat_array[current_step])
	var next_left : Vector2
	
	if (current_step + 1) < beat_array.size():
		next_left = cell_left_in_bar_parent(beat_array[current_step + 1])
	elif beat_array.size() > 1:
		var previous_left : Vector2 = cell_left_in_bar_parent(beat_array[current_step - 1])
		next_left = current_left + (current_left - previous_left)
	else:
		next_left = current_left + Vector2(beat_array[current_step].size.x, 0.0)
	
	var playhead_left := current_left.lerp(next_left, progress)
	var half_width : float = 0.0
	
	if bar.texture != null:
		half_width = bar.texture.get_width() * absf(bar.scale.x) / 2.0
	
	bar.position = playhead_left + Vector2(half_width, 0.0)
	
	var view : Rect2 = beat_scroll.get_global_rect()
	bar.visible = bar.global_position.x >= view.position.x and bar.global_position.x <= view.end.x


func cell_left_in_bar_parent(cell: Control) -> Vector2:
	var cell_point_on_canvas : Vector2 = cell.get_global_transform_with_canvas() * Vector2(0.0, cell.size.y / 2.0)
	
	var bar_parent := bar.get_parent() as CanvasItem
	
	return bar_parent.get_global_transform_with_canvas().affine_inverse() * cell_point_on_canvas


func apply_grid_width():
	beat_h_box.add_theme_constant_override("separation",0)


func set_play_stop_button(is_on : bool):
	if play_stop_button.button_pressed == is_on:
		return
	
	play_stop_button.set_pressed_no_signal(is_on)
	play_stop_button.animate(is_on)


func _on_sequencer_settings_changed(subdivisions : int, beats_per_bar : int, volume : float):
	if not configure_grid(beats_per_bar, subdivisions):
		settings_popup_panel.set_values(
			SUBDIVISIONS_PER_BEAT,
			BEATS_PER_BAR,
			row_volume
		)
		return
	
	row_volume = volume
	update_row_volume()
	
	settings_popup_panel.set_values(
		SUBDIVISIONS_PER_BEAT,
		BEATS_PER_BAR,
		row_volume
		)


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
	update_row_volume()
	
	settings_popup_panel.set_values(
	SUBDIVISIONS_PER_BEAT,
	BEATS_PER_BAR,
	row_volume
	)


func configure_grid(new_beats_per_bar : int, new_subdivisions : int, _clear_notes : bool = true):
	if new_beats_per_bar < 1 or new_beats_per_bar > 12:
		push_warning("Beats per bar must be between 1 and 12.")
		return false
	
	if not SequencerRules.ALLOWED_SUBDIVISIONS.has(new_subdivisions):
		push_warning("Unsupported subdivision: %d" % new_subdivisions)
		return false
	
	if new_beats_per_bar * new_subdivisions > SequencerRules.MAX_STEPS_PER_BAR:
		push_warning("This grid exceeds the maximum number of steps.")
		return false
	
	if new_beats_per_bar == BEATS_PER_BAR and new_subdivisions == SUBDIVISIONS_PER_BEAT:
		return true
	
	var was_running : bool = running
	var old_subdivisions := SUBDIVISIONS_PER_BEAT
	var beat_position : float = float(index) / float(old_subdivisions) if old_subdivisions > 0 else 0.0
	
	BEATS_PER_BAR = new_beats_per_bar
	SUBDIVISIONS_PER_BEAT = new_subdivisions
	rebuild_grid()
	
	index = clampi(roundi(beat_position * float(new_subdivisions)), 0, maxi(beat_array.size() - 1, 0))
	
	running = was_running
	
	settings_popup_panel.set_values(
		SUBDIVISIONS_PER_BEAT,
		BEATS_PER_BAR,
		row_volume
	)
	
	return true


func clear_pattern():
	for cell in beat_array:
		cell.button_pressed = false
	
	note_ticks.clear()


func add_step_chunk():
	if running:
		return false
	
	chunk_count += 1
	append_step_chunk()
	return true


func can_remove_last_step_chunk():
	if running:
		return false
	
	var steps_per_chunk : int = get_steps_per_chunk()
	if steps_per_chunk <= 0:
		return false
	
	if generated_step_count <= steps_per_chunk * SequencerRules.INITIAL_CHUNK_COUNT:
		return false
	
	var first_removed_step : int = generated_step_count - steps_per_chunk
	var ticks_per_step : int = int(float(TICKS_PER_BEAT) / float(SUBDIVISIONS_PER_BEAT))
	
	var first_removed_tick : int = first_removed_step * ticks_per_step
	var end_removed_tick : int = generated_step_count * ticks_per_step
	
	for tick in note_ticks:
		if tick >= first_removed_tick and tick < end_removed_tick:
			return false
	
	return true


func remove_last_step_chunk():
	if not can_remove_last_step_chunk():
		return false
	
	var steps_per_chunk : int = get_steps_per_chunk()
	var first_removed_step : int = generated_step_count - steps_per_chunk
	
	for step in range(generated_step_count - 1, first_removed_step - 1, -1):
		var cell_index : int = beat_array.size() - 1
		var cell : BaseButton = beat_array[cell_index]
		
		beat_array.pop_back()
		beat_h_box.remove_child(cell)
		cell.queue_free()
	
	generated_step_count -= steps_per_chunk
	chunk_count -= 1
	
	return true


func smoothly_reveal_step(step_index : int):
	if step_index < 0 or step_index >= beat_array.size():
		return
	
	if is_instance_valid(scroll_tween) and scroll_tween.is_running():
		return
	
	
	var cell : Control = beat_array[step_index] as Control
	var viewport_rect : Rect2 = beat_scroll.get_global_rect()
	var cell_rect : Rect2 = cell.get_global_rect()
	
	var margin : float = 12.0
	var scroll_change : float = 0.0
	
	if cell_rect.position.x < viewport_rect.position.x + margin:
		scroll_change = cell_rect.position.x - (viewport_rect.position.x + margin)
	elif cell_rect.end.x > viewport_rect.end.x - margin:
		scroll_change = cell_rect.end.x - (viewport_rect.end.x - margin)
	
	if is_zero_approx(scroll_change):
		return
	
	var scrollbar : HScrollBar = beat_scroll.get_h_scroll_bar()
	var max_scroll : float = maxf(scrollbar.min_value, scrollbar.max_value - scrollbar.page)
	var target_scroll : float = clampf(float(beat_scroll.scroll_horizontal) + scroll_change, scrollbar.min_value, max_scroll)
	
	if is_equal_approx(target_scroll, float(beat_scroll.scroll_horizontal)):
		return
	
	scroll_tween = create_tween()
	scroll_tween.set_trans(Tween.TRANS_SINE)
	scroll_tween.set_ease(Tween.EASE_IN_OUT)
	
	scroll_tween.tween_property(
		beat_scroll,
		"scroll_horizontal",
		target_scroll,
		0.16
	)


func _on_setting_popup_button_toggled(toggled_on: bool) -> void:
	popup_clicked.emit()
	if toggled_on:
		setting_popup_button.set_pressed_no_signal(true)
		settings_popup_panel.popup()
	else:
		settings_popup_panel.hide()


func _on_sequencer_popup_panel_popup_hide() -> void:
	setting_popup_button.set_pressed_no_signal(false)


func on_shared_clock_tick(global_tick: int) -> void:
	if not running or SUBDIVISIONS_PER_BEAT <= 0:
		return
	
	var ticks_per_step := int(float(TICKS_PER_BEAT) / float(SUBDIVISIONS_PER_BEAT))
	var loop_ticks := generated_step_count * ticks_per_step
	if loop_ticks <= 0:
		return
	
	var local_tick := posmod(global_tick, loop_ticks)
	index = mini(int(float(local_tick) / float(ticks_per_step)), generated_step_count - 1)
	
	if local_tick == 0 and global_tick > 0:
		playback_looped.emit()
	
	if local_tick % ticks_per_step == 0:
		play_current_step()


func set_transport_enabled(enabled : bool):
	running = enabled
	set_play_stop_button(enabled)
	
	beat_player.stop()
	
	if not enabled:
		index = 0
		bar.position = default_bar_pos


func _on_sound_popup_panel_sound_selected(sound_name: String, sound: AudioStream) -> void:
	sound_popup_button.set_scrolling_text(sound_name)
	BEAT = sound
	beat_player.stream = sound


func _on_sound_popup_button_toggled(toggled_on: bool) -> void:
	popup_clicked.emit()
	if toggled_on:
		sound_popup_button.set_pressed_no_signal(true)
		sound_popup_panel.popup()
	else:
		sound_popup_panel.hide()


func lock_popups(locked : bool):
	if locked:
		close_popups()
	
	%SettingIcon.modulate.a = 0.25 if locked else 1.0
	setting_popup_button.disabled = locked
	sound_popup_button.disabled = locked


func close_popups():
	settings_popup_panel.hide()
	sound_popup_panel.hide()


func _on_sound_popup_panel_popup_hide() -> void:
	sound_popup_button.set_pressed_no_signal(false)
	sound_popup_panel.preview_player.stop()


func add_starter_notes():
	var ticks_per_step : int = int(float(TICKS_PER_BEAT) / float(SUBDIVISIONS_PER_BEAT))
	for step in STARTER_NOTES:
		note_ticks.append(step * ticks_per_step)


func _on_note_color_changed(color : Color):
	PRESSED_BEAT_COLOR = color
	
	for cell in beat_array:
		if cell.button_pressed:
			cell.modulate = color
