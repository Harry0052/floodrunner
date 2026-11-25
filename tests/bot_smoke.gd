extends Bot
## End-to-end play-test: drives the real game with real touch events through
## every screen and captures screenshots as evidence.
##   tools/run_bot.sh bot_smoke.gd /tmp/shots 390x844
##
## The climbing itself is done with real multi-touch input: one finger drags
## in the left half (move), another presses the right half (jump). The
## decisions come from the reference climber's decide(); only the delivery is
## different from autoplay.

const MOVE_FINGER := 0
const JUMP_FINGER := 1

var _stick: Vector2 = Vector2.ZERO
var _jump_at: Vector2 = Vector2.ZERO
var _moving: bool = false
var _jumping: bool = false
var _pilot: ClimbAutopilot


func _game() -> Node:
	return App.current


func _sim() -> FloodSim:
	return App.current.get("sim")


func _view() -> TowerView:
	return App.current.get("view")


func _hud() -> GameHud:
	return App.current.get("hud")


## Delivers one tick of the reference climber's decision through touches.
func _touch_drive() -> void:
	_pilot.decide()
	var offset := Vector2(_pilot.want_move * 34.0, 0.0)
	if not _moving:
		touch_down(_stick, MOVE_FINGER)
		_moving = true
	touch_move(_stick + offset, MOVE_FINGER)
	if _pilot.want_jump and not _jumping:
		touch_down(_jump_at, JUMP_FINGER)
		_jumping = true
	elif not _pilot.want_jump and _jumping:
		touch_up(_jump_at, JUMP_FINGER)
		_jumping = false


func _release_all() -> void:
	if _moving:
		touch_up(_stick, MOVE_FINGER)
		_moving = false
	if _jumping:
		touch_up(_jump_at, JUMP_FINGER)
		_jumping = false


## Plays with real touches until `done` is true (or the timeout passes).
func _play_until(done: Callable, timeout: float = 30.0) -> bool:
	var sim := _sim()
	_pilot = ClimbAutopilot.new(sim)
	for i in int(timeout * 60.0):
		if done.call() or sim.dead:
			break
		_touch_drive()
		await wait_frames(1)
	_release_all()
	await wait_frames(2)
	return done.call()


## Height (world y) of the nearest ledge under the climber's feet.
func _ledge_below(sim: FloodSim) -> float:
	var best := INF
	var i := sim.tower.index_at(sim.pos.y)
	for c in sim.tower.window(i - 1, i + 1):
		for p in c["platforms"]:
			var span := TowerGen.span(p, sim.time)
			if float(p["y"]) >= sim.pos.y and sim.pos.x >= span.x - 6.0 and sim.pos.x <= span.y + 6.0:
				best = minf(best, float(p["y"]))
	return best


func _colour_distance(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


## G1/G2 evidence: what is drawn is where the rules say it is - the climber's
## coat at the simulated position, and each visible ledge's surface at its span.
func _check_drawing_matches_rules(label: String) -> void:
	var game := _game()
	var sim := _sim()
	var view := _view()
	game.set_process(false)
	await wait_frames(70)  # let pop-ups and particles fade
	var img := get_viewport().get_texture().get_image()
	var xf := get_viewport().get_final_transform()
	var vp := App.viewport_size()
	var coat := Pal.hex(view.outfit.get("coat", "FFCB6E"))
	var px := xf * view.world_to_screen(view.draw_pos + Vector2(float(sim.facing) * -2.0, -17.0))
	var best := 9.0
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			best = minf(best, _colour_distance(img.get_pixel(clampi(int(px.x) + dx, 0, img.get_width() - 1), clampi(int(px.y) + dy, 0, img.get_height() - 1)), coat))
	expect(best < 0.12, "%s: the climber is drawn at its simulated position (colour distance %.3f)" % [label, best])
	# ledges: just above the surface is not ledge colour, just below it is (for plain slab kinds)
	var trim := Pal.hex(view.district.get("trim", "FBF4E6"))
	var checked := 0
	var wrong := 0
	var vis := view.visible_range()
	for c in sim.tower.window(sim.tower.index_at(vis.y), sim.tower.index_at(vis.x)):
		for p in c["platforms"]:
			if str(p["kind"]) not in ["floor", "balcony"]:
				continue
			var s := TowerGen.span(p, sim.time)
			for x in [s.x + 5.0, (s.x + s.y) * 0.5, s.y - 5.0]:
				var on := view.world_to_screen(Vector2(x, float(p["y"]) + 2.2))
				if on.y < 190.0 or on.y > vp.y - 150.0 or absf(x - sim.pos.x) < 30.0 or on.y > view.water_screen_y() - 12.0:
					continue  # under the HUD, the controls, the climber or the water
				var blocked := false
				for a in c["animals"]:
					if absf((a["pos"] as Vector2).x - x) < 24.0 and int(a["on"]) == int(p["slot"]):
						blocked = true
				for h in c["hazards"]:
					if int(h["on"]) == int(p["slot"]) and x > float(h["x0"]) - 6.0 and x < float(h["x1"]) + 6.0:
						blocked = true
				if blocked:
					continue
				var pixel := xf * on
				checked += 1
				if _colour_distance(img.get_pixel(int(pixel.x), int(pixel.y)), trim) > 0.1:
					wrong += 1
	game.set_process(true)
	expect(checked >= 6 and wrong == 0, "%s: every sampled ledge surface is drawn where the rules have it (%d points, %d off)" % [label, checked, wrong])


func run() -> void:
	var vp := App.viewport_size()
	_stick = Vector2(vp.x * 0.25, vp.y * 0.62)   # left half, away from the arrow buttons
	_jump_at = Vector2(vp.x * 0.78, vp.y * 0.7)  # right half

	await wait_state("HOME")
	if App.args.has("large-text"):  # accessibility pass: run the whole scenario with larger text
		Save.set_setting("large_text", true)
		UI.text_scale = 1.15
		App.go("home")
		await wait(0.5)
	step("home screen")
	await wait_state("HOME")
	await wait(0.6)
	audit_layout()
	expect(find("PlayButton") != null, "home shows a PLAY button")
	expect(find("NewRunButton") == null, "no 'New climb' on a fresh save")
	await shot("home")

	step("settings from home")
	await tap_node("SettingsButton")
	await wait_for("SettingsModal")
	await wait(0.4)
	audit_layout()
	await shot("settings")
	await tap_node("ReducedMotionToggle")
	expect(bool(Save.setting("reduced_motion")), "reduce-motion toggle switches on")
	await tap_node("ReducedMotionToggle")
	expect(not bool(Save.setting("reduced_motion")), "and off again")
	expect(find("JumpAssistToggle") != null, "settings offer the jump-assist toggle")
	var slider := await wait_for("SfxSlider")
	if slider != null:
		var r := slider.get_global_rect()
		await drag(Vector2(r.position.x + r.size.x * 0.9, r.get_center().y), Vector2(r.position.x + r.size.x * 0.3, r.get_center().y), 0.2)
		expect(float(Save.setting("sfx")) < 0.6, "dragging the SFX slider lowers the volume (now %.2f)" % float(Save.setting("sfx")))
	await tap_node("DoneButton")
	await wait(0.3)
	expect(App.modal_count() == 0, "settings closed")

	step("first run: onboarding card")
	await tap_node("PlayButton")
	await wait_screen("game")
	expect(App.state == "TUTORIAL", "first run starts in TUTORIAL state")
	await wait_for("IntroModal")
	await wait(0.3)
	audit_layout()
	await shot("onboarding")
	var sim := _sim()
	var frozen := sim.tick
	await wait(0.3)
	expect(sim.tick == frozen, "the run waits while the onboarding card is open")
	await tap_node("GoButton")
	await wait(0.4)
	var hud := _hud()

	step("practice: arrows, drag and jump (real touches)")
	expect(sim.on_ground and sim.pos.y == 0.0, "the climb starts standing on the lobby floor")
	await shot("practice_start")
	var x0 := sim.pos.x
	touch_down(hud.right_button().get_center(), MOVE_FINGER)
	await wait_frames(20)
	expect(sim.move > 0.9 and sim.pos.x > x0 + 20.0, "holding the right arrow runs right (x %.0f -> %.0f)" % [x0, sim.pos.x])
	touch_move(hud.left_button().get_center(), MOVE_FINGER)  # slide the thumb across to the other arrow
	await wait_frames(30)
	expect(sim.move < -0.9 and sim.vel.x < 0.0, "sliding onto the left arrow turns round")
	touch_up(hud.left_button().get_center(), MOVE_FINGER)
	await wait_frames(12)
	expect(sim.move == 0.0 and absf(sim.vel.x) < 5.0, "letting go stops")
	x0 = sim.pos.x
	touch_down(_stick, MOVE_FINGER)
	await wait_frames(3)
	expect(sim.move == 0.0, "a thumb resting on the left half does not move the climber (dead zone)")
	touch_move(_stick + Vector2(-34.0, 0.0), MOVE_FINGER)
	await wait_frames(20)
	expect(sim.pos.x < x0 - 20.0, "dragging left on the left half runs left")
	touch_up(_stick, MOVE_FINGER)
	await wait_frames(10)
	var jumps := sim.jumps
	await tap(_jump_at, 0.03)
	await wait_frames(3)
	expect(sim.jumps == jumps + 1, "a tap on the right half jumps")
	await wait_until(func() -> bool: return sim.on_ground, 2.0)
	var top := 0.0
	touch_down(_jump_at, JUMP_FINGER)
	for i in 40:
		await wait_frames(1)
		top = minf(top, sim.pos.y)
	touch_up(_jump_at, JUMP_FINGER)
	expect(-top > 110.0, "holding the jump goes much higher (%.0f px)" % -top)
	await wait_until(func() -> bool: return sim.on_ground, 2.0)

	step("practice: jump buffer near a ledge (T01, real touches)")
	jumps = sim.jumps
	touch_down(_jump_at, JUMP_FINGER)  # a full, held jump
	await wait_until(func() -> bool: return sim.vel.y > 0.0 and not sim.on_ground, 2.0)
	touch_up(_jump_at, JUMP_FINGER)
	# wait until the climber is coming down a few frames above whichever ledge is below
	await wait_until(func() -> bool: return sim.on_ground or (sim.vel.y > 0.0 and _ledge_below(sim) - sim.pos.y < 50.0), 2.0)
	expect(not sim.on_ground and sim.vel.y > 0.0, "falling, a few frames above a ledge (%.0f px to go)" % (_ledge_below(sim) - sim.pos.y))
	touch_down(_jump_at, JUMP_FINGER)  # pressed again before landing
	await wait_until(func() -> bool: return sim.jumps >= jumps + 2, 0.6)
	touch_up(_jump_at, JUMP_FINGER)
	expect(sim.jumps == jumps + 2, "a jump pressed just before touchdown fires on landing")
	await wait_until(func() -> bool: return sim.on_ground, 2.0)
	await wait_frames(6)

	step("practice: climb to the cat and rescue it (real touches)")
	expect(await _play_until(func() -> bool: return sim.rescues() >= 1, 30.0), "the climber reaches the stranded cat")
	expect(sim.rescues() == 1 and sim.carried[0] == "cat", "touching it rescues it exactly once (T02)")
	await wait_frames(8)
	await shot("practice_rescue")
	var water_then := sim.water_y
	expect(await _play_until(func() -> bool: return App.state == "PLAYING", 40.0), "finishing the lobby hands over to PLAYING")
	expect(bool(Save.data["tutorial_complete"]), "tutorial completion is saved")
	expect(sim.water_y < water_then, "the water has been rising all the while")
	expect(sim.rescues() == 1, "still exactly one rescue")
	await shot("practice_done")

	step("auto-player takes over for a longer climb")
	_game().set("autoplay", true)
	expect(await wait_until(func() -> bool: return sim.max_chunk >= 2 or sim.dead, 60.0), "auto-player reaches the third section")
	await wait_until(func() -> bool: return (sim.on_ground and absf(sim.vel.x) < 30.0) or sim.dead, 10.0)
	await shot("gameplay_1")
	await _check_drawing_matches_rules("section 2")
	expect(await wait_until(func() -> bool: return sim.max_chunk >= 4 or sim.dead, 60.0), "auto-player reaches the fifth section")
	await wait_until(func() -> bool: return not sim.on_ground or sim.dead, 10.0)
	await shot("gameplay_2")
	expect(not sim.dead, "auto-player is still alive")
	expect(sim.rescues() >= 4 and sim.height_m >= 60, "rescues and height are adding up (%d rescued, %d m)" % [sim.rescues(), sim.height_m])

	step("pause freezes the climb and the water (T03); resume continues")
	await tap_node("PauseButton")
	expect(await wait_until(func() -> bool: return App.state == "PAUSED", 2.0), "pause button pauses")
	var frozen_tick := sim.tick
	var frozen_pos := sim.pos
	var frozen_water := sim.water_y
	await wait(1.5)
	expect(sim.water_y == frozen_water, "the water does not rise while the pause menu is open (T03)")
	expect(sim.tick == frozen_tick and sim.pos == frozen_pos, "and the climber is frozen too")
	audit_layout()
	await shot("paused")
	await tap_node("ResumeButton")
	expect(await wait_until(func() -> bool: return App.state == "PLAYING", 2.0), "resume returns to PLAYING")
	await wait(0.5)
	expect(sim.tick > frozen_tick and sim.water_y < frozen_water, "the climb and the water run again after resume")

	step("back button pauses and resumes")
	App.handle_back()
	expect(await wait_until(func() -> bool: return App.state == "PAUSED", 2.0), "back pauses during play")
	frozen_water = sim.water_y
	await wait(0.5)
	expect(sim.water_y == frozen_water, "the water waits there as well")
	App.handle_back()
	expect(await wait_until(func() -> bool: return App.state == "PLAYING", 2.0), "back again resumes")

	step("app sent to background auto-pauses")
	await wait_until(func() -> bool: return sim.on_ground, 4.0)
	App.notification(NOTIFICATION_APPLICATION_PAUSED)
	expect(await wait_until(func() -> bool: return App.state == "PAUSED", 2.0), "backgrounding the app pauses the run")
	expect(Save.flush(), "save is flushed on background")

	step("save & go home keeps the climb resumable")
	var carried := sim.carried.duplicate()
	var section := sim.max_chunk
	await tap_node("PauseHomeButton")
	await wait_screen("home")
	await wait(0.4)
	expect(find("NewRunButton") != null, "home offers CONTINUE CLIMB + New climb")
	await shot("home_continue")
	await tap_node("PlayButton")
	await wait_screen("game")
	sim = _sim()
	expect(sim.max_chunk == section and sim.carried == carried, "resumed in the same section, still carrying the same %d animals" % carried.size())
	expect(App.state == "PLAYING" and sim.on_ground, "resumed straight into PLAYING, standing on a ledge")
	expect(sim.water_gap() > 200.0, "with the water well below")
	await wait(0.5)
	await shot("resumed")

	step("standing still: the water arrives, then game over -> results")
	expect(await wait_until(func() -> bool: return sim.water_gap() < 330.0 or sim.dead, 30.0), "the water closes in")
	await shot("water_warning")
	expect(await wait_until(func() -> bool: return sim.in_water or sim.dead, 30.0), "the water reaches the climber")
	await wait_frames(20)
	await shot("in_water")
	expect(not sim.dead, "being in the water is not instantly fatal")
	expect(await wait_until(func() -> bool: return sim.dead, 4.0), "1.5 seconds under water ends the run")
	expect(sim.death_reason == "water" and sim.game_overs == 1, "exactly one game over, by water")
	var rescued := sim.rescues()
	var score_before := sim.score
	await wait_screen("results", 8.0)
	await wait(0.6)
	expect(App.state == "RESULTS", "state is RESULTS")
	audit_layout()
	expect(find("ReasonLabel") != null, "results explain why the run ended")
	expect(int(Save.data["best_score"]) >= score_before, "best score was banked (%d)" % int(Save.data["best_score"]))
	expect(Progress.total_rescued(Save.data) == rescued, "every carried animal reached the sanctuary exactly once after the failed run (T06): %d" % rescued)
	expect((find("RewardRow") != null) == (rescued > 0), "the animals are shown only when some were rescued")
	expect((find("UnlockedLabel") != null) == (rescued >= 4), "milestones reached are announced")
	await shot("results")

	step("retry restores the stage (T04)")
	await tap_node("RetryButton")
	await wait_screen("game")
	sim = _sim()
	expect(sim.height_m == 0 and sim.rescues() == 0 and sim.pos.y == 0.0, "retry starts on the lobby floor with nothing carried")
	expect(sim.rescued.is_empty() and sim.missed.is_empty(), "every animal is waiting again")
	expect(sim.water_gap() > 250.0, "and the water is back down")
	expect(App.state == "PLAYING", "no practice the second time")
	expect(Progress.total_rescued(Save.data) == rescued, "the sanctuary still holds the same animals (nothing banked twice)")

	step("pause menu: starting a new climb asks first, then really restarts")
	_game().set("autoplay", true)
	await wait_until(func() -> bool: return sim.rescues() >= 1 or sim.dead, 30.0)
	await tap_node("PauseButton")
	await wait_until(func() -> bool: return App.state == "PAUSED", 2.0)
	await tap_node("PauseNewRunButton")
	await wait_for("ConfirmModal")
	await shot("confirm_new_run")
	await tap_node("NoButton")
	await wait(0.3)
	expect(App.state == "PAUSED" and _sim() == sim, "'Keep climbing' leaves the run untouched")
	var in_arms := sim.rescues()
	await tap_node("PauseNewRunButton")
	await wait_for("ConfirmModal")
	await tap_node("YesButton")
	expect(await wait_until(func() -> bool: return App.state == "PLAYING" and _sim() != sim and not App.transitioning, 4.0), "confirming starts a fresh climb")
	sim = _sim()
	expect(sim.height_m == 0 and sim.rescues() == 0, "the new climb starts from the lobby")
	expect(Progress.total_rescued(Save.data) == rescued + in_arms, "the animals carried in the abandoned climb still reached the sanctuary")
	await wait(0.4)
	await tap_node("PauseButton")
	await wait_until(func() -> bool: return App.state == "PAUSED", 2.0)
	await tap_node("PauseHomeButton")
	await wait_screen("home")

	step("sanctuary: the rescued animals live here; milestones unlock and select")
	var total := Progress.total_rescued(Save.data)
	await tap_node("SanctuaryButton")
	await wait_screen("sanctuary")
	await wait(0.5)
	audit_layout()
	var count := find("SanctuaryCount") as Label
	expect(count != null and count.text == str(total), "the sanctuary shows the real number of animals (%s)" % (count.text if count != null else "?"))
	await shot("sanctuary")
	if Progress.owns(Save.data, "outfit_parka"):
		await _scroll_to("Action_outfit_parka")
		await tap_node("Action_outfit_parka")
		await wait(0.4)
		expect(str(Save.data["equipped"]["outfit"]) == "outfit_parka", "an unlocked outfit can be selected")
	await _scroll_to("Action_room_roof")
	await tap_node("Action_room_roof")  # still locked: explains what is missing
	await wait(0.4)
	expect(Progress.owns(Save.data, "room_roof") == (total >= 18), "a room that has not been earned cannot be selected")
	await shot("sanctuary_unlocks")
	App.handle_back()
	await wait_screen("home")
	await wait(0.3)
	await shot("home_end")


func _scroll_to(node_name: String) -> void:
	var target := await wait_for(node_name)
	if target == null:
		return
	var p := target.get_parent()
	while p != null and not (p is ScrollContainer):
		p = p.get_parent()
	if p != null:
		(p as ScrollContainer).ensure_control_visible(target)
		await wait(0.3)
