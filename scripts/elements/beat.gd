extends Node2D
class_name Beat

@export var MODULE_COLOR : Color = Color.WHITE

func _ready() -> void:
	modulate = MODULE_COLOR
