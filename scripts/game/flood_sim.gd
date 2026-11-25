class_name FloodSim
extends RefCounted
## One Floodrunner run as a deterministic fixed-step simulation (no nodes).
##
## Blueprint subsystems as plain methods:
##   PlayerPlatformMotor -> _run / _jump / _fall (one-way ledges, coyote time, jump buffer)
##   RisingWater         -> _rise_water / _check_water (1.5 s under water ends the run)
##   RescueAnimal        -> _check_animals (each animal exactly once)
##   HeightScore         -> _track_height
## The camera lives in the view; nothing here knows about the screen.

const DT := 1.0 / 60.0
const MAX_EVENTS := 128

var t: Dictionary
var tower: TowerGen

var pos: Vector2 = Vector2.ZERO      ## feet, centre
var vel: Vector2 = Vector2.ZERO
var on_ground: bool = false
var ground: Dictionary = {}          ## the platform stood on
var facing: int = 1
var move: float = 0.0                ## -1 .. 1
var jump_held: bool = false
var assist: bool = true              ## jump assist: longer buffer and coyote time

var water_y: float = 0.0
var water_scale: float = 1.0         ## < 1 while learning
var in_water: bool = false
var submerged: float = 0.0           ## seconds the waist has been under water
var dead: bool = false
var death_reason: String = ""
var game_overs: int = 0
var time: float = 0.0
var tick: int = 0

var start_y: float = 0.0
var top_y: float = 0.0               ## highest place stood on (smallest y)
var height_m: int = 0
var score: int = 0
var max_chunk: int = 0
var jumps: int = 0
var carried: Array[String] = []      ## kinds rescued this run, in order
var rescued: Dictionary = {}         ## animal uid -> true
var missed: Dictionary = {}          ## animal uid -> true (the water got there first)
var safe: Dictionary = {}            ## last route platform stood on (practice respawn)
var events: Array[Dictionary] = []
var pruning: bool = true

var _buffer: float = 0.0
var _coyote: float = 0.0
var _hw: float
var _height: float


func _init(tuning: Dictionary, p_tower: TowerGen, start_chunk: int = 0) -> void:
	t = tuning
	tower = p_tower
	_hw = float(t["player_half_width"])
	_height = float(t["player_height"])
	place_in(start_chunk)
	start_y = 0.0
	max_chunk = start_chunk
	top_y = pos.y
	_track_height()


## Stands the climber on the first platform of section `index` with the water well below.
func place_in(index: int) -> void:
	var c := tower.chunk(index)
	var platforms: Array = c["platforms"]
	if platforms.is_empty():
		pos = Vector2(float(t["world_width"]) * 0.5, float(c["base_y"]))
		on_ground = false
		ground = {}
	else:
		var p: Dictionary = platforms[int(c["route"][0])] if not (c["route"] as Array).is_empty() else platforms[0]
		var s := TowerGen.span(p, time)
		pos = Vector2((s.x + s.y) * 0.5, float(p["y"]))
		on_ground = true
		ground = p
		safe = p
	vel = Vector2.ZERO
	move = 0.0
	jump_held = false
	_buffer = 0.0
	_coyote = 0.0
	water_y = pos.y + float(t["water_start_below"])
	in_water = false
	submerged = 0.0


func coyote_seconds() -> float:
	return float(t["assist_coyote_seconds"]) if assist else float(t["coyote_seconds"])


func buffer_seconds() -> float:
	return float(t["assist_jump_buffer_seconds"]) if assist else float(t["jump_buffer_seconds"])


func water_speed() -> float:
	if time < float(t["water_grace_seconds"]):
		return 0.0
	if water_y - pos.y > float(t["water_catchup_distance"]):
		return float(t["water_catchup_speed"])
	return minf(float(t["water_speed_max"]), float(t["water_speed_start"]) + float(t["water_speed_per_chunk"]) * float(max_chunk)) * water_scale


## Distance from the climber's feet down to the water surface (negative when wading).
func water_gap() -> float:
	return water_y - pos.y


func rescues() -> int:
	return carried.size()


func _near() -> Array[Dictionary]:
	var i := tower.index_at(pos.y)
	return tower.window(i - 1, i + 1)


# ---- input ------------------------------------------------------------------------
func set_move(dir: float) -> void:
	move = clampf(dir, -1.0, 1.0)


func press_jump() -> void:
	jump_held = true
	_buffer = buffer_seconds()


func release_jump() -> void:
	if jump_held and vel.y < 0.0 and not on_ground:
		vel.y *= float(t["jump_cut"])  # letting go early makes a smaller hop
	jump_held = false


# ---- stepping -----------------------------------------------------------------------
func step(dt: float = DT) -> void:
	if dead:
		return
	time += dt
	tick += 1
	_rise_water(dt)
	_run(dt)
	_jump()
	_fall(dt)
	_buffer = maxf(0.0, _buffer - dt)
	_coyote = maxf(0.0, _coyote - dt)
	_check_water(dt)
	if dead:
		return
	_check_hazards()
	if dead:
		return
	_check_animals()
	_track_height()


func _rise_water(dt: float) -> void:
	water_y -= water_speed() * dt


func _run(dt: float) -> void:
	var wade := float(t["water_move_scale"]) if in_water else 1.0
	var want := move * float(t["run_speed"]) * wade
	var accel := (float(t["ground_accel"]) if on_ground else float(t["air_accel"])) * dt
	vel.x = move_toward(vel.x, want, accel)
	if absf(move) > 0.05:
		facing = 1 if move > 0.0 else -1
	var carry := 0.0
	if on_ground and not ground.is_empty():  # ride a sliding platform
		carry = TowerGen.offset(ground, time) - TowerGen.offset(ground, time - dt)
	pos.x += vel.x * dt + carry
	var lo := float(t["wall_left"]) + _hw
	var hi := float(t["wall_right"]) - _hw
	if pos.x < lo:
		pos.x = lo
		vel.x = maxf(vel.x, 0.0)
	elif pos.x > hi:
		pos.x = hi
		vel.x = minf(vel.x, 0.0)


## PlayerPlatformMotor: a buffered press jumps as soon as there is ground (or coyote time) to jump from.
func _jump() -> void:
	if _buffer <= 0.0 or not (on_ground or _coyote > 0.0):
		return
	vel.y = -float(t["jump_speed"]) * (float(t["water_jump_scale"]) if in_water else 1.0)
	if not jump_held:
		vel.y *= float(t["jump_cut"])  # the press was a quick tap that already ended
	var coyote := not on_ground
	on_ground = false
	ground = {}
	_buffer = 0.0
	_coyote = 0.0
	jumps += 1
	_emit("jump", {"coyote": coyote})


func _fall(dt: float) -> void:
	if on_ground:
		var s := TowerGen.span(ground, time)
		var grace := float(t["ledge_grace"])
		if pos.x < s.x - grace or pos.x > s.y + grace:
			on_ground = false  # walked off the end: coyote time starts
			ground = {}
			_coyote = coyote_seconds()
		else:
			pos.y = float(ground["y"])
			vel.y = 0.0
			return
	var before := pos.y
	vel.y = minf(vel.y + float(t["gravity"]) * dt, float(t["max_fall_speed"]))
	pos.y += vel.y * dt
	if vel.y < 0.0:
		return  # rising: ledges are one-way, you pass up through them
	var best: Dictionary = {}
	var grace2 := float(t["ledge_grace"])
	for c in _near():
		for p in c["platforms"]:
			var py := float(p["y"])
			if py >= before - 0.01 and py <= pos.y and (best.is_empty() or py < float(best["y"])):
				var s2 := TowerGen.span(p, time)
				if pos.x >= s2.x - grace2 and pos.x <= s2.y + grace2:
					best = p
	if best.is_empty():
		return
	var speed := vel.y
	pos.y = float(best["y"])
	vel.y = 0.0
	on_ground = true
	ground = best
	_coyote = 0.0
	_emit("land", {"speed": speed, "platform": str(best["uid"])})
	var chunk_i := int(best["chunk"])
	if (tower.chunk(chunk_i)["route"] as Array).has(int(best["slot"])):
		safe = best
	if chunk_i > max_chunk:
		max_chunk = chunk_i
		_emit("section", {"index": chunk_i})
		if pruning:
			tower.prune(mini(chunk_i - 1, tower.index_at(water_y) - 1))


## RisingWater: 1.5 s with the waist under water ends the run.
func _check_water(dt: float) -> void:
	var under := pos.y - float(t["water_waist"]) > water_y
	if under and not in_water:
		_emit("splash")
	elif not under and in_water:
		_emit("surface")
	in_water = under
	if under:
		submerged += dt
		if submerged >= float(t["drown_seconds"]):
			_die("water")
	else:
		submerged = 0.0
	# animals the water reaches before the climber does float away on a crate (missed, not harmed)
	for c in _near():
		for a in c["animals"]:
			var uid := str(a["uid"])
			if not rescued.has(uid) and not missed.has(uid) and (a["pos"] as Vector2).y - float(t["animal_height"]) * 0.5 > water_y:
				missed[uid] = true
				_emit("missed", {"kind": str(a["kind"]), "at": a["pos"], "uid": uid})


## A live wire lies on top of its ledge: it is lethal to stand on, walk into or
## land on. Jumping up through the ledge from below is safe (the wire is on
## the upper side), but you must not come down on it.
func _check_hazards() -> void:
	if vel.y < 0.0:
		return
	var inset := float(t["hazard_inset"])
	for c in _near():
		for h in c["hazards"]:
			var hy := float(h["y"])
			if pos.x + _hw > float(h["x0"]) + inset and pos.x - _hw < float(h["x1"]) - inset and pos.y > hy - float(t["hazard_height"]) and pos.y <= hy + 1.0:
				_die("wire")
				return


## RescueAnimal: touching an animal rescues it, exactly once.
func _check_animals() -> void:
	var reach := float(t["animal_half_width"]) + _hw
	for c in _near():
		for a in c["animals"]:
			var uid := str(a["uid"])
			if rescued.has(uid) or missed.has(uid):
				continue
			var at: Vector2 = a["pos"]
			if absf(at.x - pos.x) <= reach and pos.y > at.y - float(t["animal_height"]) - 6.0 and pos.y - _height < at.y + 2.0:
				rescued[uid] = true
				carried.append(str(a["kind"]))
				_emit("rescue", {"kind": str(a["kind"]), "at": at, "uid": uid, "count": carried.size()})


## HeightScore: height counts where the climber has actually stood.
func _track_height() -> void:
	if on_ground and pos.y < top_y:
		top_y = pos.y
	height_m = int((start_y - top_y) / float(t["px_per_meter"]))
	score = height_m * int(t["score_per_meter"]) + carried.size() * int(t["score_per_rescue"])


func _die(reason: String) -> void:
	if dead:
		return
	dead = true
	game_overs += 1
	death_reason = reason
	_emit("die", {"reason": reason})


## Practice only: back onto the last safe platform, with the water pushed back down.
func revive() -> void:
	dead = false
	death_reason = ""
	submerged = 0.0
	in_water = false
	vel = Vector2.ZERO
	move = 0.0
	jump_held = false
	_buffer = 0.0
	_coyote = 0.0
	if safe.is_empty():
		place_in(tower.index_at(pos.y))
		return
	var s := TowerGen.span(safe, time)
	pos = Vector2((s.x + s.y) * 0.5, float(safe["y"]))
	on_ground = true
	ground = safe
	water_y = maxf(water_y, pos.y + float(t["water_start_below"]) * 0.8)


func _emit(type: String, extra: Dictionary = {}) -> void:
	var e := {"type": type, "pos": pos, "tick": tick}
	for k in extra:
		e[k] = extra[k]
	events.append(e)
	if events.size() > MAX_EVENTS:
		events.remove_at(0)


# ---- checkpoints (resume after the app was closed) ---------------------------------------
func checkpoint() -> Dictionary:
	var here: Array = []
	for uid in rescued:
		if int(str(uid).get_slice(":", 0)) >= max_chunk:
			here.append(str(uid))
	return {"chunk": max_chunk, "carried": carried.duplicate(), "rescued_here": here, "height": height_m}


## Restores the carried animals after place_in(checkpoint chunk). Animals already
## rescued in that section stay rescued, so none can be saved twice.
func apply_checkpoint(cp: Dictionary) -> void:
	carried.clear()
	for kind in cp.get("carried", []):
		carried.append(str(kind))
	rescued.clear()
	for uid in cp.get("rescued_here", []):
		rescued[str(uid)] = true
	max_chunk = int(cp.get("chunk", max_chunk))
	top_y = pos.y
	_track_height()
