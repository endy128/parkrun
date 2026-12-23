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
const SKID_SECONDS := 0.6
const SKID_NUDGE_MIN := 15.0 ## Sideways speed that a puddle adds, either way.
const SKID_NUDGE_MAX := 35.0
const FRONT_WHEEL_DEGREES := 18.0
const WIND := 2.4 ## How much faster the ears and tongue flap while driving.
const MAX_HITBOX_DEGREES := 6.0 ## The hitbox turns less, to keep the gaps fair.
const SQUEALS_PER_SECOND := 1.2
const EXPLOSION_SECONDS := 1.1
const SOOT := Color(0.24, 0.21, 0.23)

var velocity_x := 0.0

var _driving := false
var _drift_direction := 0.0
var _turn := 0.0
var _steering := 0.0 ## Where the steering wheel is, from -1 to 1.
var _rolled := 0.0
var _skid_left := 0.0
var _grip := 1.0
var _explosion_tween: Tween
var _wheel_places: Array[Vector2] = []

@onready var _body: Node2D = $Body
@onready var _hitbox: CollisionShape2D = $Shape
@onready var _wheels: Array[Node] = $Body/Wheels.get_children()
@onready var _front_wheels: Array[Node2D] = [$Body/Wheels/FrontLeft, $Body/Wheels/FrontRight]
@onready var _car: Sprite2D = $Body/Car
@onready var _arms: Sprite2D = $Body/Arms
@onready var _head: AnimatedSprite2D = $Body/Head
@onready var _head_rest_x := _head.position.x
@onready var _tyre_sound: AudioStreamPlayer = $TyreSound
@onready var _crash_sound: AudioStreamPlayer = $CrashSound
@onready var _explosion: Sprite2D = $Explosion
@onready var _explosion_sound: AudioStreamPlayer = $ExplosionSound
@onready var _debris: CPUParticles2D = $Debris


func _ready() -> void:
	for wheel: Sprite2D in _wheels:
		_wheel_places.append(wheel.position)


func _process(delta: float) -> void:
	if _driving:
		steer(Input.get_axis("left", "right"), delta)


func steer(direction: float, delta: float) -> void:
	if direction != 0.0:
		_drift_direction = signf(direction)
		if randf() < SQUEALS_PER_SECOND * delta:
			_tyre_sound.play()
	if _skid_left > 0.0:
		_skid_left -= delta
		if _skid_left <= 0.0:
			_grip = 1.0
	velocity_x += (direction * STEER_ACCELERATION * _grip + _drift_direction * DRIFT_ACCELERATION) * delta
	position.x += velocity_x * delta
	if absf(position.x) >= MAX_X:
		position.x = clampf(position.x, -MAX_X, MAX_X)
		velocity_x = 0.0
	_head.position.x = _head_rest_x + signf(direction) # Lean into the turn.
	_set_steering(move_toward(_steering, direction, 10.0 * delta))
	var target := MAX_TURN_DEGREES * velocity_x / (absf(velocity_x) + HALF_TURN_SPEED)
	_set_turn(lerpf(_turn, target, 1.0 - exp(-TURN_RESPONSE * delta)))


## Rolls the wheels along as the road goes by.
func roll(distance: float) -> void:
	_rolled = fposmod(_rolled + distance, _wheels[0].hframes)
	for wheel: Sprite2D in _wheels:
		wheel.frame = int(_rolled)


## Slides a little in a random direction, with steering that is weaker or
## stronger than usual until the tyres dry out.
func skid() -> void:
	velocity_x += randf_range(SKID_NUDGE_MIN, SKID_NUDGE_MAX) * (1.0 if randf() < 0.5 else -1.0)
	_grip = randf_range(0.6, 1.25)
	_skid_left = SKID_SECONDS
	_tyre_sound.play()


## Back to the middle of the road, in one piece.
func reset() -> void:
	if _explosion_tween:
		_explosion_tween.kill()
	_explosion.hide()
	_debris.emitting = false
	_paint(Color.WHITE)
	for i in _wheels.size():
		_wheels[i].position = _wheel_places[i]
		_wheels[i].rotation = 0.0
	_driving = false
	_grip = 1.0
	_skid_left = 0.0
	position.x = 0.0
	_set_turn(0.0)
	_set_steering(0.0)
	_head.speed_scale = 1.0
	_head.position.x = _head_rest_x
	velocity_x = 0.0
	_drift_direction = 0.0


func start() -> void:
	reset()
	_head.speed_scale = WIND
	_driving = true


func crash() -> void:
	_driving = false
	_head.speed_scale = 1.0
	_head.position.x = _head_rest_x
	_tyre_sound.stop()
	_crash_sound.play()
	_explode()


## Makes no sense, looks great. The dog is fine, just sooty.
func _explode() -> void:
	_explosion_sound.play()
	_debris.restart()
	_explosion.frame = 0
	_explosion.show()
	_explosion_tween = create_tween().set_parallel()
	_explosion_tween.tween_property(_explosion, "frame", _explosion.hframes * _explosion.vframes - 1, EXPLOSION_SECONDS)
	_explosion_tween.tween_callback(_explosion.hide).set_delay(EXPLOSION_SECONDS)
	_explosion_tween.tween_callback(_paint.bind(SOOT)).set_delay(0.2) # Once the flames hide it.
	for wheel: Sprite2D in _wheels:
		var landing := wheel.position + wheel.position.normalized().rotated(randf_range(-0.4, 0.4)) * randf_range(28.0, 48.0)
		_explosion_tween.tween_property(wheel, "position", landing, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		_explosion_tween.tween_property(wheel, "rotation", randf_range(-9.0, 9.0), 0.8).set_ease(Tween.EASE_OUT)


func _paint(colour: Color) -> void:
	for part: CanvasItem in [_car, _arms, _head]:
		part.modulate = colour


func _set_turn(degrees: float) -> void:
	_turn = degrees
	_body.rotation_degrees = snappedf(degrees, TURN_STEP_DEGREES)
	_hitbox.rotation_degrees = clampf(degrees, -MAX_HITBOX_DEGREES, MAX_HITBOX_DEGREES)


func _set_steering(amount: float) -> void:
	_steering = amount
	_arms.frame = roundi(amount * 2.0) + 2
	for wheel in _front_wheels:
		wheel.rotation_degrees = amount * FRONT_WHEEL_DEGREES
