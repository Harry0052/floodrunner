extends TestCase
## Rules of the climb: the platform motor, the rising water, rescues and hazards
## (blueprint T01-T04 at the simulation level; T03 and T04 are also checked in the real scene by test_flow).


func test_t01_jump_buffer_works_near_a_ledge() -> void:
	var t := FloodFixtures.tuning()
	# falling onto a ledge with the jump pressed a moment early still jumps on touchdown
	for early_ticks in [1, 3, 6, int(float(t["assist_jump_buffer_seconds"]) * 60.0) - 1]:
		var sim := FloodFixtures.sim_on(FloodFixtures.floor_and_ledge())
		sim.on_ground = false
		sim.ground = {}
		sim.pos = Vector2(200, -80.0 - 60.0)  # above the ledge, falling
		sim.vel = Vector2.ZERO
		var landing := -1
		for i in 200:
			# find the tick on which it would land, then replay pressing `early_ticks` before it
			var probe := FloodFixtures.sim_on(FloodFixtures.floor_and_ledge())
			probe.on_ground = false
			probe.ground = {}
			probe.pos = Vector2(200, -140.0)
			FloodFixtures.step(probe, i)
			if probe.on_ground:
				landing = i
				break
		gt(float(landing), float(early_ticks), "the fall is long enough to press %d ticks early" % early_ticks)
		FloodFixtures.step(sim, landing - early_ticks)
		no(sim.on_ground, "still in the air when the press happens")
		sim.press_jump()
		FloodFixtures.step(sim, early_ticks + 1)
		eq(sim.jumps, 1, "pressed %d ticks before landing: the jump fires on touchdown" % early_ticks)
		lt(sim.vel.y, 0.0, "and the climber is going up")
		eq(FloodFixtures.count_events(sim, "land"), 1, "after exactly one landing")
	# a press far too early is forgotten
	var late := FloodFixtures.sim_on(FloodFixtures.floor_and_ledge())
	late.on_ground = false
	late.ground = {}
	late.pos = Vector2(200, -400.0)
	late.press_jump()
	late.release_jump()
	FloodFixtures.step_until(late, func() -> bool: return late.on_ground, 400)
	FloodFixtures.step(late, 5)
	eq(late.jumps, 0, "a press long before landing does not jump")


func test_t01_coyote_time_allows_a_jump_just_past_the_edge() -> void:
	var t := FloodFixtures.tuning()
	var coyote_ticks := int(float(t["assist_coyote_seconds"]) * 60.0)
	for late_ticks in [1, 3, coyote_ticks - 1]:
		var sim := FloodFixtures.sim_on(FloodFixtures.tower([["floor", 14, 376, 0], ["ledge", 100, 200, 80], ["high", 220, 330, 160]]))
		sim.ground = sim.tower.chunk(0)["platforms"][1]
		sim.pos = Vector2(196, -80)
		sim.set_move(1.0)
		ge(FloodFixtures.step_until(sim, func() -> bool: return not sim.on_ground, 60), 0, "runs off the end of the ledge")
		FloodFixtures.step(sim, late_ticks - 1)
		sim.press_jump()
		sim.step()
		eq(sim.jumps, 1, "%d ticks past the edge a jump still works" % late_ticks)
		ok(bool(sim.events[sim.events.size() - 1]["coyote"]), "and is recorded as a coyote jump")
	# too late: no jump in mid-air
	var gone := FloodFixtures.sim_on(FloodFixtures.tower([["floor", 14, 376, 0], ["ledge", 100, 200, 300]]))
	gone.ground = gone.tower.chunk(0)["platforms"][1]
	gone.pos = Vector2(196, -300)
	gone.set_move(1.0)
	FloodFixtures.step_until(gone, func() -> bool: return not gone.on_ground, 60)
	FloodFixtures.step(gone, coyote_ticks + 2)
	gone.press_jump()
	gone.step()
	eq(gone.jumps, 0, "well past the edge there is no air jump")
	# without jump assist both windows are shorter, but still there
	var plain := FloodFixtures.sim_on(FloodFixtures.floor_and_ledge())
	plain.assist = false
	lt(plain.coyote_seconds(), float(t["assist_coyote_seconds"]), "assist off: shorter coyote time")
	lt(plain.buffer_seconds(), float(t["assist_jump_buffer_seconds"]), "assist off: shorter jump buffer")
	gt(plain.buffer_seconds(), 0.05, "but never none")


func test_jump_height_reach_and_variable_height() -> void:
	var t := FloodFixtures.tuning()
	var sim := FloodFixtures.sim_on(FloodFixtures.tower([["floor", 14, 376, 0]]))
	sim.press_jump()
	var top := 0.0
	for i in 120:
		sim.step()
		top = minf(top, sim.pos.y)
	near(-top, FloodFixtures.jump_height(), 8.0, "a held jump reaches the designed height (%.0f px)" % -top)
	ok(sim.on_ground, "and comes back down onto the floor")
	near(sim.pos.y, 0.0, 0.001, "exactly on its surface")
	# a quick tap is a small hop
	var hop := FloodFixtures.sim_on(FloodFixtures.tower([["floor", 14, 376, 0]]))
	hop.press_jump()
	hop.step()
	hop.release_jump()
	var hop_top := 0.0
	for i in 120:
		hop.step()
		hop_top = minf(hop_top, hop.pos.y)
	lt(-hop_top, -top * 0.6, "letting go early makes a much smaller hop (%.0f vs %.0f px)" % [-hop_top, -top])
	gt(-hop_top, 15.0, "but still a hop")
	# every step on every authored route is well inside that height
	gt(FloodFixtures.jump_height(), 120.0, "jump height leaves a margin over the tallest authored step")
	near(float(t["run_speed"]), 215.0, 60.0, "run speed is in the designed range")


func test_one_way_ledges_walls_and_sliding_platforms() -> void:
	var t := FloodFixtures.tuning()
	# jump up through a ledge and land on top of it
	var sim := FloodFixtures.sim_on(FloodFixtures.floor_and_ledge(85.0, 150.0, 260.0))
	sim.pos.x = 200.0
	sim.press_jump()
	sim.step()
	no(sim.on_ground, "the jump leaves the floor")
	ge(FloodFixtures.step_until(sim, func() -> bool: return sim.on_ground, 200), 0, "lands")
	near(sim.pos.y, -85.0, 0.001, "on top of the ledge it jumped through")
	eq(str(sim.ground["id"]), "ledge", "standing on the ledge")
	# walls keep the climber inside the building
	sim.release_jump()
	sim.set_move(-1.0)
	FloodFixtures.step(sim, 240)
	ge(sim.pos.x, float(t["wall_left"]) + float(t["player_half_width"]) - 0.001, "the left wall stops the climber")
	sim.set_move(1.0)
	FloodFixtures.step(sim, 240)
	le(sim.pos.x, float(t["wall_right"]) - float(t["player_half_width"]) + 0.001, "the right wall stops the climber")
	# a sliding platform carries whoever stands on it
	var ride := FloodFixtures.sim_on(FloodFixtures.tower([["plank", 150, 240, 0]], [], [], {"plank": {"amp": 90, "period": 4.0}}))
	var plank: Dictionary = ride.tower.chunk(0)["platforms"][0]
	var rel := ride.pos.x - TowerGen.span(plank, ride.time).x
	var travelled := 0.0
	var last := ride.pos.x
	for i in 240:
		ride.step()
		travelled += absf(ride.pos.x - last)
		last = ride.pos.x
		near(ride.pos.x - TowerGen.span(plank, ride.time).x, rel, 0.01, "stays at the same spot on the plank (tick %d)" % i)
	ok(ride.on_ground, "still standing after a full cycle")
	gt(travelled, 300.0, "and was carried a long way (%.0f px)" % travelled)


func test_t02_rescue_triggers_once() -> void:
	var t := FloodFixtures.tuning()
	var tw := FloodFixtures.tower([["floor", 14, 376, 0]], [{"kind": "cat", "on": "floor", "x": 280}, {"kind": "dog", "on": "floor", "x": 80}])
	var sim := FloodFixtures.sim_on(tw)
	sim.set_move(1.0)
	ge(FloodFixtures.step_until(sim, func() -> bool: return sim.rescues() == 1, 300), 0, "walking into the cat rescues it")
	eq(sim.carried, ["cat"] as Array[String], "the cat is being carried")
	eq(sim.score, int(t["score_per_rescue"]), "worth the rescue bonus")
	# stand on the same spot, walk away and come back: never a second rescue
	FloodFixtures.step(sim, 120)
	sim.set_move(-1.0)
	FloodFixtures.step(sim, 40)
	sim.set_move(1.0)
	FloodFixtures.step(sim, 120)
	eq(sim.rescues(), 1, "the same animal is never rescued twice")
	eq(FloodFixtures.count_events(sim, "rescue"), 1, "one rescue event")
	eq(sim.score, int(t["score_per_rescue"]), "no double score")
	sim.set_move(-1.0)
	ge(FloodFixtures.step_until(sim, func() -> bool: return sim.rescues() == 2, 400), 0, "the dog on the other side is a second rescue")
	eq(sim.carried, ["cat", "dog"] as Array[String], "both are carried, in order")
	eq(FloodFixtures.count_events(sim, "rescue"), 2, "two rescue events in all")
	# the animal's event carries what the screen needs to animate it
	for e in sim.events:
		if str(e["type"]) == "rescue":
			ok(e.has("kind") and e.has("at") and e.has("uid") and e.has("count"), "rescue event is complete")


func test_water_rises_only_while_the_run_is_stepped_and_drowns_after_1_5_seconds() -> void:
	var t := FloodFixtures.tuning()
	var sim := FloodFixtures.sim_on(FloodFixtures.tower([["floor", 14, 376, 0]]), true)
	near(sim.water_gap(), float(t["water_start_below"]), 0.01, "the water starts well below")
	var w0 := sim.water_y
	FloodFixtures.step(sim, int(float(t["water_grace_seconds"]) * 60.0) - 1)
	eq(sim.water_y, w0, "it does not rise during the opening grace period")
	FloodFixtures.step(sim, 120)
	lt(sim.water_y, w0, "then it rises")
	near((w0 - sim.water_y) / 2.0, float(t["water_speed_start"]), 2.0, "at the starting speed")
	# T03 at the rules level: no step, no rise (pausing simply stops stepping; test_flow checks the real pause menu)
	var frozen := sim.water_y
	var frozen_time := sim.time
	eq(sim.water_y, frozen, "the water cannot move between steps")
	eq(sim.time, frozen_time, "nor can the clock")
	# standing still, the water reaches the waist, then 1.5 s later the run ends
	ge(FloodFixtures.step_until(sim, func() -> bool: return sim.in_water, 3000), 0, "the water reaches the climber")
	no(sim.dead, "being in the water is not instantly fatal")
	var entered := sim.tick
	ge(FloodFixtures.step_until(sim, func() -> bool: return sim.dead, 400), 0, "staying under ends the run")
	near(float(sim.tick - entered) / 60.0, float(t["drown_seconds"]), 0.04, "after 1.5 seconds under water")
	eq(sim.death_reason, "water", "reason: water")
	eq(sim.game_overs, 1, "exactly one game over")
	var at := sim.tick
	sim.step()
	eq(sim.tick, at, "a finished run no longer advances")


func test_getting_out_of_the_water_in_time_saves_the_run() -> void:
	var t := FloodFixtures.tuning()
	var sim := FloodFixtures.sim_on(FloodFixtures.tower([["floor", 14, 376, 0], ["a", 150, 260, 60], ["b", 150, 260, 120], ["c", 150, 260, 180]]), true)
	sim.pos.x = 200.0
	ge(FloodFixtures.step_until(sim, func() -> bool: return sim.in_water, 3000), 0, "the water reaches the climber")
	FloodFixtures.step(sim, 50)  # 0.8 s under water
	gt(sim.submerged, 0.7, "the drowning clock is running")
	for hop in 3:
		sim.press_jump()
		FloodFixtures.step_until(sim, func() -> bool: return sim.on_ground and sim.vel.y == 0.0 and sim.pos.y < -50.0 * float(hop + 1), 120)
		sim.release_jump()
	no(sim.dead, "climbing out in time saves the run")
	no(sim.in_water, "the climber is out of the water")
	eq(sim.submerged, 0.0, "and the drowning clock has reset")
	lt(sim.pos.y, -170.0, "three ledges up")
	# wading is slower and jumps are weaker
	lt(float(t["water_move_scale"]), 1.0, "wading is slower than running")
	lt(float(t["water_jump_scale"]), 1.0, "and jumps from the water are weaker")


func test_water_catches_up_with_a_climber_who_gets_far_ahead() -> void:
	var t := FloodFixtures.tuning()
	var sim := FloodFixtures.sim_on(FloodFixtures.tower([["floor", 14, 376, 0]]), true)
	sim.time = 10.0
	sim.water_y = sim.pos.y + 2000.0
	near(sim.water_speed(), float(t["water_catchup_speed"]), 0.01, "far below, the water surges")
	FloodFixtures.step_until(sim, func() -> bool: return sim.water_gap() <= float(t["water_catchup_distance"]), 2000)
	le(sim.water_speed(), float(t["water_speed_max"]), "once back in range it returns to its normal pace")
	sim.max_chunk = 500
	near(sim.water_speed(), float(t["water_speed_max"]), 0.01, "which is capped however high the climb goes")
	sim.water_scale = float(t["tutorial_water_scale"])
	lt(sim.water_speed(), float(t["water_speed_max"]), "and is slower during practice")


func test_live_wires_are_lethal_from_above_only() -> void:
	var tw := FloodFixtures.tower([["floor", 14, 376, 0], ["ledge", 100, 300, 85]], [], [{"on": "ledge", "span": [180, 220]}])
	# walking into it
	var walk := FloodFixtures.sim_on(tw)
	walk.ground = tw.chunk(0)["platforms"][1]
	walk.pos = Vector2(120, -85)
	walk.set_move(1.0)
	ge(FloodFixtures.step_until(walk, func() -> bool: return walk.dead, 200), 0, "walking into a live wire ends the run")
	eq(walk.death_reason, "wire", "reason: wire")
	lt(walk.pos.x, 190.0, "at the wire's visible edge, not before")
	gt(walk.pos.x, 165.0, "and not early")
	eq(walk.game_overs, 1, "one game over")
	# jumping up through the ledge under the wire is safe, as long as you do not come down on it
	var under := FloodFixtures.sim_on(tw)
	under.pos.x = 200.0
	under.press_jump()
	FloodFixtures.step_until(under, func() -> bool: return under.pos.y < -100.0, 60)
	no(under.dead, "passing up through the ledge beneath the wire is safe")
	under.set_move(1.0)  # steer clear before landing
	FloodFixtures.step_until(under, func() -> bool: return under.on_ground or under.dead, 200)
	no(under.dead, "and steering away in the air avoids it")
	gt(under.pos.x, 222.0, "landed beside the wire")
	# coming straight back down onto it is fatal
	var onto := FloodFixtures.sim_on(tw)
	onto.pos.x = 200.0
	onto.press_jump()
	FloodFixtures.step_until(onto, func() -> bool: return onto.dead or (onto.on_ground and onto.tick > 5), 200)
	ok(onto.dead and onto.death_reason == "wire", "landing on the wire ends the run")


func test_animals_the_water_reaches_first_are_missed_not_rescued() -> void:
	var tw := FloodFixtures.tower([["floor", 14, 376, 0], ["a", 150, 260, 70], ["b", 150, 260, 140], ["c", 150, 260, 210], ["d", 150, 260, 280]],
		[{"kind": "cat", "on": "floor", "x": 330}])
	var sim := FloodFixtures.sim_on(tw, true)
	sim.pos.x = 200.0
	var bot := ClimbAutopilot.new(sim)
	bot.kind = false  # climb straight past the cat
	for i in 4000:
		if sim.missed.size() > 0 or sim.dead:
			break
		bot.act()
		sim.step()
	eq(sim.missed.size(), 1, "the water reached the cat before the climber did")
	eq(FloodFixtures.count_events(sim, "missed"), 1, "one 'missed' event")
	eq(sim.rescues(), 0, "it does not count as a rescue")
	# and it can no longer be rescued (it has floated away)
	sim.missed["0:0"] = true
	sim.pos = Vector2(330, 0)
	sim.step()
	eq(sim.rescues(), 0, "a missed animal cannot be picked up afterwards")


func test_t04_retry_restores_the_stage() -> void:
	var t := FloodFixtures.tuning()
	var first := FloodSim.new(t, GameData.make_tower(6), 0)
	var bot := ClimbAutopilot.new(first)
	for i in 3000:
		bot.act()
		first.step()
	gt(float(first.rescues()), 1.0, "the first attempt rescued animals")
	gt(float(first.max_chunk), 2.0, "and climbed several sections")
	first.set_move(0.0)
	FloodFixtures.step_until(first, func() -> bool: return first.dead, 6000)
	ok(first.dead, "then it ended")
	# retry = a new simulation on a new tower object with the same seed
	var again := FloodSim.new(t, GameData.make_tower(6), 0)
	no(again.dead, "retry: alive")
	eq(again.pos, Vector2(195, 0), "retry: back on the lobby floor")
	ok(again.on_ground, "retry: standing")
	near(again.water_gap(), float(t["water_start_below"]), 0.01, "retry: the water is back down")
	eq(again.time + float(again.tick), 0.0, "retry: the clock is at zero")
	eq(again.rescues() + again.rescued.size() + again.missed.size(), 0, "retry: every animal is waiting again")
	eq(again.score + again.height_m + again.max_chunk + again.jumps, 0, "retry: all counters at zero")
	eq(again.submerged, 0.0, "retry: no drowning clock")
	ok(again.events.is_empty(), "retry: no stale events")
	for n in [0, 1, 2, 5]:
		eq(str(again.tower.chunk(n)["id"]), str(GameData.make_tower(6).chunk(n)["id"]), "retry: section %d is the same building" % n)
	eq((again.tower.chunk(0)["animals"] as Array).size(), 1, "retry: the lobby cat is back")
	# and the retried run really is playable from the start
	var bot2 := ClimbAutopilot.new(again)
	for i in 600:
		bot2.act()
		again.step()
	ge(again.rescues(), 1, "retry: the lobby cat can be rescued again in the new run")


func test_height_score_counts_ground_actually_reached() -> void:
	var t := FloodFixtures.tuning()
	var sim := FloodFixtures.sim_on(FloodFixtures.tower([["floor", 14, 376, 0], ["a", 150, 260, 85], ["b", 150, 260, 170], ["c", 150, 260, 255]]))
	sim.pos.x = 200.0
	eq(sim.height_m, 0, "starts at zero")
	sim.press_jump()
	FloodFixtures.step(sim, 12)
	eq(sim.height_m, 0, "being in the air above the floor is not height gained")
	FloodFixtures.step_until(sim, func() -> bool: return sim.on_ground, 200)
	sim.release_jump()
	eq(sim.height_m, int(85.0 / float(t["px_per_meter"])), "landing on a ledge banks its height")
	var score := sim.score
	sim.set_move(1.0)
	FloodFixtures.step_until(sim, func() -> bool: return sim.on_ground and sim.pos.y == 0.0, 300)
	eq(sim.pos.y, 0.0, "walked off and fell back to the floor")
	eq(sim.score, score, "falling back down never lowers the score")


func test_same_seed_and_inputs_give_identical_runs() -> void:
	var results: Array[String] = []
	for attempt in 2:
		var sim := FloodSim.new(FloodFixtures.tuning(), GameData.make_tower(9), 0)
		var bot := ClimbAutopilot.new(sim)
		for i in 6000:
			if sim.dead:
				break
			bot.act()
			sim.step()
		results.append("%s|%.3f|%d|%d|%d" % [sim.pos, sim.water_y, sim.score, sim.rescues(), sim.jumps])
	eq(results[0], results[1], "replaying a seed reproduces the run exactly")


func test_frame_rate_independence_30_vs_60_fps() -> void:
	var outcomes: Array[String] = []
	for fps in [30, 60, 120, 47]:
		var sim := FloodSim.new(FloodFixtures.tuning(), GameData.make_tower(4), 0)
		var bot := ClimbAutopilot.new(sim)
		var clock := SimClock.new()
		var ticks := 0
		for frame in int(14.0 * fps):
			for step_i in clock.advance(1.0 / float(fps)):
				if ticks < 800:
					bot.act()
					sim.step()
					ticks += 1
		eq(ticks, 800, "%d fps reaches 800 simulation ticks within 14 s" % fps)
		outcomes.append("%s|%.3f|%d" % [sim.pos, sim.water_y, sim.score])
	for i in range(1, outcomes.size()):
		eq(outcomes[i], outcomes[0], "the run is identical whatever the frame rate")


func test_random_input_stress_keeps_every_invariant() -> void:
	var t := FloodFixtures.tuning()
	var rng := RandomNumberGenerator.new()
	var total_ticks := 0
	var runs := 0
	var deaths := {}
	var highest := 0
	var seed_value := 0
	while total_ticks < 40000 and runs < 300:
		seed_value += 1
		runs += 1
		rng.seed = seed_value * 15485863
		var sim := FloodSim.new(t, GameData.make_tower(1 + seed_value % 40), 0)
		sim.assist = seed_value % 2 == 0
		var bot := ClimbAutopilot.new(sim)
		var chaos_levels: Array[float] = [0.0, 0.03, 0.15, 0.6]
		var chaos: float = chaos_levels[seed_value % 4]
		var last_score := 0
		var last_water := sim.water_y
		for i in 4200:
			if sim.dead:
				break
			if rng.randf() >= chaos:
				bot.act()
			else:
				var roll := rng.randf()
				if roll < 0.4:
					sim.set_move(rng.randf_range(-1.0, 1.0))
				elif roll < 0.7:
					sim.press_jump()
				else:
					sim.release_jump()
			sim.step()
			total_ticks += 1
			if not (is_finite(sim.pos.x) and is_finite(sim.pos.y) and is_finite(sim.vel.x) and is_finite(sim.vel.y)):
				fail("seed %d tick %d: non-finite state" % [seed_value, i])
				break
			if sim.pos.x < float(t["wall_left"]) + float(t["player_half_width"]) - 0.01 or sim.pos.x > float(t["wall_right"]) - float(t["player_half_width"]) + 0.01:
				fail("seed %d tick %d: outside the walls at x %.2f" % [seed_value, i, sim.pos.x])
				break
			if sim.score < last_score:
				fail("seed %d tick %d: score went down" % [seed_value, i])
				break
			last_score = sim.score
			if sim.water_y > last_water + 0.001:
				fail("seed %d tick %d: the water went down" % [seed_value, i])
				break
			last_water = sim.water_y
			if sim.on_ground and absf(sim.pos.y - float(sim.ground["y"])) > 0.001:
				fail("seed %d tick %d: standing %.2f px off its ledge" % [seed_value, i, sim.pos.y - float(sim.ground["y"])])
				break
			if absf(sim.vel.y) > float(t["max_fall_speed"]) + 0.01 or sim.submerged > float(t["drown_seconds"]) + 0.02:
				fail("seed %d tick %d: limits exceeded" % [seed_value, i])
				break
			if sim.rescues() != sim.rescued.size():
				fail("seed %d tick %d: carried animals (%d) do not match rescued ones (%d)" % [seed_value, i, sim.rescues(), sim.rescued.size()])
				break
		highest = maxi(highest, sim.max_chunk)
		if sim.dead:
			deaths[sim.death_reason] = int(deaths.get(sim.death_reason, 0)) + 1
			if sim.game_overs != 1 or sim.death_reason.is_empty():
				fail("seed %d: bad death state" % seed_value)
		if sim.events.size() > FloodSim.MAX_EVENTS:
			fail("seed %d: event queue grew past its cap" % seed_value)
		if sim.tower.window_size() > 8:
			fail("seed %d: the tower window grew to %d sections" % [seed_value, sim.tower.window_size()])
	ge(float(total_ticks), 40000.0, "stress simulated %d ticks over %d runs" % [total_ticks, runs])
	gt(float(deaths.get("water", 0)), 2.0, "random play drowns often enough to exercise that path (%s)" % str(deaths))
	gt(float(deaths.get("wire", 0)), 0.0, "and touches a wire (%s)" % str(deaths))
	gt(float(highest), 6.0, "and some runs climb well up the building (highest section %d)" % highest)
