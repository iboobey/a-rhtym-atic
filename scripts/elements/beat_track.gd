extends Node2D

const BEAT : PackedScene = preload("uid://c7i0puo0w01h0")
@onready var panel: Panel = %Panel

var beats_list : Array = []
var beat_speed : float = 200

func _process(delta: float) -> void:
	move_beats(delta)


func _ready() -> void:
	summon_beat()


func summon_beat():
	
	
	await new_beat_timer()
	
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


func delete_beat(beat : Beat):
	if not is_instance_valid(beat):
		return
	if not beats_list.has(beat):
		return
	
	beats_list.erase(beat)
	beat.queue_free()
	summon_beat()


func new_beat_timer() -> bool:
	var beat_timer : Timer = Timer.new()
	beat_timer.wait_time = randf_range(0.0, 0.8)
	beat_timer.one_shot = true
	add_child(beat_timer)
	beat_timer.start()
	
	await beat_timer.timeout
	
	beat_timer.queue_free()
	
	return true
