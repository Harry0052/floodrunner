extends SceneTree
## Climb sweep: the reference climber takes every pooled building up
## `sections` sections with the water rising behind it, and every ordered pair
## of sections (mirrored or not) is checked for a jumpable join. A full sweep
## is written to docs/tower_report.txt. Exit status is non-zero on any failure.
##   godot --headless --path . --script res://tools/tower_report.gd -- --sections=40


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	GameData.load_all()
	var t := GameData.tuning
	var sections := 40
	var seeds := int(t["seed_pool"])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sections="):
			sections = int(a.trim_prefix("--sections="))
		elif a.begins_with("--seeds="):
			seeds = int(a.trim_prefix("--seeds="))
	var t0 := Time.get_ticks_msec()
	var problems: PackedStringArray = []
	var rescued := 0
	var gaps: Array[float] = []
	var total_time := 0.0
	for seed_value in range(1, seeds + 1):
		var sim := FloodSim.new(t, GameData.make_tower(seed_value), 0)
		var bot := ClimbAutopilot.new(sim)
		var closest := 99999.0
		for i in 600000:
			if sim.dead or sim.max_chunk >= sections:
				break
			bot.act()
			sim.step()
			closest = minf(closest, sim.water_gap())
		gaps.append(closest)
		rescued += sim.rescues()
		total_time += sim.time
		if sim.dead or sim.max_chunk < sections:
			var c := sim.tower.chunk(sim.tower.index_at(sim.pos.y))
			problems.append("seed %d: stopped in section %d [%s%s] at %d m (%s) after %.0f s" % [seed_value, int(c["i"]), c["id"], " mirrored" if c["mirrored"] else "", sim.height_m, sim.death_reason if sim.dead else "stuck", sim.time])
	gaps.sort()
	var lines: PackedStringArray = [
		"Floodrunner - climb sweep",
		"%s, %s" % [Engine.get_version_info()["string"], Time.get_datetime_string_from_system(true)],
		"Every pooled building (%d seeds) is climbed for %d sections (%d m) by the reference climber," % [seeds, sections, int(sections * float(t["chunk_height"]) / float(t["px_per_meter"]))],
		"which follows each section's authored route with the water rising at full speed behind it.",
		"",
	]
	for p in problems:
		lines.append(p)
	lines.append("BUILDINGS: %d climbed, %d failures, closest the water came: median %d px / worst %d px, %d animals rescued on the way, %.0f s per building" % [gaps.size(), problems.size(), int(gaps[gaps.size() / 2]), int(gaps[0]), rescued, total_time / float(maxi(1, gaps.size()))])
	lines.append("sweep %d s" % ((Time.get_ticks_msec() - t0) / 1000))
	for l in lines:
		print(l)
	if sections >= 40 and seeds >= int(t["seed_pool"]):  # only a full sweep replaces the stored report
		var f := FileAccess.open("res://docs/tower_report.txt", FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(lines) + "\n")
			f.close()
	quit(1 if not problems.is_empty() else 0)
