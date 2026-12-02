extends CheckButton
class_name PlayStopButton

@onready var PLAY_STOP_BUTTON: PlayStopButton = %PlayStopButton
@onready var PLAY_STOP_BUTTON_CIRCLE: Sprite2D = %PlayStopButtonCircle

var on_offset : Vector2 = Vector2(0, -51 * 2.5)
var off_offset : Vector2 = Vector2.ZERO

var button_home_position


var green : Color = Color(0.095, 0.73, 0.073, 1.0)
var red : Color = Color(0.8, 0.0, 0.0, 1.0)

var pos_tween : Tween
var color_tween : Tween

func _ready() -> void:
	button_home_position = PLAY_STOP_BUTTON_CIRCLE.position
	PLAY_STOP_BUTTON_CIRCLE.modulate = red


func _on_pressed() -> void:
	var is_on : bool = PLAY_STOP_BUTTON.button_pressed
	animate(is_on)


func animate(is_on : bool):
	animate_modulation(is_on, PLAY_STOP_BUTTON_CIRCLE)
	animate_position(is_on, PLAY_STOP_BUTTON_CIRCLE)


func animate_position(is_on : bool, circle : Sprite2D):
	if pos_tween != null and pos_tween.is_running():
		pos_tween.kill()
	
	var target_pos : Vector2 = button_home_position + (on_offset if is_on else off_offset) 
	
	
	pos_tween = create_tween()
	pos_tween.set_parallel(true)
	pos_tween.set_trans(Tween.TRANS_SINE)
	pos_tween.set_ease(Tween.EASE_OUT)
	pos_tween.tween_property(circle, "position", target_pos, 0.3)


func animate_modulation(is_on : bool, circle : Sprite2D):
	if color_tween != null and color_tween.is_running():
		color_tween.kill()
	
	
	var target_color : Color = (green if is_on else red)
	
	
	color_tween = create_tween()
	color_tween.set_parallel(true)
	color_tween.set_trans(Tween.TRANS_SINE)
	color_tween.set_ease(Tween.EASE_OUT)
	color_tween.tween_property(circle, "modulate",target_color, 0.3)
