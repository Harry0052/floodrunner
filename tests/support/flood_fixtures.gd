class_name FloodFixtures
extends RefCounted
## Shared builders for the Floodrunner tests.


static func tuning() -> Dictionary:
	GameData.ensure_loaded()
	return GameData.tuning


## One hand-built section: ledges = [[id, x0, x1, h], ...]. The route is the ledges in order.
static func tower(ledges: Array, animals: Array = [], hazards: Array = [], moves: Dictionary = {}) -> TowerGen:
	var platforms: Array = []
	var route: Array = []
	for l in ledges:
		var p := {"id": str(l[0]), "kind": "ledge", "span": [float(l[1]), float(l[2])], "h": float(l[3])}
		if moves.has(str(l[0])):
			p["move"] = moves[str(l[0])]
		platforms.append(p)
		route.append(str(l[0]))
	return TowerGen.synthetic(tuning(), [{"platforms": platforms, "route": route, "animals": animals, "hazards": hazards}])


## A wide floor at h 0 and a ledge above it.
static func floor_and_ledge(ledge_h: float = 80.0, x0: float = 150.0, x1: float = 260.0) -> TowerGen:
	return tower([["floor", 14, 376, 0], ["ledge", x0, x1, ledge_h]])


## A simulation standing on the first ledge, with the water switched off unless asked for.
static func sim_on(t: TowerGen, water: bool = false) -> FloodSim:
	var s := FloodSim.new(tuning(), t, 0)
	s.pruning = false
	if not water:
		s.water_scale = 0.0
		s.water_y = 100000.0
	return s


static func step(sim: FloodSim, ticks: int) -> void:
	for i in ticks:
		sim.step()


static func step_until(sim: FloodSim, cond: Callable, max_ticks: int = 3000) -> int:
	for i in max_ticks:
		if cond.call():
			return i
		sim.step()
	return -1 if not cond.call() else max_ticks


static func count_events(sim: FloodSim, type: String) -> int:
	var n := 0
	for e in sim.events:
		if str(e["type"]) == type:
			n += 1
	return n


## Every authored section built both ways round: [{id, mirrored, chunk}].
static func all_variants() -> Array:
	GameData.ensure_loaded()
	var out: Array = []
	for id in GameData.chunks["sections"]:
		for mirrored in [false, true]:
			out.append({"id": id, "mirrored": mirrored, "chunk": TowerGen.build_chunk(tuning(), GameData.chunks["sections"][id], 0, mirrored, str(id))})
	return out


## Highest point of a full jump, and how far sideways a jump can carry while
## rising `rise` px and coming back down to that height (plain projectile maths).
static func jump_height() -> float:
	var t := tuning()
	return float(t["jump_speed"]) * float(t["jump_speed"]) / (2.0 * float(t["gravity"]))


static func jump_reach(rise: float) -> float:
	var t := tuning()
	var v := float(t["jump_speed"])
	var g := float(t["gravity"])
	var disc := v * v - 2.0 * g * maxf(rise, 0.0)
	return 0.0 if disc < 0.0 else (v + sqrt(disc)) / g * float(t["run_speed"])
