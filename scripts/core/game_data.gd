class_name GameData
extends RefCounted
## Loads the authored JSON content (tuning, building sections, unlock catalog).

static var tuning: Dictionary = {}
static var chunks: Dictionary = {}
static var catalog: Dictionary = {}


static func load_all() -> void:
	tuning = read_json("res://data/tuning.json")
	chunks = read_json("res://data/chunks.json")
	catalog = read_json("res://data/catalog.json")


static func ensure_loaded() -> void:
	if tuning.is_empty():
		load_all()


static func read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: %s is missing or not a JSON object" % path)
		return {}
	return parsed


static func animal(id: String) -> Dictionary:
	ensure_loaded()
	for a in catalog.get("animals", []):
		if str(a["id"]) == id:
			return a
	return {}


## A fresh building for one run.
static func make_tower(seed_value: int) -> TowerGen:
	ensure_loaded()
	return TowerGen.new(seed_value, tuning, chunks)
