extends VBoxContainer



const SUBDIVISIONS_OPTIONS : Array[int] = [1, 2, 3, 4, 6, 8, 12]

@export_enum(
"Quarter:1",
 "Eight:2",
 "Triplet:3",
 "Sixteenth:4",
 "Sextuple:6",
 "Thirty-second:8",
 "12 subdivisions:12"
) var SUBDIVISIONS_PER_BEAT : int = 4

func _on_button_pressed() -> void:
	var current_index := SUBDIVISIONS_OPTIONS.find(SUBDIVISIONS_PER_BEAT)
	if current_index == -1:
		current_index = 0
	
	var next_index := (current_index + 1) % SUBDIVISIONS_OPTIONS.size()
	SUBDIVISIONS_PER_BEAT = SUBDIVISIONS_OPTIONS[next_index]
	
	for child in get_children():
		if child is SequencerRow:
			child.set_grid_and_clear(child.BEATS_PER_BAR, SUBDIVISIONS_PER_BEAT)
