extends Node2D
class_name SequencerRow



@export var BPM : int = 120
@export var BEAT : AudioStream


@onready var beat_player: AudioStreamPlayer = %BeatPlayer
@onready var tempo_timer: Timer = %Tempo_Timer


@onready var beat_array : Array = [%Beat_01, %Beat_02, %Beat_03, %Beat_04, %Beat_05, %Beat_06, %Beat_07, %Beat_08, %Beat_09, %Beat_10, %Beat_11, %Beat_12, %Beat_13, %Beat_14, %Beat_15, %Beat_16 ]

var index : int = 0
var running : bool = false




func _ready() -> void:
	tempo_timer.wait_time = 60 / (BPM * 4.0)
	beat_player.stream = BEAT





func _on_run_toggled(toggled_on: bool) -> void:
	running = toggled_on
	index = 0
	
	if running:
		play_current_step()
		tempo_timer.start()
	else:
		tempo_timer.stop()
	


func play_current_step():
	if beat_array[index].button_pressed:
		beat_player.play()


func _on_tempo_timer_timeout() -> void:
	if not running:
		return
	
	index = (index + 1) % beat_array.size()
	play_current_step()
