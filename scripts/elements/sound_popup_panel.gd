extends PopupPanel
class_name SoundPopupPanel

signal sound_selected(name : String, sound : AudioStream)

@onready var sound_option_button: OptionButton = %SoundOptionButton
@onready var preview_button: Button = %PreviewButton
@onready var preview_player: AudioStreamPlayer = %PreviewPlayer
@onready var preview_timer: Timer = %PreviewTimer


const SOUNDS : Dictionary = {
	"Acoustic Bass Drum 02": preload("res://music/bassdrum_acoustic02.ogg"),
	"Bass Drum": preload("res://music/bassdrum01.ogg"),
	"Bass Slap 01": preload("res://music/bassslap01.ogg"),
	"Bass Slap 02": preload("res://music/bassslap02.ogg"),
	"Cello": preload("res://music/cello01.ogg"),
	"Church Organ 04": preload("res://music/church_organ04.ogg"),
	"Crash 01": preload("res://music/crash01.ogg"),
	"Crash 02": preload("res://music/crash02.ogg"),
	"Dong 01": preload("res://music/dong01.ogg"),
	"Dong 02": preload("res://music/dong02.ogg"),
	"Dong 03": preload("res://music/dong03.ogg"),
	"Flute": preload("res://music/flute01.ogg"),
	"Harpsichord": preload("res://music/harpsichord01.ogg"),
	"Hit 01": preload("res://music/hit01.ogg"),
	"Hit 02": preload("res://music/hit02.ogg"),
	"Muffled Snare": preload("res://music/snare_muffled01.ogg"),
	"Open Hi-Hat 02": preload("res://music/hihat_opened02.ogg"),
	"Piano": preload("res://music/piano01.ogg"),
	"Ride 01": preload("res://music/ride01.ogg"),
	"Ride 02": preload("res://music/ride02.ogg"),
	"Snaph": preload("res://music/snaph01.ogg"),
	"Snare 04": preload("res://music/snare04.ogg"),
	"Snare 07": preload("res://music/snare07.ogg"),
	"Snare Rim": preload("res://music/snare_rim01.ogg"),
	"Soft Kick 02": preload("res://music/kick_soft02.ogg"),
	"Steel Guitar": preload("res://music/steel_guitar01.ogg"),
	"Tom 05": preload("res://music/tom05.ogg"),
	"Trumpet": preload("res://music/trumpet01.ogg"),
	"Violin Double Stop": preload("res://music/violin_double_stop01.ogg"),
	"Violin Fingered": preload("res://music/violin_fingered01.ogg"),
	"Violin Pizzicato": preload("res://music/violin_pizzicato01.ogg"),
}



func _ready() -> void:
	popup_window = false
	for sound_name in SOUNDS:
		sound_option_button.add_item(sound_name)


func selected_sound_name(sound : AudioStream):
	for index in sound_option_button.item_count:
		var sound_name : String = sound_option_button.get_item_text(index)
		
		if SOUNDS[sound_name] == sound:
			sound_option_button.select(index)
			return sound_name
	
	sound_option_button.select(-1)
	return "Pick SOUND!"


func _on_sound_option_button_item_selected(index: int) -> void:
	preview_player.stop()
	var sound_name : String = sound_option_button.get_item_text(index)
	sound_selected.emit(sound_name, SOUNDS[sound_name])


func _on_preview_timer_timeout() -> void:
	preview_player.stop()


func _on_preview_button_button_up() -> void:
	preview_timer.start()


func _on_preview_button_button_down() -> void:
	if sound_option_button.selected == -1:
		return
	
	var sound_name : String = sound_option_button.get_item_text(sound_option_button.selected)
	
	preview_timer.stop()
	preview_player.stream = SOUNDS[sound_name]
	preview_player.play()
