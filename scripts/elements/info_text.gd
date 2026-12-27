extends Label
class_name InfoText

@export var STEP_DELAY := 0.12
@export var END_PAUSE := 0.6
@export var STARTER_TEXT : String = "Click squares to make a beat, then press PLAY!"
@export var AFTER_PLAY_TEXT : String = "Info text will be displayed."
@export var RETURN_TO_DEFAULT_AFTER : float = 5.0

var full_text: String
var visible_chars : int = 0
var max_start : int = 0
var start_index : int = 0
var direction : int = 1
var generation : int = 0
var ticker_timer : Timer
var default_reset_timer : Timer

func _ready() -> void:
	autowrap_mode = TextServer.AUTOWRAP_OFF
	clip_text = true
	
	ticker_timer = Timer.new()
	ticker_timer.one_shot = true
	add_child(ticker_timer)
	ticker_timer.timeout.connect(_advance_ticker)
	
	default_reset_timer = Timer.new()
	default_reset_timer.one_shot = true
	default_reset_timer.wait_time = RETURN_TO_DEFAULT_AFTER
	add_child(default_reset_timer)
	default_reset_timer.timeout.connect(_restore_default_text)
	
	set_ticker_text(text)


func set_ticker_text(new_text : String):
	full_text = new_text
	text = new_text
	generation += 1
	ticker_timer.stop()
	
	default_reset_timer.stop()
	if new_text != STARTER_TEXT:
		default_reset_timer.start()
	
	call_deferred("check_text_width", generation)


func check_text_width(new_generation : int):
	if new_generation != generation:
		return
	
	var font := get_theme_font("font")
	var font_size := get_theme_font_size("font_size")
	visible_chars = 0
	
	for count in range(1, full_text.length() + 1):
		var sample := full_text.substr(0, count)
		var sample_width := font.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		
		if sample_width > size.x:
			break
		
		visible_chars = count
	
	max_start = full_text.length() - visible_chars
	start_index = 0
	direction = 1
	
	if max_start <= 0:
		text = full_text
		return
	
	text = full_text.substr(0, visible_chars)
	schedule_next_step()


func _advance_ticker():
	if direction == 1 and start_index >= max_start:
		direction = -1
	elif direction == -1 and start_index <= 0:
		direction = 1
	
	start_index += direction
	text = full_text.substr(start_index, visible_chars)
	schedule_next_step()


func schedule_next_step():
	var delay := END_PAUSE if start_index == 0 or start_index == max_start else STEP_DELAY
	ticker_timer.start(delay)


func _restore_default_text():
	if full_text != STARTER_TEXT:
		set_ticker_text(STARTER_TEXT)


func switch_to_after_play_text():
	if STARTER_TEXT == AFTER_PLAY_TEXT:
		return
	
	var showing_hint : bool = full_text == STARTER_TEXT
	STARTER_TEXT = AFTER_PLAY_TEXT
	
	if showing_hint:
		set_ticker_text(STARTER_TEXT)
	
