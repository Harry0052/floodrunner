class_name ClimbAutopilot
extends RefCounted
## Reference player: climbs each section's authored route, one ledge at a
## time. It walks to a sensible take-off point, jumps, and steers in the air
## towards the safe part of the next ledge. Used by the tests to prove there
## are no dead ends and by the play-test bot.

var sim: FloodSim
## Also walk over to animals standing on the ledge it is on.
var kind: bool = true

## What it wants to do this tick (filled in by decide()).
var want_move: float = 0.0
var want_jump: bool = false

var _hold: bool = false


func _init(p_sim: FloodSim) -> void:
	sim = p_sim


## Decides and applies this tick's input. Call once per tick, before sim.step().
func act() -> void:
	if sim.dead:
		return
	decide()
	sim.set_move(want_move)
	if want_jump and not _hold:
		sim.press_jump()
	elif not want_jump and _hold:
		sim.release_jump()
	_hold = want_jump


## Works out want_move / want_jump without touching the simulation, so a
## play-test bot can deliver the same decisions through real touches.
func decide() -> void:
	want_move = 0.0
	want_jump = false
	if sim.dead:
		return
	var target := _next_platform()
	if target.is_empty():
		return
	if sim.on_ground:
		var here := sim.ground
		# rescue an animal on this ledge first, if it is not behind a live wire
		if kind:
			var pet := _animal_on(here)
			if pet != Vector2.INF and not _wire_between(here, sim.pos.x, pet.x):
				if absf(pet.x - sim.pos.x) > 6.0:
					_move(signf(pet.x - sim.pos.x))
					_jump(false)
					return
		var rise := sim.pos.y - float(target["y"])
		# where the target will be when a jump started now comes down onto it (it may be sliding)
		var land := _safe_stretch(target, sim.time + _air_time(rise))
		var aim := (land.x + land.y) * 0.5
		var span := TowerGen.span(here, sim.time)
		var take_off := _keep_off_wires(here, clampf(aim, span.x + 8.0, span.y - 8.0))
		var dx := take_off - sim.pos.x
		var gap := absf(clampf(sim.pos.x, land.x + 14.0, land.y - 14.0) - sim.pos.x)
		var ready := absf(dx) <= 5.0
		var reachable := gap <= _reach(rise) * 0.7
		_move(clampf(dx / 12.0, -1.0, 1.0))
		_jump(ready and reachable)
	else:
		# steer for where the target will be at touchdown
		var land2 := _safe_stretch(target, sim.time + _time_to_height(float(target["y"])))
		var dx2 := (land2.x + land2.y) * 0.5 - sim.pos.x
		_move(clampf(dx2 / 10.0, -1.0, 1.0))
		# Hold the jump until the feet are clear of the target ledge - or, for a
		# sliding ledge, all the way up, so the touchdown time (and with it where
		# the ledge will be) is exactly the one the take-off was planned for.
		var full := float(target["amp"]) != 0.0
		_jump(sim.vel.y < 0.0 and (full or sim.pos.y > float(target["y"]) - 14.0))


func _move(dir: float) -> void:
	want_move = clampf(dir, -1.0, 1.0)


func _jump(want: bool) -> void:
	want_jump = want


## Seconds a full jump takes to rise `rise` px and come back down to that height.
func _air_time(rise: float) -> float:
	var v := float(sim.t["jump_speed"])
	var g := float(sim.t["gravity"])
	var disc := v * v - 2.0 * g * maxf(rise, 0.0)
	if disc < 0.0:
		return 0.0
	return (v + sqrt(disc)) / g


## Horizontal distance coverable during that jump.
func _reach(rise: float) -> float:
	return _air_time(rise) * float(sim.t["run_speed"])


## Seconds until the feet, on their current arc, come down to height `y` (0 if they no longer can).
func _time_to_height(y: float) -> float:
	var g := float(sim.t["gravity"])
	var disc := sim.vel.y * sim.vel.y - 2.0 * g * (sim.pos.y - y)
	if disc < 0.0:
		return 0.0
	return maxf(0.0, (-sim.vel.y + sqrt(disc)) / g)


## The next ledge of the route above the one stood on (or last stood on).
func _next_platform() -> Dictionary:
	var here: Dictionary = sim.ground if sim.on_ground else sim.safe
	if here.is_empty():
		return {}
	var c := sim.tower.chunk(int(here["chunk"]))
	var route: Array = c["route"]
	var at := route.find(int(here["slot"]))
	if at < 0:  # on a side ledge: head for the lowest route ledge above
		for slot in route:
			var p: Dictionary = c["platforms"][int(slot)]
			if float(p["y"]) < float(here["y"]) - 1.0:
				return p
		at = route.size() - 1
	if at + 1 < route.size():
		return c["platforms"][int(route[at + 1])]
	var above := sim.tower.chunk(int(here["chunk"]) + 1)
	if (above["route"] as Array).is_empty():
		return {}
	return above["platforms"][int(above["route"][0])]


## [left, right] of the widest stretch of `p` with no live wire on it, at time `at`.
func _safe_stretch(p: Dictionary, at: float) -> Vector2:
	var span := TowerGen.span(p, at)
	var best := Vector2(span.x, span.y)
	for h in sim.tower.chunk(int(p["chunk"]))["hazards"]:
		if int(h["on"]) != int(p["slot"]):
			continue
		var left := Vector2(span.x, float(h["x0"]) - 14.0)
		var right := Vector2(float(h["x1"]) + 14.0, span.y)
		best = left if left.y - left.x >= right.y - right.x else right
	return best


func _keep_off_wires(p: Dictionary, x: float) -> float:
	for h in sim.tower.chunk(int(p["chunk"]))["hazards"]:
		if int(h["on"]) == int(p["slot"]) and x > float(h["x0"]) - 18.0 and x < float(h["x1"]) + 18.0:
			var span := TowerGen.span(p, sim.time)
			return float(h["x0"]) - 20.0 if float(h["x0"]) - span.x > span.y - float(h["x1"]) else float(h["x1"]) + 20.0
	return x


func _wire_between(p: Dictionary, from_x: float, to_x: float) -> bool:
	for h in sim.tower.chunk(int(p["chunk"]))["hazards"]:
		if int(h["on"]) == int(p["slot"]) and maxf(from_x, to_x) > float(h["x0"]) - 16.0 and minf(from_x, to_x) < float(h["x1"]) + 16.0:
			return true
	return false


func _animal_on(p: Dictionary) -> Vector2:
	for a in sim.tower.chunk(int(p["chunk"]))["animals"]:
		if int(a["on"]) == int(p["slot"]) and not sim.rescued.has(str(a["uid"])) and not sim.missed.has(str(a["uid"])):
			return a["pos"]
	return Vector2.INF
