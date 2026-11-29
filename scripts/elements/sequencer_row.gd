extends Control
class_name SequencerRow



@export var BPM : int = 120
@export var BEAT : AudioStream
@export var PRESSED_BEAT_COLOR : Color = Color.WHITE


@onready var beat_player: AudioStreamPlayer = %BeatPlayer
@onready var tempo_timer: Timer = %Tempo_Timer
@onready var bar: Sprite2D = $Bar
@onready var beat_h_box: HBoxContainer = %BeatHBox


@onready var beat_array : Array = [%Beat_01, %Beat_02, %Beat_03, %Beat_04, %Beat_05, %Beat_06, %Beat_07, %Beat_08, %Beat_09, %Beat_10, %Beat_11, %Beat_12, %Beat_13, %Beat_14, %Beat_15, %Beat_16 ]


var default_beat_color : Color = Color.from_rgba8(63,63,63)
var index : int = 0
var running : bool = false

var default_bar_pos : Vector2 




func _process(_delta: float) -> void:
	move_bar()


func _ready() -> void:
	tempo_timer.wait_time = 60 / (BPM * 4.0)
	beat_player.stream = BEAT
	
	default_bar_pos = bar.position
	
	for beat in beat_array:
		beat.pressed.connect(_on_beat_press)


func _on_run_toggled(toggled_on: bool) -> void:
	running = toggled_on
	index = 0
	
	if running:
		play_current_step()
		tempo_timer.start()
	else:
		bar.position = default_bar_pos
		tempo_timer.stop()


func play_current_step():
	var beat : CheckBox = beat_array[index]
	if beat.button_pressed:
		beat.modulate = PRESSED_BEAT_COLOR
		beat_player.play()
	elif beat.modulate != PRESSED_BEAT_COLOR:
		beat.modulate = default_beat_color


func _on_tempo_timer_timeout() -> void:
	if not running:
		return
	
	index = (index + 1) % beat_array.size()
	play_current_step()


func move_bar():
	if not running or tempo_timer.is_stopped():
		return
	
	var first : CheckBox = beat_array[0]
	var second : CheckBox = beat_array[1]
	
	var first_center_x := beat_h_box.position.x + first.position.x + first.size.x / 2.0
	
	var step_spacing := second.position.x - first.position.x
	
	var progress := 1.0 - tempo_timer.time_left / tempo_timer.wait_time
	
	progress = clampf(progress, 0.0, 1.0)
	
	bar.position.x = first_center_x + (index + progress) * step_spacing * 2


func _on_beat_press():
	for beat in beat_array:
		if beat.button_pressed:
			beat.modulate = PRESSED_BEAT_COLOR
		elif beat.modulate == PRESSED_BEAT_COLOR:
			beat.modulate = default_beat_color
