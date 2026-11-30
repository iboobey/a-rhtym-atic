extends Control
class_name SequencerRow



const TICKS_PER_BEAT : int = 48
const ALLOWED_SUBDIVISIONS : Array[int] = [1, 2, 3, 4, 6, 8, 12]


@export_range(40, 240, 1) var BPM : int = 120
@export var BEAT : AudioStream
@export var PRESSED_BEAT_COLOR : Color = Color.WHITE

@export_range(1, 12, 1) var BEATS_PER_BAR : int = 4
@export_enum("Quarter:1",
 "Eight:2",
 "Triplet:3",
 "Sixteenth:4",
 "Sextuple:6",
 "Thirty-second:8",
 "12 subdivisions:12"
) var SUBDIVISIONS_PER_BEAT : int = 4



@onready var beat_player: AudioStreamPlayer = %BeatPlayer
@onready var tempo_timer: Timer = %Tempo_Timer
@onready var beat_h_box: HBoxContainer = %BeatHBox
@onready var bar: Sprite2D = $Bar


var beat_array : Array[CheckBox] = []
var note_ticks : Array[int] = []

var index : int = 0
var running : bool = false
var default_beat_color : Color = Color.from_rgba8(63,63,63)
var default_bar_pos : Vector2 






func _process(_delta: float) -> void:
	move_bar()


func _ready() -> void:
	beat_player.stream = BEAT
	default_bar_pos = bar.position
	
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
		var cell : CheckBox = CheckBox.new()
		cell.name = "Step_%02d" % (step + 1)
		cell.text = ""
		cell.focus_mode = Control.FOCUS_NONE
		cell.custom_minimum_size = Vector2(40, 40)
		cell.size_flags_horizontal = Control.SIZE_FILL
		
		cell.add_theme_color_override("checkbox_checked_color", PRESSED_BEAT_COLOR)
		cell.add_theme_color_override("checkbox_unchecked_color", default_beat_color)
		
		var tick_position : int = step * ticks_per_step
		cell.button_pressed = note_ticks.has(tick_position)
		
		cell.toggled.connect(_on_cell_toggled.bind(step))
		
		beat_h_box.add_child(cell)
		beat_array.append(cell)


func _on_cell_toggled(is_on: bool, step: int) -> void:
	var ticks_per_step := TICKS_PER_BEAT / SUBDIVISIONS_PER_BEAT
	var tick_position := step * ticks_per_step

	if is_on:
		if not note_ticks.has(tick_position):
			note_ticks.append(tick_position)
			note_ticks.sort()
	else:
		note_ticks.erase(tick_position)


func _on_run_toggled(toggled_on: bool) -> void:
	running = toggled_on
	index = 0
	
	if running:
		play_current_step()
		tempo_timer.start()
	else:
		tempo_timer.stop()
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
