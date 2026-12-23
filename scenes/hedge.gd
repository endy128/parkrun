class_name Hedge
extends Node2D
## A pair of hedges with a gap to drive through.

signal hit
signal passed

const HEIGHT := 42.0
const MAX_GAP_OFFSET := 55


func _ready() -> void:
	$Hazard.area_entered.connect(func(_dog: Area2D) -> void: hit.emit())
	$Gap.area_entered.connect(func(_dog: Area2D) -> void: passed.emit())


func randomise_gap() -> void:
	position.x = randi_range(-MAX_GAP_OFFSET, MAX_GAP_OFFSET)
