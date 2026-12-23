class_name Ground
extends Node2D
## Endless park, made by sliding two tiling textures instead of moving sprites.

const MARGIN := 4.0 ## Extra around the edges, for when the screen shakes.

@onready var _grass: Sprite2D = $Grass
@onready var _path: Sprite2D = $Path
@onready var _tile := _grass.texture.get_size()


func fit_to(view_size: Vector2) -> void:
	# Start part way into the tile so that its middle lines up with the path.
	_grass.region_rect.position.x = floorf((_tile.x - view_size.x) / 2.0) - MARGIN
	_grass.region_rect.size = view_size + Vector2(MARGIN, MARGIN) * 2.0
	_grass.position = Vector2(-floorf(view_size.x / 2.0) - MARGIN, -MARGIN)
	_path.region_rect.size.y = view_size.y + MARGIN * 2.0
	_path.position.y = -MARGIN


func scroll(distance: float) -> void:
	var y := fposmod(_grass.region_rect.position.y - distance, _tile.y)
	_grass.region_rect.position.y = y
	_path.region_rect.position.y = y
