extends ScrollContainer
class_name SequencerScroll

@export var SCROLL_STEP : int = 30


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.shift_pressed:
		return
	
	if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		scroll_vertical += SCROLL_STEP
		accept_event()
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		scroll_vertical -= SCROLL_STEP
		accept_event()
