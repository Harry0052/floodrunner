class_name RunSession
extends RefCounted
## One run from start (or resume) to the banked result.

var sim: FloodSim
var tower: TowerGen
var run_id: int = 0
var seed_value: int = 0
var district: String = "district_brick"
var with_tutorial: bool = false
var resumed: bool = false
var banked: Dictionary = {}

var _finished: bool = false
var _saved_chunk: int = 0
var _saved_rescues: int = 0


static func start_new(save: Dictionary, tutorial: bool = false) -> RunSession:
	GameData.ensure_loaded()
	Progress.bank_interrupted(save)
	var s := RunSession.new()
	s.run_id = Progress.begin_run(save)
	var session: Dictionary = save["session"]
	s.seed_value = int(session["seed"])
	s.district = str(session["district"])
	s.with_tutorial = tutorial
	s.tower = GameData.make_tower(s.seed_value)
	s.sim = FloodSim.new(GameData.tuning, s.tower, 0)
	s._configure(save)
	if tutorial:
		s.sim.water_scale = float(GameData.tuning["tutorial_water_scale"])
	return s


static func resume(save: Dictionary) -> RunSession:
	GameData.ensure_loaded()
	if not Progress.has_resumable_session(save):
		return start_new(save)
	var session: Dictionary = save["session"]
	var s := RunSession.new()
	s.resumed = true
	s.run_id = int(session["run_id"])
	s.seed_value = int(session["seed"])
	s.district = str(session["district"])
	s.tower = GameData.make_tower(s.seed_value)
	s.sim = FloodSim.new(GameData.tuning, s.tower, int(session["chunk"]))
	s.sim.apply_checkpoint(session)
	s._saved_chunk = int(session["chunk"])
	s._saved_rescues = s.sim.rescues()
	s._configure(save)
	return s


func _configure(save: Dictionary) -> void:
	sim.assist = bool((save["settings"] as Dictionary).get("jump_assist", true))


## Practice is over: the water rises at full speed from here on.
func end_tutorial() -> void:
	with_tutorial = false
	sim.water_scale = 1.0


## Saves a checkpoint when the climber reaches a new section or rescues an
## animal. Returns true if it did (the caller then writes the save file).
func maybe_checkpoint(save: Dictionary) -> bool:
	if _finished or sim.dead or (sim.max_chunk == _saved_chunk and sim.rescues() == _saved_rescues):
		return false
	_saved_chunk = sim.max_chunk
	_saved_rescues = sim.rescues()
	Progress.checkpoint(save, run_id, sim.checkpoint())
	return true


func summary() -> Dictionary:
	return {"run_id": run_id, "score": sim.score, "height": sim.height_m, "carried": sim.carried.duplicate(),
		"reason": sim.death_reason, "district": district, "time": int(sim.time)}


func finish(save: Dictionary) -> Dictionary:
	if _finished:
		return banked
	_finished = true
	banked = Progress.bank_run(save, summary())
	return banked


func is_finished() -> bool:
	return _finished
