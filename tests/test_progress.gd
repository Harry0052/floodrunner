extends TestCase
## The sanctuary save: animals persist exactly once (blueprint T06), milestone
## unlocks, resume, and repair of bad data.


func _fresh() -> Dictionary:
	GameData.ensure_loaded()
	var d: Dictionary = Progress.DEFAULTS.duplicate(true)
	d["settings"] = {"music": 0.7, "sfx": 1.0, "haptics": true, "reduced_motion": false, "large_text": false, "jump_assist": true}
	d["tutorial_complete"] = false
	d["completed_level_ids"] = []
	return d


func test_t06_animals_persist_exactly_once_after_a_failed_run() -> void:
	var path := temp_path("sanctuary")
	var store := SaveStore.new(path, _fresh(), Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	eq(store.load_data(), SaveStore.STATUS_NEW, "first launch starts from defaults")
	var d := store.data
	# a real run: rescue animals, then fail by standing in the rising water
	var session := RunSession.start_new(d)
	var bot := ClimbAutopilot.new(session.sim)
	for i in 6000:
		if session.sim.rescues() >= 5:
			break
		bot.act()
		session.sim.step()
		session.maybe_checkpoint(d)
	var sim := session.sim
	ge(sim.rescues(), 5, "five animals rescued")
	sim.set_move(0.0)
	sim.release_jump()
	for i in 12000:
		if sim.dead:
			break
		sim.step()
	ok(sim.dead, "the run fails (%s)" % sim.death_reason)
	var cats := sim.carried.count("cat")
	var dogs := sim.carried.count("dog")
	var receipt := session.finish(d)
	ok(bool(receipt["banked"]), "the failed run is banked")
	eq(int(receipt["animals"]), sim.rescues(), "every carried animal reaches the sanctuary")
	eq(int(d["sanctuary"]["cat"]), cats, "the cats are there")
	eq(int(d["sanctuary"]["dog"]), dogs, "the dogs are there")
	# exactly once: nothing can add them again
	eq(session.finish(d), receipt, "finishing twice returns the same receipt")
	no(bool(Progress.bank_run(d, session.summary())["banked"]), "banking the summary again is refused")
	no(bool(Progress.bank_interrupted(d)["banked"]), "the closed session cannot be banked as an interrupted run")
	eq(Progress.total_rescued(d), sim.rescues(), "the sanctuary holds each animal exactly once")
	eq(int(d["total_runs"]), 1, "one run counted")
	# and they are still there after the app restarts
	ok(store.save_data(), "saved")
	var again := SaveStore.new(path, _fresh(), Progress.SAVE_VERSION)
	again.sanitize_fn = Progress.sanitize
	eq(again.load_data(), SaveStore.STATUS_OK, "clean load after restart")
	eq(Progress.total_rescued(again.data), sim.rescues(), "the animals survived the restart")
	eq(int(again.data["best_rescues"]), sim.rescues(), "so did the best-rescues record")
	gt(float(int(again.data["best_height"])), 0.0, "and the best height")
	store.delete_files()


func test_t06_animals_survive_the_app_being_closed_mid_run() -> void:
	var d := _fresh()
	var session := RunSession.start_new(d)
	var bot := ClimbAutopilot.new(session.sim)
	for i in 20000:
		if session.sim.rescues() >= 4 and session.sim.on_ground:
			break
		bot.act()
		session.sim.step()
		session.maybe_checkpoint(d)
	var carried := session.sim.carried.duplicate()
	eq((d["session"]["carried"] as Array), carried, "every rescue is written to the session as it happens")
	eq(Progress.total_rescued(d), 0, "but not to the sanctuary until the run ends")
	# the app is killed here: no finish(). Next launch offers to continue...
	ok(Progress.has_resumable_session(d), "the run can be continued")
	var back := RunSession.resume(d)
	eq(back.sim.carried, carried, "the animals are still in the climber's arms")
	eq(back.sim.max_chunk, int(d["session"]["chunk"]), "in the section last reached")
	# the animal already rescued in that section is not waiting there again
	var again_bot := ClimbAutopilot.new(back.sim)
	var before := back.sim.rescues()
	var section := back.sim.max_chunk
	for i in 20000:
		if back.sim.max_chunk > section or back.sim.dead:
			break
		again_bot.act()
		back.sim.step()
	var fresh_here := 0
	for a in back.tower.chunk(section)["animals"]:
		if not (d["session"]["rescued_here"] as Array).has(str(a["uid"])):
			fresh_here += 1
	le(back.sim.rescues() - before, fresh_here, "no animal can be rescued a second time after resuming (%d new, %d were still waiting)" % [back.sim.rescues() - before, fresh_here])
	# ...or the player starts a new run instead: the interrupted run is banked, once
	var d2 := _fresh()
	var s2 := RunSession.start_new(d2)
	s2.sim.carried.append("cat")
	s2.sim.carried.append("dog")
	s2.sim.rescued["1:0"] = true
	s2.sim.rescued["1:1"] = true
	s2.sim.max_chunk = 1
	s2.maybe_checkpoint(d2)
	var next := RunSession.start_new(d2)
	eq(Progress.total_rescued(d2), 2, "starting a new run banks the interrupted run's animals")
	eq(int(d2["total_runs"]), 1, "as one run")
	ne(next.run_id, s2.run_id, "and the new run has its own id")
	no(bool(Progress.bank_run(d2, s2.summary())["banked"]), "the old run can never be banked again")
	eq(Progress.total_rescued(d2), 2, "still exactly two animals")


func test_milestones_unlock_once_and_survive() -> void:
	var d := _fresh()
	for id in Progress.FREE_IDS:
		ok(Progress.owns(d, id), "%s is free from the start" % id)
	no(Progress.owns(d, "outfit_parka"), "the red parka starts locked")
	no(Progress.equip(d, "outfit_parka"), "and cannot be worn")
	eq(str(Progress.next_unlock(d)["id"]), "outfit_parka", "it is the next thing to unlock (4 rescues)")
	var first := Progress.bank_run(d, {"run_id": Progress.begin_run(d), "score": 500, "height": 20, "carried": ["cat", "dog", "cat"]})
	ok((first["unlocked"] as Array).is_empty(), "three rescues unlock nothing yet")
	var second := Progress.bank_run(d, {"run_id": Progress.begin_run(d), "score": 400, "height": 18, "carried": ["dog", "cat", "cat"]})
	var ids: Array = []
	for item in second["unlocked"]:
		ids.append(str(item["id"]))
	ok(ids.has("outfit_parka") and ids.has("room_porch"), "six rescues unlock the parka (4) and the sun porch (6): %s" % str(ids))
	no(ids.has("mood_play"), "but not the 10-rescue milestone")
	ok(Progress.equip(d, "outfit_parka"), "an unlocked outfit can be worn")
	eq(str(d["equipped"]["outfit"]), "outfit_parka", "in its own slot")
	eq(str(d["equipped"]["room"]), "room_den", "without touching the others")
	var third := Progress.bank_run(d, {"run_id": Progress.begin_run(d), "score": 100, "height": 5, "carried": []})
	ok((third["unlocked"] as Array).is_empty(), "nothing is announced twice")
	eq((d["unlocked_content_ids"] as Array).count("outfit_parka"), 1, "and nothing is listed twice")
	no(bool(second["new_best"]), "a lower score is not a new best")
	ok(bool(first["new_best"]), "the first score was")
	eq(int(d["best_score"]), 500, "best score kept")
	eq(int(d["best_rescues"]), 3, "best rescues in one run kept")
	# unknown animals in a summary are ignored rather than stored
	Progress.bank_run(d, {"run_id": Progress.begin_run(d), "score": 1, "height": 1, "carried": ["dragon", 7, "cat"]})
	eq(Progress.total_rescued(d), 7, "only real animals move in")
	for big in ["cat", "dog"]:
		ok((d["sanctuary"] as Dictionary).has(big), "%s count exists" % big)


func test_sanitize_repairs_bad_save_data() -> void:
	var d := _fresh()
	d["sanctuary"] = {"cat": -3, "dog": 30, "unicorn": 5, "bird": "many"}
	d["best_height"] = -10
	d["equipped"]["outfit"] = "outfit_night_typo"
	d["equipped"]["room"] = "outfit_parka"       # wrong slot
	d["unlocked_content_ids"] = []
	d["session"]["active"] = true
	d["session"]["run_id"] = 0
	d["session"]["carried"] = ["cat", "ghost", 4]
	d["session"]["rescued_here"] = ["3:0", "3:0", 9]
	d["session"]["district"] = "district_nowhere"
	d["next_run_id"] = -4
	Progress.sanitize(d)
	eq(int(d["sanctuary"]["cat"]), 0, "negative counts are clamped")
	eq(int(d["sanctuary"]["dog"]), 30, "valid counts are kept")
	no((d["sanctuary"] as Dictionary).has("unicorn") or (d["sanctuary"] as Dictionary).has("bird"), "unknown animals are dropped")
	eq(int(d["best_height"]), 0, "negative bests are clamped")
	for id in Progress.FREE_IDS:
		ok(Progress.owns(d, id), "%s is restored" % id)
	ok(Progress.owns(d, "room_roof") and Progress.owns(d, "mood_nap"), "30 animals in the sanctuary means every milestone up to 30 is unlocked")
	eq(str(d["equipped"]["outfit"]), "outfit_slicker", "an unknown outfit is replaced")
	eq(str(d["equipped"]["room"]), "room_den", "an item in the wrong slot is replaced")
	eq(d["session"]["carried"], ["cat"], "session animals are cleaned")
	eq(d["session"]["rescued_here"], ["3:0"], "session bookkeeping is cleaned")
	no(bool(d["session"]["active"]), "a session with no valid run id is closed")
	ge(int(d["next_run_id"]), 1, "run ids stay positive")
	var session := RunSession.start_new(d)
	ok(session.sim != null and session.sim.on_ground, "and the game starts from the repaired save")


func test_jump_assist_setting_reaches_the_simulation() -> void:
	var d := _fresh()
	d["settings"]["jump_assist"] = false
	var plain := RunSession.start_new(d)
	no(plain.sim.assist, "jump assist off")
	d["settings"]["jump_assist"] = true
	var helped := RunSession.start_new(d)
	ok(helped.sim.assist, "jump assist on")
	gt(helped.sim.buffer_seconds(), plain.sim.buffer_seconds(), "assist widens the jump buffer")
	var practice := RunSession.start_new(d, true)
	lt(practice.sim.water_scale, 1.0, "practice slows the water")
	practice.end_tutorial()
	eq(practice.sim.water_scale, 1.0, "until practice ends")
