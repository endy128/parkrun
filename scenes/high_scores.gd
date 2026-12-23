class_name HighScores
extends RefCounted
## The best scores, kept in a file on this device.

const PLACES := 5
const MAX_NAME_LENGTH := 8
const NOBODY := "DOG" ## For anyone who leaves their name blank.

static var path := "user://high_scores.cfg"

var entries: Array[Dictionary] = [] ## Each has a name and a score, best first.
var last_name := "" ## Saves typing it again next time.


func _init() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return # Nobody has a high score yet.
	last_name = _tidy(str(file.get_value("scores", "last_name", "")))
	var saved: Variant = file.get_value("scores", "entries", [])
	if saved is Array:
		for entry: Variant in saved:
			if entry is Dictionary and entry.get("name") is String and entry.get("score") is int:
				_insert(_tidy(entry.name), entry.score)


func qualifies(score: int) -> bool:
	return score > 0 and (entries.size() < PLACES or score > entries[-1].score)


## Saves a score and returns its place in the table, counting from 0.
func add(player: String, score: int) -> int:
	last_name = _tidy(player)
	var place := _insert(last_name if last_name else NOBODY, score)
	var file := ConfigFile.new()
	file.set_value("scores", "entries", entries)
	file.set_value("scores", "last_name", last_name)
	var error := file.save(path)
	if error != OK:
		push_warning("Could not save the high scores: " + error_string(error))
	return place


## Whoever got a score first stays ahead of anyone who equals it.
func _insert(player: String, score: int) -> int:
	var place := 0
	while place < entries.size() and entries[place].score >= score:
		place += 1
	entries.insert(place, {"name": player, "score": score})
	if entries.size() > PLACES:
		entries.resize(PLACES)
	return place


func _tidy(player: String) -> String:
	return player.strip_edges().to_upper().left(MAX_NAME_LENGTH)
