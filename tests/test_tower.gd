extends TestCase
## The generated building: no dead ends (blueprint T05), launch content, seeds.


## Checks one step of a route with plain projectile maths (independent of the auto-player).
func _step_is_jumpable(from: Dictionary, to: Dictionary, label: String) -> void:
	var rise := float(from["y"]) - float(to["y"])
	gt(rise, 0.0, "%s: the route always goes up" % label)
	le(rise, FloodFixtures.jump_height() - 30.0, "%s: a %d px step is well inside the %d px jump" % [label, int(rise), int(FloodFixtures.jump_height())])
	# horizontal gap between the two ledges at their closest approach
	var a0 := float(from["x0"]) - absf(float(from["amp"]))
	var a1 := float(from["x1"]) + absf(float(from["amp"]))
	var b0 := float(to["x0"]) - absf(float(to["amp"]))
	var b1 := float(to["x1"]) + absf(float(to["amp"]))
	var gap := maxf(0.0, maxf(b0 - a1, a0 - b1))
	le(gap, FloodFixtures.jump_reach(rise) * 0.6, "%s: a %d px gap is within easy reach (%d px possible)" % [label, int(gap), int(FloodFixtures.jump_reach(rise))])
	gt(float(to["x1"]) - float(to["x0"]), 40.0, "%s: the ledge is wide enough to land on" % label)


func test_t05_every_section_has_a_jumpable_route() -> void:
	var steps := 0
	for v in FloodFixtures.all_variants():
		var c: Dictionary = v["chunk"]
		var route: Array = c["route"]
		ge(route.size(), 8, "%s: has a full route" % v["id"])
		for k in range(1, route.size()):
			_step_is_jumpable(c["platforms"][int(route[k - 1])], c["platforms"][int(route[k])], "%s%s step %d" % [v["id"], " (mirrored)" if v["mirrored"] else "", k])
			steps += 1
	gt(float(steps), 60.0, "%d route steps checked" % steps)


func test_t05_sections_join_up_in_every_order() -> void:
	var t := FloodFixtures.tuning()
	var variants := FloodFixtures.all_variants()
	var joins := 0
	for below in variants:
		for above in variants:
			if str(above["id"]) == str(GameData.chunks["start"]):
				continue  # the lobby is only ever at the bottom
			var lower: Dictionary = below["chunk"]
			var upper := TowerGen.build_chunk(t, GameData.chunks["sections"][above["id"]], 1, bool(above["mirrored"]), str(above["id"]))
			var last: Dictionary = lower["platforms"][int(lower["route"][lower["route"].size() - 1])]
			var first: Dictionary = upper["platforms"][int(upper["route"][0])]
			_step_is_jumpable(last, first, "%s -> %s" % [below["id"], above["id"]])
			eq(float(first["amp"]), 0.0, "%s: a section starts on a ledge that stays put" % above["id"])
			joins += 1
	eq(joins, 8 * 6, "every ordered pair of sections was checked, mirrored and not")


func test_t05_the_reference_climber_never_meets_a_dead_end() -> void:
	var t := FloodFixtures.tuning()
	var sections := 0
	for seed_value in [1, 5, 9, 14, 18, 23, 27, 32, 36, 40]:
		var sim := FloodSim.new(t, GameData.make_tower(seed_value), 0)
		var bot := ClimbAutopilot.new(sim)
		var worst := 99999.0
		for i in 200000:
			if sim.dead or sim.max_chunk >= 30:
				break
			bot.act()
			sim.step()
			worst = minf(worst, sim.water_gap())
		no(sim.dead, "seed %d: the climber is never caught or stuck (%s)" % [seed_value, sim.death_reason])
		eq(sim.max_chunk, 30, "seed %d: thirty sections climbed" % seed_value)
		gt(worst, 120.0, "seed %d: the water never came close (closest %d px)" % [seed_value, int(worst)])
		gt(float(sim.rescues()), 25.0, "seed %d: and animals were rescued on the way (%d)" % [seed_value, sim.rescues()])
		sections += sim.max_chunk
	eq(sections, 300, "300 sections climbed")


func test_every_animal_and_side_ledge_can_be_reached_and_left() -> void:
	# each animal stands on a ledge; that ledge must be jumpable from a route ledge
	# below or beside it, and a route ledge must be jumpable from it
	for v in FloodFixtures.all_variants():
		var c: Dictionary = v["chunk"]
		var route: Array = c["route"]
		for a in c["animals"]:
			var on: Dictionary = c["platforms"][int(a["on"])]
			var label := "%s%s %s" % [v["id"], " (mirrored)" if v["mirrored"] else "", a["kind"]]
			var at: Vector2 = a["pos"]
			ok(at.x > float(on["x0"]) + 8.0 and at.x < float(on["x1"]) - 8.0, "%s: stands on its ledge" % label)
			eq(float(on["amp"]), 0.0, "%s: animals never wait on a sliding ledge" % label)
			for h in c["hazards"]:
				if int(h["on"]) == int(a["on"]):
					ok(at.x < float(h["x0"]) - 20.0 or at.x > float(h["x1"]) + 20.0, "%s: is not sitting on a live wire" % label)
			if route.has(int(a["on"])):
				continue
			var way_in := false
			var way_out := false
			for slot in route:
				var p: Dictionary = c["platforms"][int(slot)]
				var rise_in := float(p["y"]) - float(on["y"])
				var gap := maxf(0.0, maxf(float(on["x0"]) - float(p["x1"]) - absf(float(p["amp"])), float(p["x0"]) - absf(float(p["amp"])) - float(on["x1"])))
				if rise_in >= 0.0 and rise_in <= FloodFixtures.jump_height() - 30.0 and gap <= FloodFixtures.jump_reach(rise_in) * 0.75:
					way_in = true
				var rise_out := float(on["y"]) - float(p["y"])
				if rise_out > 0.0 and rise_out <= FloodFixtures.jump_height() - 30.0 and gap <= FloodFixtures.jump_reach(rise_out) * 0.75:
					way_out = true
			ok(way_in, "%s: its side ledge can be reached from the route" % label)
			ok(way_out or float(on["y"]) <= float(c["platforms"][int(route[route.size() - 2])]["y"]), "%s: and the route can be rejoined from it" % label)


func test_hazards_are_marked_ledges_with_room_to_pass() -> void:
	for v in FloodFixtures.all_variants():
		var c: Dictionary = v["chunk"]
		for h in c["hazards"]:
			var on: Dictionary = c["platforms"][int(h["on"])]
			var label := "%s%s wire" % [v["id"], " (mirrored)" if v["mirrored"] else ""]
			eq(float(on["amp"]), 0.0, "%s: never on a sliding ledge" % label)
			ge(float(h["x0"]), float(on["x0"]) - 0.01, "%s: lies on its ledge (left)" % label)
			le(float(h["x1"]), float(on["x1"]) + 0.01, "%s: lies on its ledge (right)" % label)
			var free := (float(on["x1"]) - float(on["x0"])) - (float(h["x1"]) - float(h["x0"]))
			ge(free, 70.0, "%s: leaves at least 70 px of safe ledge (%d)" % [label, int(free)])
			# never on the first or last ledge of a section, where there is no room to choose
			var route: Array = c["route"]
			ne(int(h["on"]), int(route[0]), "%s: not on the section's first ledge" % label)
			ne(int(h["on"]), int(route[route.size() - 1]), "%s: not on the section's last ledge" % label)


func test_launch_content_is_all_present() -> void:
	var data := GameData.chunks
	eq((data["pool"] as Array).size(), 3, "3 interchangeable sections")
	eq(str(data["start"]), "lobby", "plus the hand-built 5-floor lobby")
	var kinds := {}
	var movers := 0
	var wires := 0
	for id in data["sections"]:
		var section: Dictionary = data["sections"][id]
		for a in section["animals"]:
			kinds[a["kind"]] = true
		for p in section["platforms"]:
			if p.has("move"):
				movers += 1
		wires += (section["hazards"] as Array).size()
	eq(kinds.size(), 2, "2 animal types")
	ge(movers, 1, "a moving platform (%d)" % movers)
	ge(wires, 1, "a marked lethal hazard (%d)" % wires)
	eq((data["sections"]["lobby"]["animals"] as Array).size(), 1, "the lobby has exactly one animal to rescue")
	ok((data["sections"]["lobby"]["hazards"] as Array).is_empty(), "and nothing lethal")
	for list_name in ["rooms", "moods", "districts", "outfits"]:
		var items: Array = GameData.catalog[list_name]
		ge(items.size(), 2, "%s: something to unlock" % list_name)
		eq(int(items[0]["need"]), 0, "%s: the first one is free" % list_name)
		for k in range(1, items.size()):
			gt(float(items[k]["need"]), float(items[k - 1]["need"]), "%s: milestones increase" % list_name)
	eq((GameData.catalog["rooms"] as Array).size(), 3, "3 sanctuary rooms")


func test_same_seed_builds_the_same_building_and_odd_seeds_are_safe() -> void:
	var a := GameData.make_tower(7)
	var b := GameData.make_tower(7)
	b.chunk(40)
	for n in [40, 3, 22, 0, 9]:
		eq(str(a.chunk(n)["id"]), str(b.chunk(n)["id"]), "section %d: same section" % n)
		eq(bool(a.chunk(n)["mirrored"]), bool(b.chunk(n)["mirrored"]), "section %d: same way round" % n)
	var other := GameData.make_tower(8)
	var differs := false
	for n in range(1, 16):
		differs = differs or str(other.chunk(n)["id"]) != str(a.chunk(n)["id"]) or bool(other.chunk(n)["mirrored"]) != bool(a.chunk(n)["mirrored"])
	ok(differs, "a different seed gives a different building")
	for n in range(2, 60):
		ne(str(a.chunk(n)["id"]), str(a.chunk(n - 1)["id"]), "section %d is not the same as the one below it" % n)
	eq(str(a.chunk(0)["id"]), "lobby", "the building always starts with the lobby")
	for bad_seed in [0, -1, -987654321, 2147483647, 9007199254740993]:
		var g := GameData.make_tower(bad_seed)
		for n in 12:
			ok((g.chunk(n)["route"] as Array).size() >= 8, "seed %d section %d: a valid section" % [bad_seed, n])
	eq(a.index_at(10.0), 0, "below the start still maps to the lobby")
	eq(a.index_at(-749.0), 0, "just under the first join is the lobby")
	eq(a.index_at(-751.0), 1, "just over it is the next section")


func test_memory_stays_bounded_on_very_long_climbs() -> void:
	var sim := FloodSim.new(FloodFixtures.tuning(), GameData.make_tower(12), 0)
	var bot := ClimbAutopilot.new(sim)
	for i in 600000:
		if sim.dead or sim.max_chunk >= 120:
			break
		bot.act()
		sim.step()
	eq(sim.max_chunk, 120, "120 sections climbed")
	le(sim.tower.window_size(), 6, "only a few sections are kept in memory (%d)" % sim.tower.window_size())
	le(sim.events.size(), FloodSim.MAX_EVENTS, "the event queue is capped")
	le(sim.rescued.size(), sim.rescues(), "bookkeeping matches the animals carried")
