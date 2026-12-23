class_name Dog
extends Area2D
## The driver. Steering is like balancing a stick: a turn keeps speeding up by
## itself in the direction last steered until it is countered the other way.

const HALF_LENGTH := 31.0
const STEER_ACCELERATION := 900.0
const DRIFT_ACCELERATION := 150.0
const MAX_X := 70.0 ## How far the car can go from the middle of the road.
const MAX_TURN_DEGREES := 18.0
const HALF_TURN_SPEED := 60.0 ## Sideways speed at which the car is half turned.
const TURN_STEP_DEGREES := 3.0 ## Turn in steps, like a sprite sheet would.
const TURN_RESPONSE := 14.0
const MAX_HITBOX_DEGREES := 6.0 ## The hitbox turns less, to keep the gaps fair.
const SQUEALS_PER_SECOND := 1.2

var velocity_x := 0.0

var _driving := false
var _drift_direction := 0.0
var _turn := 0.0

@onready var _body: Node2D = $Body
@onready var _hitbox: CollisionShape2D = $Shape
@onready var _head: AnimatedSprite2D = $Body/Head
@onready var _head_rest_x := _head.position.x
@onready var _tyre_sound: AudioStreamPlayer = $TyreSound
@onready var _crash_sound: AudioStreamPlayer = $CrashSound


func _process(delta: float) -> void:
	if _driving:
		steer(Input.get_axis("left", "right"), delta)


func steer(direction: float, delta: float) -> void:
	if direction != 0.0:
		_drift_direction = signf(direction)
		if randf() < SQUEALS_PER_SECOND * delta:
			_tyre_sound.play()
	velocity_x += (direction * STEER_ACCELERATION + _drift_direction * DRIFT_ACCELERATION) * delta
	position.x += velocity_x * delta
	if absf(position.x) >= MAX_X:
		position.x = clampf(position.x, -MAX_X, MAX_X)
		velocity_x = 0.0
	_head.position.x = _head_rest_x + signf(direction) # Lean into the turn.
	var target := MAX_TURN_DEGREES * velocity_x / (absf(velocity_x) + HALF_TURN_SPEED)
	_set_turn(lerpf(_turn, target, 1.0 - exp(-TURN_RESPONSE * delta)))


func start() -> void:
	position.x = 0.0
	_set_turn(0.0)
	velocity_x = 0.0
	_drift_direction = 0.0
	_driving = true


func crash() -> void:
	_driving = false
	_head.position.x = _head_rest_x
	_tyre_sound.stop()
	_crash_sound.play()


func _set_turn(degrees: float) -> void:
	_turn = degrees
	_body.rotation_degrees = snappedf(degrees, TURN_STEP_DEGREES)
	_hitbox.rotation_degrees = clampf(degrees, -MAX_HITBOX_DEGREES, MAX_HITBOX_DEGREES)
