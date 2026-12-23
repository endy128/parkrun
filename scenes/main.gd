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
const PUDDLE_CHANCE := 1.0 / 7.0 ## For each new hedge after that.

var playing := false
var score := 0
var scroll_speed := START_SPEED

var _view_size := Vector2(ART_WIDTH, MIN_ART_HEIGHT)
var _hedges: Array[Hedge] = []

@onready var _world: Node2D = $World
@onready var _ground: Ground = $World/Ground
@onready var _puddle: Puddle = $World/Puddle
@onready var _dog: Dog = $World/Dog
@onready var _hud: HUD = $HUD


func _ready() -> void:
	_hud.start_game.connect(new_game)
	_puddle.splashed.connect(_on_puddle_splashed)
	get_window().size_changed.connect(_fit_to_window)
	_fit_to_window()
	_place_hedges()


func _process(delta: float) -> void:
	if not playing:
		return
	scroll_speed += SPEED_UP * delta
	var distance := scroll_speed * delta
	_ground.scroll(distance)
	_dog.roll(distance)
	for hedge in _hedges:
		hedge.position.y += distance
	_puddle.position.y += distance
	_recycle_hedges()


func new_game() -> void:
	score = 0
	scroll_speed = START_SPEED
	_hud.update_score(score)
	_place_hedges()
	_dog.start()
	playing = true


func _on_hedge_hit() -> void:
	if not playing:
		return
	playing = false
	_dog.crash()
	_hud.show_game_over()


func _on_hedge_passed() -> void:
	if not playing:
		return
	score += 1
	_hud.update_score(score)


func _on_puddle_splashed() -> void:
	if playing and _puddle.visible:
		_puddle.splash(_dog.position.x)
		_dog.skid()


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
	_world.position.x = floorf(_view_size.x / 2.0)
	_ground.fit_to(_view_size)
	var dog_y := floorf(_hud.controls_top() - Dog.HALF_LENGTH - 6.0)
	for hedge in _hedges: # Keep the hedges where they were relative to the dog.
		hedge.position.y += dog_y - _dog.position.y
	_puddle.position.y += dog_y - _dog.position.y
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


func _place_hedges() -> void:
	_puddle.hide()
	for i in _hedges.size():
		_hedges[i].position.y = _dog.position.y - FIRST_HEDGE_DISTANCE - i * HEDGE_SPACING
		_hedges[i].randomise_gap()


func _recycle_hedges() -> void:
	for hedge in _hedges:
		if hedge.position.y > _view_size.y + Hedge.HEIGHT / 2.0:
			hedge.position.y = _highest_hedge_y() - HEDGE_SPACING
			hedge.randomise_gap()
			_maybe_place_puddle(hedge.position.y + HEDGE_SPACING / 2.0)


## Puddles go half way between two hedges, which leaves time to recover.
func _maybe_place_puddle(y: float) -> void:
	var in_use := _puddle.visible and _puddle.position.y < _view_size.y + Puddle.HALF_HEIGHT
	if score >= PUDDLES_AFTER and not in_use and randf() < PUDDLE_CHANCE:
		_puddle.place(y)


func _highest_hedge_y() -> float:
	var highest := _dog.position.y
	for hedge in _hedges:
		highest = minf(highest, hedge.position.y)
	return highest
