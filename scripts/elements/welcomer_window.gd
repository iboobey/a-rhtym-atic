extends CanvasLayer
class_name WelcomerWindow


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	show()
	get_tree().paused = true



func _on_start_button_pressed() -> void:
	get_tree().paused = false
	hide()
