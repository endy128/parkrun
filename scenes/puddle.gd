class_name Puddle
extends Area2D
## A puddle in the road that upsets the steering of anyone who drives over it.

signal splashed

const HALF_HEIGHT := 12.0
const MAX_X := 20 ## Keeps it on the road.

@onready var _splash: CPUParticles2D = $Splash


func _ready() -> void:
	area_entered.connect(func(_dog: Area2D) -> void: splashed.emit())
	hide()


func place(y: float) -> void:
	position = Vector2(randi_range(-MAX_X, MAX_X), y)
	show()


func splash(at_x: float) -> void:
	_splash.position.x = clampf(at_x - position.x, -HALF_HEIGHT, HALF_HEIGHT)
	_splash.restart()
