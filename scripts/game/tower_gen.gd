class_name TowerGen
extends RefCounted
## RoomChunkStack: the endless building, as a stack of authored sections.
##
## Section 0 is always the hand-built lobby; after it the three pooled
## sections follow in a seeded order (never the same one twice running),
## each possibly mirrored. Every section starts and ends on a centred
## platform, so any two stack into a climbable whole (tests prove it).
## Coordinates: x across the building (0-390), y grows downwards, so the
## base of section i is at y = -i * chunk_height.

var seed_value: int

var _t: Dictionary
var _data: Dictionary
var _chunks: Array[Dictionary] = []
var _first: int = 0
var _fixed: Array = []
var _picks: Dictionary = {}


func _init(p_seed: int, tuning: Dictionary, data: Dictionary) -> void:
	seed_value = p_seed
	_t = tuning
	_data = data


## A hand-built tower for unit tests: `sections` are dictionaries in the
## chunks.json format, stacked in order; above them the tower is empty.
static func synthetic(tuning: Dictionary, sections: Array) -> TowerGen:
	var g := TowerGen.new(0, tuning, {})
	g._fixed = sections
	return g


func rnd(index: int, salt: int) -> float:
	var h: int = ((seed_value & 0x3FFFFFFF) * 374761393 + index * 668265263 + salt * 1013904223) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / 16777216.0


## [section id, mirrored] for section `i`.
func section_for(i: int) -> Array:
	if i <= 0:
		return [str(_data["start"]), false]
	var pool: Array = _data["pool"]
	return [str(pool[_pick(i)]), rnd(i, 3) < 0.5]


func _pick(i: int) -> int:
	if not _picks.has(i):
		var pool: Array = _data["pool"]
		var from := i
		while from > 1 and not _picks.has(from - 1):
			from -= 1
		for j in range(from, i + 1):
			var pick := int(rnd(j, 1) * pool.size()) % pool.size()
			if j > 1 and pool.size() > 1 and pick == int(_picks[j - 1]):
				pick = (pick + 1 + int(rnd(j, 2) * float(pool.size() - 1))) % pool.size()
				if pick == int(_picks[j - 1]):
					pick = (pick + 1) % pool.size()
			_picks[j] = pick
	return int(_picks[i])


func first_index() -> int:
	return _first


func window_size() -> int:
	return _chunks.size()


func chunk(i: int) -> Dictionary:
	assert(i >= _first, "section %d was already pruned" % i)
	while _first + _chunks.size() <= i:
		_chunks.append(_generate(_first + _chunks.size()))
	return _chunks[i - _first]


## Index of the section whose height range contains world y.
func index_at(y: float) -> int:
	return maxi(0, int(floor(-y / float(_t["chunk_height"]))))


func prune(keep_from: int) -> void:
	while _first < keep_from and _chunks.size() > 2:
		_chunks.pop_front()
		_first += 1


## Sections with index in [from_i, to_i] (never below the first one kept).
func window(from_i: int, to_i: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for j in range(maxi(_first, from_i), to_i + 1):
		out.append(chunk(j))
	return out


func _generate(i: int) -> Dictionary:
	if not _fixed.is_empty():
		var empty := {"platforms": [], "route": [], "animals": [], "hazards": []}
		return build_chunk(_t, _fixed[i] if i < _fixed.size() else empty, i, false, "fixed_%d" % i)
	var pick := section_for(i)
	return build_chunk(_t, _data["sections"][pick[0]], i, bool(pick[1]), str(pick[0]))


## Turns one authored section into world-space geometry.
static func build_chunk(t: Dictionary, section: Dictionary, index: int, mirrored: bool, id: String) -> Dictionary:
	var width := float(t["world_width"])
	var height := float(t["chunk_height"])
	var base_y := -float(index) * height
	var platforms: Array[Dictionary] = []
	var by_id := {}
	for raw in section.get("platforms", []):
		var span: Array = raw["span"]
		var x0 := float(span[0])
		var x1 := float(span[1])
		if mirrored:
			var old0 := x0
			x0 = width - x1
			x1 = width - old0
		var move: Dictionary = raw.get("move", {})
		var p := {
			"uid": "%d:%s" % [index, str(raw["id"])], "id": str(raw["id"]), "kind": str(raw.get("kind", "ledge")), "chunk": index, "slot": platforms.size(),
			"x0": x0, "x1": x1, "y": base_y - float(raw["h"]),
			"amp": float(move.get("amp", 0.0)) * (-1.0 if mirrored else 1.0), "period": float(move.get("period", 1.0)),
		}
		by_id[p["id"]] = platforms.size()
		platforms.append(p)
	var route: Array[int] = []
	for step_id in section.get("route", []):
		route.append(int(by_id[str(step_id)]))
	var animals: Array[Dictionary] = []
	for raw in section.get("animals", []):
		var on := int(by_id[str(raw["on"])])
		var ax := float(raw["x"])
		animals.append({"uid": "%d:%d" % [index, animals.size()], "kind": str(raw["kind"]), "on": on,
			"pos": Vector2(width - ax if mirrored else ax, float(platforms[on]["y"]))})
	var hazards: Array[Dictionary] = []
	for raw in section.get("hazards", []):
		var on2 := int(by_id[str(raw["on"])])
		var hs: Array = raw["span"]
		var h0 := float(hs[0])
		var h1 := float(hs[1])
		if mirrored:
			var keep := h0
			h0 = width - h1
			h1 = width - keep
		hazards.append({"on": on2, "x0": h0, "x1": h1, "y": float(platforms[on2]["y"])})
	return {"i": index, "id": id, "mirrored": mirrored, "base_y": base_y, "top_y": base_y - height,
		"platforms": platforms, "route": route, "animals": animals, "hazards": hazards}


## How far a sliding platform is from its rest position at `time`.
static func offset(p: Dictionary, time: float) -> float:
	if float(p["amp"]) == 0.0:
		return 0.0
	return float(p["amp"]) * sin(TAU * time / float(p["period"]))


## [left edge, right edge] of a platform at `time`.
static func span(p: Dictionary, time: float) -> Vector2:
	var off := offset(p, time)
	return Vector2(float(p["x0"]) + off, float(p["x1"]) + off)
