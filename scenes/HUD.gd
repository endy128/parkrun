class_name HUD
extends CanvasLayer
## Score, messages, help and the on-screen steering buttons.

signal start_game

const TOUCH_BUTTON_SIZE := 56.0
const TOUCH_MARGIN := 8.0
const FADE_SECONDS := 0.2

var high_scores := HighScores.new()

var _final_score := 0

@onready var _fade: ColorRect = $Fade
@onready var _safe_area: Control = $SafeArea
@onready var _score_label: Label = $SafeArea/ScoreLabel
@onready var _message: Label = $SafeArea/Message
@onready var _start_button: Button = $SafeArea/StartButton
@onready var _help_button: TextureButton = $SafeArea/HelpButton
@onready var _help_panel: Control = $SafeArea/HelpPanel
@onready var _scores_button: TextureButton = $SafeArea/ScoresButton
@onready var _score_table: ScoreTable = $SafeArea/ScoreTable
@onready var _name_entry: NameEntry = $SafeArea/NameEntry
@onready var _touch_left: TouchScreenButton = $TouchLeft
@onready var _touch_right: TouchScreenButton = $TouchRight


func _ready() -> void:
	_start_button.pressed.connect(_start)
	_name_entry.entered.connect(_save_score)
	_score_table.fill(high_scores.entries)
	var panels := ButtonGroup.new() # Opening one panel closes the other.
	panels.allow_unpress = true
	for button: BaseButton in [_help_button, _scores_button]:
		button.button_group = panels
		button.toggled.connect(func(_on: bool) -> void: _update_panels())


func _unhandled_key_input(event: InputEvent) -> void:
	# Ignore repeats, or holding an arrow key would skip the game over screen.
	if event.is_pressed() and not event.is_echo() and _start_button.is_visible_in_tree():
		_start()


func update_score(score: int) -> void:
	_score_label.text = "Score: %d" % score


## Finishes with the park blacked out, ready to be set out again.
func show_game_over() -> void:
	_message.text = "Game Over"
	_message.show()
	await get_tree().create_timer(1.0).timeout
	_message.text = "Don't hit the hedges!"
	await get_tree().create_timer(1.0).timeout
	await create_tween().tween_property(_fade, "color:a", 1.0, FADE_SECONDS).finished


func show_menu(final_score: int) -> void:
	create_tween().tween_property(_fade, "color:a", 0.0, FADE_SECONDS)
	if high_scores.qualifies(final_score):
		_final_score = final_score
		_message.hide()
		_name_entry.open(high_scores.last_name)
	else:
		_show_buttons()


func _save_score(player: String) -> void:
	var place := high_scores.add(player, _final_score)
	_score_table.fill(high_scores.entries, place)
	_show_buttons()
	_scores_button.button_pressed = true


func _show_buttons() -> void:
	_help_button.show()
	_scores_button.show()
	_update_panels()


## Keeps everything clear of notches, rounded corners and the home bar.
func fit_to(view_size: Vector2, window_size: Vector2) -> void:
	var insets := _safe_insets(window_size) * (view_size.x / window_size.x)
	_safe_area.offset_left = ceilf(insets.x)
	_safe_area.offset_top = ceilf(insets.y)
	_safe_area.offset_right = -ceilf(insets.z)
	_safe_area.offset_bottom = -ceilf(insets.w)

	var top := view_size.y + _safe_area.offset_bottom - TOUCH_MARGIN - TOUCH_BUTTON_SIZE
	_touch_left.position = Vector2(_safe_area.offset_left + TOUCH_MARGIN, top)
	_touch_right.position = Vector2(
			view_size.x + _safe_area.offset_right - TOUCH_MARGIN - TOUCH_BUTTON_SIZE, top)


## Height at which the steering buttons begin; the car stays above this.
func controls_top() -> float:
	return _touch_left.position.y


## Left, top, right and bottom insets in screen pixels.
func _safe_insets(window_size: Vector2) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if not safe.has_area():
		return Vector4.ZERO
	return Vector4(safe.position.x, safe.position.y,
			window_size.x - safe.end.x, window_size.y - safe.end.y).max(Vector4.ZERO)


func _start() -> void:
	_help_button.button_pressed = false
	_scores_button.button_pressed = false
	_start_button.hide()
	_help_button.hide()
	_scores_button.hide()
	_message.hide()
	start_game.emit()


func _update_panels() -> void:
	var help := _help_button.button_pressed
	var scores := _scores_button.button_pressed
	_help_panel.visible = help
	_score_table.visible = scores
	_score_label.visible = not help
	_message.visible = not help and not scores
	_start_button.visible = not help
