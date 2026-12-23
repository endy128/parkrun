class_name ScoreTable
extends PanelContainer
## Lists the high scores.

const NEW_COLOUR := Color.WHITE

@onready var _rows: VBoxContainer = $Rows
@onready var _title: Label = $Rows/Title


## Pass a place to pick out that row.
func fill(entries: Array[Dictionary], newest := -1) -> void:
	for row in _rows.get_children():
		if row != _title:
			row.free()
	for place in HighScores.PLACES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		_rows.add_child(row)
		var entry: Dictionary = entries[place] if place < entries.size() else {"name": "---", "score": 0}
		var labels := [_label(str(place + 1)), _label(entry.name), _label(str(entry.score))]
		labels[1].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for label: Label in labels:
			if place == newest:
				label.add_theme_color_override("font_color", NEW_COLOUR)
			row.add_child(label)


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label
