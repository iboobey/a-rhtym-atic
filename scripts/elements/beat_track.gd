extends Node2D
class_name BeatTrack 


@export var TRACK_NAME : String

@onready var panel: Panel = %Panel
@onready var press_indicator: ColorRect = %PressIndicator

const BEAT : PackedScene = preload("uid://c7i0puo0w01h0")

var beats_list : Array = []
var beat_speed : float = 200
var beat_timer_wait_time : float = 0.7

var beat_click_scorer : int = 0
var beat_score_dict : Dictionary = {
	0 : "Fail",
	1 : "Bad",
	2 : "Meh",
	3 : "Good",
	4 : "Perfect"
}





func _process(delta: float) -> void:
	move_beats(delta)


func _ready() -> void:
	new_beat_timer()


func summon_beat():
	
	
	var hue = randf()
	var module = Color.from_hsv(hue, 1.0, 1.0)
	
	var beat = BEAT.instantiate()
	
	beat.MODULE_COLOR = module
	
	beats_list.append(beat)
	add_child(beat)


func move_beats(delta):
	for beat in beats_list:
		if beat.position.y > panel.size.y:
			delete_beat(beat)
		
		beat.position.y += beat_speed * delta
	control_press_indicator()


func delete_beat(beat : Beat):
	if not is_instance_valid(beat):
		return
	if not beats_list.has(beat):
		return
	
	beats_list.erase(beat)
	beat.queue_free()


func new_beat_timer():
	var beat_timer : Timer = Timer.new()
	beat_timer.wait_time = beat_timer_wait_time + (randf() / 10)
	add_child(beat_timer)
	beat_timer.start()
	
	beat_timer.timeout.connect(_on_beat_timer_timeout)


func control_press_indicator():
	var beat : Beat
	
	if not (beats_list.size() > 0):
		return
	
	beat = beats_list[0]
	
	if beat.position.y + 25 > panel.size.y:
		press_indicator.color = Color(1.0, 1.0, 1.0, 0.5)
		beat_click_scorer = 4
	else:
		if beat.position.y + 75 > panel.size.y:
			press_indicator.color = Color(0.0, 1.0, 0.0, 0.5)
			beat_click_scorer = 3
		else:
			
			if beat.position.y + 125 > panel.size.y:
				press_indicator.color = Color(1.0, 1.0, 0.0, 0.5)
				beat_click_scorer = 2
			else:
				
				if beat.position.y + 175 > panel.size.y:
					press_indicator.color = Color(1.0, 0.647, 0.0, 0.5)
					beat_click_scorer = 1
				else:
					press_indicator.color = Color(1.0, 0.0, 0.0, 0.5)
					beat_click_scorer = 0


func _on_beat_timer_timeout() -> void:
	summon_beat()


func _on_press_button_button_down() -> void:
	print(TRACK_NAME + beat_score_dict[beat_click_scorer])
