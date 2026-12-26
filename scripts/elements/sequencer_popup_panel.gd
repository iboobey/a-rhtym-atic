extends PopupPanel
class_name SequencerPopupPanel

signal setting_changed(subdivisions : int, beats_per_bar : int, volume : float)
signal note_color_changed(color : Color)


@onready var subdivisions_per_beat_button: OptionButton = %SubdivisionsPerBeatButton
@onready var beats_per_bar_button: SpinBox = %BeatsPerBarButton
@onready var volume_slider: HSlider = %Volume
@onready var note_color_button: ColorPickerButton = %NoteColorButton
@onready var color_swatch: Panel = %ColorSwatch


var syncing_controls : bool = false



func _ready() -> void:
	popup_window = false
	subdivisions_per_beat_button.item_selected.connect(_on_subdivisions_selected)
	beats_per_bar_button.value_changed.connect(_on_beats_changed)
	volume_slider.value_changed.connect(_on_volume_changed)
	note_color_button.color_changed.connect(_on_note_color_changed)
	
	var picker : ColorPicker = note_color_button.get_picker()
	picker.sampler_visible = false
	picker.color_modes_visible = false
	picker.sliders_visible = false
	picker.hex_visible = false
	picker.presets_visible = false


func set_values(subdivisions : int, beats_per_bar : int, volume : float):
	syncing_controls = true
	
	for i in subdivisions_per_beat_button.item_count:
		if subdivisions_per_beat_button.get_item_id(i) == subdivisions:
			subdivisions_per_beat_button.select(i)
			break
	
	beats_per_bar_button.value = beats_per_bar
	volume_slider.value = volume
	
	syncing_controls = false


func _on_subdivisions_selected(_index : int):
	if syncing_controls:
		return
	
	emit_settings()


func _on_beats_changed(_value : float):
	if syncing_controls:
		return
	
	emit_settings()


func _on_volume_changed(_value : float):
	if syncing_controls:
		return
	
	emit_settings()


func emit_settings():
	setting_changed.emit(
		subdivisions_per_beat_button.get_selected_id(),
		floori(beats_per_bar_button.value),
		volume_slider.value
	)


func _on_note_color_changed(color : Color):
	color_swatch.self_modulate = color
	note_color_changed.emit(color)


func set_note_color(color : Color):
	color_swatch.self_modulate = color
	note_color_button.color = color
