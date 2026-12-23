extends Node
## Runs the game: scrolls the park, recycles hedges and keeps score.
##
## Distances are in "art pixels". The screen is always about ART_WIDTH of them
## wide, and taller phones simply see further up the road.

const HedgeScene := preload("res://scenes/hedge.tscn")

const ART_WIDTH := 180
const MIN_ART_HEIGHT := 320
const START_SPEED := 75.0
const SPEED_UP := 1.0 ## Added to the scroll speed every second.
const HEDGE_SPACING := 208.0
const FIRST_HEDGE_DISTANCE := 253.0
const PUDDLES_AFTER := 20 ## Hedges to pass before puddles start to appear.
const PUDDLE_CHANCE := 1.0 / 3.0 ## For each new hedge after that.
const BONE_CHANCE := 1.0 / 4.0 ## For each new hedge.
const BONE_SLOW_HEDGES := 3 ## A bone slows the game until this many have passed.
const BONE_PACE := 0.7 ## How fast the game runs meanwhile.
const PACE_CHANGE := 0.6 ## Per second, so the speed eases in and out.
const SHAKE: Array[Vector2] = [Vector2(-4, 3), Vector2(4, -4), Vector2(-3, -3), Vector2(3, 4),
		Vector2(-3, 2), Vector2(2, -3), Vector2(-2, -2), Vector2(2, 1), Vector2(-1, 1), Vector2(1, -1), Vector2.ZERO]

var playing := false
var score := 0
var scroll_speed := START_SPEED
var hedges_passed := 0

var _view_size := Vector2(ART_WIDTH, MIN_ART_HEIGHT)
var _hedges: Array[Hedge] = []
var _slow_hedges := 0 ## How many more hedges to go slowly for.
var _pace := 1.0

@onready var _world: Node2D = $World
@onready var _ground: Ground = $World/Ground
@onready var _puddle: Puddle = $World/Puddle
@onready var _bone: Bone = $World/Bone
@onready var _dog: Dog = $World/Dog
@onready var _hud: HUD = $HUD


func _ready() -> void:
	_hud.start_game.connect(new_game)
	_puddle.splashed.connect(_on_puddle_splashed)
	_bone.collected.connect(_on_bone_collected)
	get_window().size_changed.connect(_fit_to_window)
	_fit_to_window()
	_reset_park()


func _process(delta: float) -> void:
	if not playing:
		return
	if _slow_hedges == 0:
		scroll_speed += SPEED_UP * delta
	_pace = move_toward(_pace, BONE_PACE if _slow_hedges > 0 else 1.0, PACE_CHANGE * delta)
	var distance := scroll_speed * _pace * delta
	_ground.scroll(distance)
	_dog.roll(distance)
	for hedge in _hedges:
		hedge.position.y += distance
	_puddle.position.y += distance
	_bone.position.y += distance
	_recycle_hedges()


## The park is already set out, so nothing jumps when the game starts.
func new_game() -> void:
	score = 0
	hedges_passed = 0
	scroll_speed = START_SPEED
	_slow_hedges = 0
	_pace = 1.0
	_hud.update_score(score)
	_dog.start()
	playing = true


func _on_hedge_hit() -> void:
	if not playing:
		return
	playing = false
	_dog.crash()
	_shake()
	await _hud.show_game_over()
	_reset_park()
	_hud.show_menu(score)


func _on_hedge_passed() -> void:
	if not playing:
		return
	hedges_passed += 1
	_slow_hedges = maxi(_slow_hedges - 1, 0)
	score += 1
	_hud.update_score(score)


func _on_bone_collected() -> void:
	if playing and _bone.available:
		_bone.collect()
		_slow_hedges = BONE_SLOW_HEDGES
		score += Bone.POINTS
		_hud.update_score(score)


func _on_puddle_splashed() -> void:
	if playing and _puddle.visible:
		_puddle.splash(_dog.position.x)
		_dog.skid()


func _shake() -> void:
	var tween := create_tween()
	for offset in SHAKE:
		tween.tween_callback(func() -> void: _world.position = _world_rest() + offset)
		tween.tween_interval(0.04)


func _world_rest() -> Vector2:
	return Vector2(floorf(_view_size.x / 2.0), 0.0)


## Scales the art up by a whole number, so its pixels stay square, and shows
## more of the park on whatever screen is left over.
func _fit_to_window() -> void:
	var window := get_window()
	var window_size := Vector2(window.size)
	var pixel_size := maxi(1, floori(minf(window_size.x / ART_WIDTH, window_size.y / MIN_ART_HEIGHT)))
	_view_size = (window_size / pixel_size).ceil()
	if window.content_scale_size != Vector2i(_view_size):
		window.content_scale_size = Vector2i(_view_size)

	_hud.fit_to(_view_size, window_size)
	_world.position = _world_rest()
	_ground.fit_to(_view_size)
	var dog_y := floorf(_hud.controls_top() - Dog.HALF_LENGTH - 6.0)
	for hedge in _hedges: # Keep the hedges where they were relative to the dog.
		hedge.position.y += dog_y - _dog.position.y
	_puddle.position.y += dog_y - _dog.position.y
	_bone.position.y += dog_y - _dog.position.y
	_dog.position.y = dog_y
	_add_missing_hedges()


## There must be enough hedges to fill the screen however tall it is.
func _add_missing_hedges() -> void:
	var needed := ceili((_view_size.y + Hedge.HEIGHT) / HEDGE_SPACING) + 1
	while _hedges.size() < needed:
		var hedge: Hedge = HedgeScene.instantiate()
		hedge.hit.connect(_on_hedge_hit)
		hedge.passed.connect(_on_hedge_passed)
		hedge.position.y = _highest_hedge_y() - HEDGE_SPACING
		hedge.randomise_gap()
		_hedges.append(hedge)
		$World/Hedges.add_child(hedge)


## Puts everything where a new game starts from.
func _reset_park() -> void:
	_dog.reset()
	_puddle.hide()
	_bone.remove()
	for i in _hedges.size():
		_hedges[i].position.y = _dog.position.y - FIRST_HEDGE_DISTANCE - i * HEDGE_SPACING
		_hedges[i].randomise_gap()


func _recycle_hedges() -> void:
	for hedge in _hedges:
		if hedge.position.y > _view_size.y + Hedge.HEIGHT / 2.0:
			hedge.position.y = _highest_hedge_y() - HEDGE_SPACING
			hedge.randomise_gap()
			_maybe_place_puddle(hedge.position.y + HEDGE_SPACING / 2.0)
			_maybe_place_bone(hedge.position.y + HEDGE_SPACING / 2.0)


## Puddles go half way between two hedges, which leaves time to recover.
func _maybe_place_puddle(y: float) -> void:
	var in_use := _puddle.visible and _puddle.position.y < _view_size.y + Puddle.HALF_HEIGHT
	if hedges_passed >= PUDDLES_AFTER and not in_use and randf() < PUDDLE_CHANCE:
		_puddle.place(y)


## Bones can share a stretch of road with a puddle, as they lie on the grass.
func _maybe_place_bone(y: float) -> void:
	var in_use := _bone.visible and _bone.position.y < _view_size.y + Bone.HALF_HEIGHT
	if not in_use and randf() < BONE_CHANCE:
		_bone.place(y)


func _highest_hedge_y() -> float:
	var highest := _dog.position.y
	for hedge in _hedges:
		highest = minf(highest, hedge.position.y)
	return highest
