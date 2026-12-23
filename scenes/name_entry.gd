class_name NameEntry
extends PanelContainer
## Arcade style name entry. It has its own keys, as a phone's keyboard would
## cover half the game. A real keyboard works too.

signal entered(player: String)

const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const KEY_SIZE := Vector2(22, 24)
const SmallFont := preload("res://assets/font_small.fnt")

var player := ""

@onready var _name_label: Label = $Rows/Name
@onready var _keys: GridContainer = $Rows/Keys


func _ready() -> void:
	for letter in LETTERS:
		_add_key(letter).pressed.connect(type.bind(letter))
	var delete := _add_key("Del")
	delete.add_theme_font_override("font", SmallFont)
	delete.pressed.connect(backspace)
	var done := _add_key("OK")
	done.add_theme_font_override("font", SmallFont)
	done.pressed.connect(confirm)


func open(suggestion: String) -> void:
	_set_player(suggestion)
	show()


func type(letter: String) -> void:
	if player.length() < HighScores.MAX_NAME_LENGTH:
		_set_player(player + letter)


func backspace() -> void:
	_set_player(player.left(-1))


func confirm() -> void:
	hide()
	entered.emit(player)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not is_visible_in_tree() or not key.pressed:
		return
	get_viewport().set_input_as_handled() # So that OK does not start a game too.
	var letter := String.chr(key.unicode).to_upper() if key.unicode else ""
	if key.keycode == KEY_BACKSPACE:
		backspace()
	elif key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		if not key.echo:
			confirm()
	elif letter and letter in LETTERS:
		type(letter)


func _set_player(text: String) -> void:
	player = text
	_name_label.text = player.rpad(HighScores.MAX_NAME_LENGTH, "-")


func _add_key(text: String) -> Button:
	var key := Button.new()
	key.text = text
	key.custom_minimum_size = KEY_SIZE
	key.focus_mode = Control.FOCUS_NONE
	_keys.add_child(key)
	return key
