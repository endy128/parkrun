class_name Bone
extends Area2D
## A bone on the grass: worth a detour, if you can get back in time.

signal collected

const HALF_HEIGHT := 12.0
const POINTS := 3
const MIN_X := 54 ## Off the road, so it takes a real swerve to reach.
const MAX_X := 66

var available := false

var _tween: Tween

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _points: Label = $Points
@onready var _sound: AudioStreamPlayer = $Sound


func _ready() -> void:
	area_entered.connect(func(_dog: Area2D) -> void: collected.emit())
	_points.text = "+%d" % POINTS
	remove()


func place(y: float) -> void:
	remove()
	position = Vector2(randi_range(MIN_X, MAX_X) * (1 if randf() < 0.5 else -1), y)
	available = true
	_sprite.show()
	show()


func remove() -> void:
	if _tween:
		_tween.kill()
	available = false
	_points.hide()
	hide()


## Swaps the bone for the points it was worth, which float away.
func collect() -> void:
	available = false
	_sound.play()
	_sprite.hide()
	_points.position.y = -10.0
	_points.show()
	_tween = create_tween()
	_tween.tween_property(_points, "position:y", -40.0, 0.7)
	_tween.tween_callback(remove)
