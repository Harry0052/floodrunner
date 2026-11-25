class_name Glyph
extends Control
## Small drawn glyphs used in menus: a paw, a wave, an animal.

var kind: String = "paw"
var data: Dictionary = {}


func _init(p_kind: String = "paw", p_size: float = 26.0, p_data: Dictionary = {}) -> void:
	kind = p_kind
	data = p_data
	custom_minimum_size = Vector2(p_size, p_size)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	match kind:
		"paw":
			ClimbArt.paw_icon(self, c + Vector2(0, -r * 0.15), r * 0.95, data.get("color", Pal.GOLD))
		"wave":
			ClimbArt.wave_icon(self, c, r * 0.9, data.get("color", Pal.AQUA))
		"animal":
			ClimbArt.animal(self, Vector2(c.x - r * 0.1, size.y - r * 0.12), str(data.get("kind", "cat")), data.get("coat", Color("F2A65A")), 0.2, 1, r / 15.0)


## Coat colour for the n-th animal of a kind (the sanctuary and result screens agree on it).
static func coat_for(kind_id: String, n: int) -> Color:
	var coats: Array = GameData.animal(kind_id).get("coats", ["F2A65A"])
	return Pal.hex(coats[n % coats.size()])
