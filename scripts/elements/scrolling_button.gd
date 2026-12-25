extends Button
class_name ScrollingButton 

@export var VISIBLE_LETTERS : int = 6
@export var SECOND_PER_LETTER : float = 0.3

const GAP : String = "   " 

var full_text : String = ""
var offset : int = 0
var time_passed : float = 0.0


func _process(delta: float) -> void:
	if full_text.length() <= VISIBLE_LETTERS:
		return
	
	time_passed += delta
	
	if time_passed >= SECOND_PER_LETTER:
		time_passed = 0.0
		offset = (offset + 1) % (full_text.length() + GAP.length())
		show_letters()


func set_scrolling_text(new_text : String):
	full_text = new_text
	offset = 0
	time_passed = 0.0
	show_letters()


func show_letters():
	if full_text.length() <= VISIBLE_LETTERS:
		text = full_text
		return
	
	var looped_text : String = full_text + GAP + full_text
	text = looped_text.substr(offset, VISIBLE_LETTERS)
