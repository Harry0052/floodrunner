extends TestCase
## Boots the real main scene headless and walks the whole screen flow:
## BOOT -> HOME -> TUTORIAL -> PLAYING -> PAUSED -> PLAYING -> RESULTS -> PLAYING -> HOME.
## Checks that transitions are idempotent, that pausing really freezes the
## climb and the water (blueprint T03), that practice never ends in a game
## over, that a retry restores the stage (T04), and that a failed run's
## animals reach the sanctuary exactly once (T06).


func _wait(cond: Callable, max_frames: int = 1800) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.process_frame
	return bool(cond.call())


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	App.reset_for_tests()
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	add(main)
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	eq(App.screen_name, "home", "home screen is showing")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")

	# settings persist
	Save.set_setting("reduced_motion", true)
	Save.set_setting("sfx", 0.25)
	Save.set_setting("jump_assist", false)
	ok(Save.flush(), "settings flushed to disk")
	var reread := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	reread.load_data()
	eq(bool(reread.data["settings"]["reduced_motion"]), true, "reduced-motion setting survives a reload")
	near(float(reread.data["settings"]["sfx"]), 0.25, 0.001, "volume setting survives a reload")
	eq(bool(reread.data["settings"]["jump_assist"]), false, "jump-assist setting survives a reload")
	Save.set_setting("reduced_motion", false)
	Save.set_setting("jump_assist", true)

	# first run: practice, where failing is never a game over
	var navs := App.nav_count
	App.go("game", {})
	App.go("game", {})
	App.go("home")
	ok(await _wait(func() -> bool: return App.screen_name == "game" and not App.transitioning), "game screen loaded")
	eq(App.nav_count, navs + 1, "repeated go() calls during a transition are ignored")
	eq(App.state, "TUTORIAL", "a first run starts in TUTORIAL")
	var sim: FloodSim = App.current.get("sim")
	ok(sim != null and sim.on_ground and not sim.dead, "a live simulation is standing on the lobby floor")
	var before := sim.tick
	var water0 := sim.water_y
	await frames(30)
	eq(sim.tick, before, "the run does not start under the onboarding card")
	eq(sim.water_y, water0, "and the water does not rise behind it")
	ok(App.top_modal() != null, "the onboarding card is showing")
	App.top_modal().close("go")
	ok(await _wait(func() -> bool: return sim.tick > 20), "closing the card starts the run")
	lt(sim.water_scale, 1.0, "the water rises more slowly during practice")
	# standing still during practice: the water comes, the climber is put back, no game over
	ok(await _wait(func() -> bool: return sim.dead, 3600), "standing still, the water catches the climber...")
	ok(await _wait(func() -> bool: return not sim.dead, 300), "...who is put back on a ledge")
	eq(App.state, "TUTORIAL", "still TUTORIAL: no game over while learning")
	eq(App.screen_name, "game", "still on the game screen")
	eq(int(Save.data["total_runs"]), 0, "nothing was banked")
	gt(sim.water_gap(), 150.0, "with the water pushed back down")
	App.current.set("autoplay", true)
	ok(await _wait(func() -> bool: return App.state == "PLAYING", 3600), "finishing the lobby hands over to PLAYING")
	ok(bool(Save.data["tutorial_complete"]), "tutorial completion is recorded")
	eq(sim.water_scale, 1.0, "the water is back to full speed")
	ok(await _wait(func() -> bool: return sim.rescues() >= 2 and sim.on_ground, 3600), "the climber rescues animals on the way up")

	# T03: pause freezes the climb AND the water; pausing twice shows one menu; resume continues
	App.pause()
	App.pause()
	eq(App.state, "PAUSED", "pause() enters PAUSED")
	eq(App.modal_count(), 1, "pausing twice opens only one pause menu")
	ok(tree.paused, "the scene tree is paused")
	var frozen := sim.tick
	var frozen_water := sim.water_y
	await frames(90)
	eq(sim.tick, frozen, "no simulation ticks while paused")
	eq(sim.water_y, frozen_water, "T03: the water does not rise while the menu is open")
	App.resume()
	App.resume()
	ok(await _wait(func() -> bool: return App.state == "PLAYING" and not tree.paused), "resume() returns to PLAYING")
	ok(await _wait(func() -> bool: return sim.tick > frozen and sim.water_y < frozen_water), "the climb and the water run again")

	# back button: pause, then resume
	App.handle_back()
	eq(App.state, "PAUSED", "back pauses during play")
	App.handle_back()
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "back again resumes")

	# backgrounding the app pauses and saves
	App.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	eq(App.state, "PAUSED", "app-pause notification pauses the run")
	frozen_water = sim.water_y
	await frames(30)
	eq(sim.water_y, frozen_water, "the water waits while the app is in the background")
	App.resume()
	await _wait(func() -> bool: return App.state == "PLAYING")

	# game over: exactly one trip to the result screen; T06: animals banked exactly once
	App.current.set("autoplay", false)
	sim.set_move(0.0)
	sim.release_jump()
	var carried := sim.rescues()
	ok(await _wait(func() -> bool: return sim.dead, 7200), "standing still in a real run ends it")
	eq(sim.death_reason, "water", "reason: water")
	ok(await _wait(func() -> bool: return App.screen_name == "results" and not App.transitioning, 600), "the result screen appears")
	eq(App.state, "RESULTS", "state is RESULTS")
	eq(App.state_log.count("PLAYING>RESULTS"), 1, "exactly one PLAYING>RESULTS transition")
	eq(int(Save.data["total_runs"]), 1, "the run was banked once")
	var on_disk := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	on_disk.load_data()
	eq(int(on_disk.data["total_runs"]), 1, "and the finished run is already in the save file on disk: closing the app on the result screen loses nothing")
	eq(Progress.total_rescued(Save.data), carried, "T06: every carried animal is in the sanctuary, exactly once")
	no(bool(Save.data["session"]["active"]), "no session is left open after a finished run")

	# T04: retry restores the stage
	App.go("game", {})
	ok(await _wait(func() -> bool: return App.screen_name == "game" and not App.transitioning), "retry loads the game")
	var sim2: FloodSim = App.current.get("sim")
	ok(sim2 != sim, "retry creates a new simulation")
	eq(sim2.pos.y, 0.0, "T04: back on the lobby floor")
	eq(sim2.rescues() + sim2.rescued.size() + sim2.missed.size(), 0, "T04: every animal is waiting again")
	near(sim2.water_gap(), float(sim2.t["water_start_below"]), 1.0, "T04: the water is back down")
	eq(sim2.height_m + sim2.score + sim2.max_chunk, 0, "T04: counters at zero")
	eq(App.state, "PLAYING", "retry: straight into PLAYING (no practice the second time)")
	ok(await _wait(func() -> bool: return sim2.tick > 5), "retry: the run is live")
	eq(Progress.total_rescued(Save.data), carried, "the sanctuary is unchanged by the retry")

	# leaving from pause
	App.pause()
	App.current.call("leave_to_home")
	ok(await _wait(func() -> bool: return App.screen_name == "home" and not App.transitioning), "leaving from pause reaches home")
	eq(App.state, "HOME", "state is HOME")
	no(tree.paused, "the tree is unpaused after leaving")
	eq(App.modal_count(), 0, "no dialog is left open")
	eq(Engine.time_scale, 1.0, "time scale is normal")

	# the sanctuary opens and returns
	App.go("sanctuary")
	ok(await _wait(func() -> bool: return App.screen_name == "sanctuary" and not App.transitioning), "the sanctuary opens")
	App.handle_back()
	ok(await _wait(func() -> bool: return App.screen_name == "home" and not App.transitioning), "back from the sanctuary returns home")

	App.reset_for_tests()
	Save.store.delete_files()
