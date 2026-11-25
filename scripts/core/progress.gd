class_name Progress
extends RefCounted
## Persistent progression rules: the sanctuary (every animal ever rescued),
## milestone unlocks, bests and the resumable session. Pure functions on the
## save Dictionary. A run's animals reach the sanctuary exactly once, whether
## the run ended in a game over, was abandoned, or the app was closed.

const SAVE_VERSION := 1

const DEFAULTS := {
	"settings": {"jump_assist": true},
	"sanctuary": {"cat": 0, "dog": 0},
	"total_runs": 0,
	"best_height": 0,
	"best_score": 0,
	"best_rescues": 0,
	"equipped": {"room": "room_den", "mood": "mood_idle", "district": "district_brick", "outfit": "outfit_slicker"},
	"unlocked_content_ids": ["room_den", "mood_idle", "district_brick", "outfit_slicker"],
	"next_run_id": 1,
	"last_banked_run_id": 0,
	"session": {"active": false, "run_id": 0, "seed": 1, "district": "district_brick", "chunk": 0, "height": 0, "carried": [], "rescued_here": []},
}
const FREE_IDS: PackedStringArray = ["room_den", "mood_idle", "district_brick", "outfit_slicker"]
const SLOT_LISTS := {"room": "rooms", "mood": "moods", "district": "districts", "outfit": "outfits"}


static func sanitize(d: Dictionary) -> void:
	for key in ["total_runs", "best_height", "best_score", "best_rescues", "last_banked_run_id"]:
		d[key] = maxi(0, int(d[key]))
	d["next_run_id"] = maxi(int(d["last_banked_run_id"]) + 1, int(d["next_run_id"]))
	var home: Dictionary = d["sanctuary"]
	for key in home.keys():
		if GameData.animal(str(key)).is_empty() or typeof(home[key]) not in [TYPE_INT, TYPE_FLOAT]:
			home.erase(key)
		else:
			home[key] = maxi(0, int(home[key]))
	for a in GameData.catalog.get("animals", []):
		if not home.has(str(a["id"])):
			home[str(a["id"])] = 0
	var unlocked: Array = d["unlocked_content_ids"]
	for id in FREE_IDS:
		if not unlocked.has(id):
			unlocked.append(id)
	grant_due_unlocks(d)  # a save can never hold fewer unlocks than its sanctuary has earned
	var equipped: Dictionary = d["equipped"]
	for slot in SLOT_LISTS:
		var id := str(equipped.get(slot, ""))
		if find_item(id).is_empty() or not unlocked.has(id) or slot_of(id) != slot:
			equipped[slot] = str((DEFAULTS["equipped"] as Dictionary)[slot])
	var session: Dictionary = d["session"]
	for key in ["run_id", "chunk", "height"]:
		session[key] = maxi(0, int(session[key]))
	session["carried"] = _clean_kinds(session["carried"])
	var here: Array = []
	if typeof(session["rescued_here"]) == TYPE_ARRAY:
		for uid in session["rescued_here"]:
			if typeof(uid) == TYPE_STRING and not here.has(uid):
				here.append(uid)
	session["rescued_here"] = here
	if find_item(str(session["district"])).is_empty():
		session["district"] = "district_brick"
	if bool(session["active"]) and int(session["run_id"]) <= int(d["last_banked_run_id"]):
		session["active"] = false


static func _clean_kinds(value: Variant) -> Array:
	var out: Array = []
	if typeof(value) == TYPE_ARRAY:
		for kind in value:
			if typeof(kind) == TYPE_STRING and not GameData.animal(kind).is_empty():
				out.append(kind)
	return out


# ---- catalog ---------------------------------------------------------------
static func find_item(id: String) -> Dictionary:
	GameData.ensure_loaded()
	for list_name in SLOT_LISTS.values():
		for item in GameData.catalog.get(list_name, []):
			if str(item["id"]) == id:
				return item
	return {}


static func slot_of(id: String) -> String:
	GameData.ensure_loaded()
	for slot in SLOT_LISTS:
		for item in GameData.catalog.get(SLOT_LISTS[slot], []):
			if str(item["id"]) == id:
				return slot
	return ""


static func items_in(slot: String) -> Array:
	GameData.ensure_loaded()
	return GameData.catalog.get(str(SLOT_LISTS.get(slot, "")), [])


static func owns(d: Dictionary, id: String) -> bool:
	return (d["unlocked_content_ids"] as Array).has(id)


static func equipped_item(d: Dictionary, slot: String) -> Dictionary:
	return find_item(str((d["equipped"] as Dictionary)[slot]))


static func equip(d: Dictionary, id: String) -> bool:
	var slot := slot_of(id)
	if slot.is_empty() or not owns(d, id):
		return false
	(d["equipped"] as Dictionary)[slot] = id
	return true


# ---- sanctuary ---------------------------------------------------------------
static func total_rescued(d: Dictionary) -> int:
	var n := 0
	for key in d["sanctuary"]:
		n += int(d["sanctuary"][key])
	return n


## Unlocks everything the sanctuary has earned. Returns the items newly unlocked.
static func grant_due_unlocks(d: Dictionary) -> Array:
	var total := total_rescued(d)
	var unlocked: Array = d["unlocked_content_ids"]
	var fresh: Array = []
	for slot in SLOT_LISTS:
		for item in items_in(slot):
			if int(item["need"]) <= total and not unlocked.has(str(item["id"])):
				unlocked.append(str(item["id"]))
				fresh.append(item)
	return fresh


## The locked item that needs the fewest further rescues ({} if everything is open).
static func next_unlock(d: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for slot in SLOT_LISTS:
		for item in items_in(slot):
			if not owns(d, str(item["id"])) and (best.is_empty() or int(item["need"]) < int(best["need"])):
				best = item
	return best


# ---- runs --------------------------------------------------------------------
static func seed_for_run(run_id: int) -> int:
	GameData.ensure_loaded()
	return 1 + ((run_id * 7 + 3) % int(GameData.tuning["seed_pool"]))


static func begin_run(d: Dictionary) -> int:
	var run_id := int(d["next_run_id"])
	d["next_run_id"] = run_id + 1
	d["session"] = {"active": true, "run_id": run_id, "seed": seed_for_run(run_id), "district": str((d["equipped"] as Dictionary)["district"]),
		"chunk": 0, "height": 0, "carried": [], "rescued_here": []}
	return run_id


## Records progress inside the run: called on every rescue and every new section,
## so animals already in the climber's arms survive the app being closed.
static func checkpoint(d: Dictionary, run_id: int, cp: Dictionary) -> void:
	var session: Dictionary = d["session"]
	if not bool(session["active"]) or int(session["run_id"]) != run_id:
		return
	session["chunk"] = int(cp.get("chunk", session["chunk"]))
	session["height"] = int(cp.get("height", session["height"]))
	session["carried"] = (cp.get("carried", []) as Array).duplicate()
	session["rescued_here"] = (cp.get("rescued_here", []) as Array).duplicate()


static func has_resumable_session(d: Dictionary) -> bool:
	var session: Dictionary = d["session"]
	return bool(session["active"]) and int(session["run_id"]) > int(d["last_banked_run_id"]) and int(session["chunk"]) > 0


## Ends a run exactly once: its animals move into the sanctuary, bests update,
## and any milestone they reach is unlocked.
## summary = {run_id, score, height, carried: [kinds]}
static func bank_run(d: Dictionary, summary: Dictionary) -> Dictionary:
	var run_id := int(summary.get("run_id", 0))
	if run_id <= int(d["last_banked_run_id"]):
		return {"banked": false, "animals": 0, "unlocked": [], "new_best": false}
	d["last_banked_run_id"] = run_id
	var carried := _clean_kinds(summary.get("carried", []))
	var home: Dictionary = d["sanctuary"]
	for kind in carried:
		home[kind] = int(home.get(kind, 0)) + 1
	d["total_runs"] = int(d["total_runs"]) + 1
	var score := maxi(0, int(summary.get("score", 0)))
	var new_best := score > int(d["best_score"])
	d["best_score"] = maxi(int(d["best_score"]), score)
	d["best_height"] = maxi(int(d["best_height"]), maxi(0, int(summary.get("height", 0))))
	d["best_rescues"] = maxi(int(d["best_rescues"]), carried.size())
	var session: Dictionary = d["session"]
	if int(session["run_id"]) == run_id:
		session["active"] = false
	return {"banked": true, "animals": carried.size(), "unlocked": grant_due_unlocks(d), "new_best": new_best}


## Banks a run that never reached its result screen (app closed, or a new run started).
static func bank_interrupted(d: Dictionary) -> Dictionary:
	var session: Dictionary = d["session"]
	if not bool(session["active"]):
		return {"banked": false, "animals": 0, "unlocked": [], "new_best": false}
	var height := int(session["height"])
	var carried: Array = session["carried"]
	return bank_run(d, {"run_id": int(session["run_id"]), "height": height, "carried": carried,
		"score": height * int(GameData.tuning["score_per_meter"]) + carried.size() * int(GameData.tuning["score_per_rescue"])})
