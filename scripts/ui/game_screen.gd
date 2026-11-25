extends Screen
## The run itself: owns the RunSession, turns touches (and keys) into move /
## jump, steps the simulation at a fixed 60 Hz and turns its events into
## sound, particles and HUD feedback. No game rules live here.
##
## Touch layout: the left half of the screen moves (the two arrow buttons, or
## a drag anywhere else on that half), the right half jumps (hold for a higher
## jump). Keyboard: arrows / A D to move, space / W / up to jump.

const STICK_DEAD := 8.0
const STICK_FULL := 34.0
const REASON_TEXT := {"water": "SWEPT AWAY", "wire": "ZAPPED"}

var session: RunSession
var sim: FloodSim
var view: TowerView
var hud: GameHud
var coach: Coach
var clock: SimClock = SimClock.new()
## When true the reference climber plays (demo / play-test bot).
var autoplay: bool = false

var _bot: ClimbAutopilot
var _prev_pos: Vector2 = Vector2.ZERO
var _move_touch: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _move_at: Vector2 = Vector2.ZERO
var _move_buttons: bool = false
var _jump_touches: Dictionary = {}
var _key_dir: float = 0.0
var _tutorial: bool = false
var _moved: bool = false
var _jumped: bool = false
var _over: bool = false
var _over_left: float = 0.0
var _started: bool = false
var _intro: KitModal
var _hint_text: String = ""
var _hint_left: float = 0.0
var _results_sent: bool = false
var _flash: ColorRect
var _warned: bool = false


func _enter() -> void:
	GameData.ensure_loaded()
	var want_resume := bool(screen_args.get("resume", false)) and Progress.has_resumable_session(Save.data)
	_tutorial = not bool(Save.data["tutorial_complete"]) and not want_resume
	session = RunSession.resume(Save.data) if want_resume else RunSession.start_new(Save.data, _tutorial)
	sim = session.sim
	Save.commit()
	_bot = ClimbAutopilot.new(sim)
	_prev_pos = sim.pos

	view = TowerView.new()
	view.name = "TowerView"
	add_child(view)
	view.setup(sim, Progress.find_item(session.district), Progress.equipped_item(Save.data, "outfit"))

	_flash = ColorRect.new()
	_flash.name = "Flash"
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Draw.alpha(Pal.GOLD, 0.0)
	add_child(_flash)

	hud = GameHud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.pause_pressed.connect(func() -> void: App.pause())
	coach = Coach.new()
	coach.name = "Coach"
	add_child(coach)
	get_viewport().size_changed.connect(_on_resized)
	App.paused_changed.connect(_on_paused_changed)
	_on_resized()
	hud.refresh(sim, view.water_screen_y())

	Audio.play_music("theme")
	App.set_state("TUTORIAL" if _tutorial else "PLAYING")
	if _tutorial and not bool(screen_args.get("skip_intro", false)):
		_show_intro()
	else:
		_started = true
		if session.resumed:
			hud.banner("CLIMB RESUMED", Pal.AQUA)


func _on_resized() -> void:
	if view == null:
		return
	view.set_view_size(size if size.x > 0.0 else App.viewport_size())
	view.update_view(0.0, 1.0, sim.pos)


func _on_paused_changed(paused: bool) -> void:
	if paused:
		_save_checkpoint()
	elif sim != null:
		sim.assist = bool(Save.setting("jump_assist", true))  # may have been changed in Settings
	_drop_touches()  # fingers lifted while the pause menu was open must not keep running or jumping


## The short onboarding card shown before the very first run.
func _show_intro() -> void:
	_intro = KitModal.new("The water is rising", true, 340.0)
	_intro.name = "IntroModal"
	for line in [["arrow_right", "Hold the arrows to move"], ["arrow_up", "TAP the right side to jump"], ["heart", "Touch stranded pets to rescue them"]]:
		var row := UI.hbox(14)
		var ic := KitIcon.new(str(line[0]), Pal.GOLD, 30)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
		var text := UI.label(str(line[1]), 18, Pal.CREAM, true, HORIZONTAL_ALIGNMENT_LEFT)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # wrap inside the card on narrow phones
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		_intro.add(row)
	_intro.add_button("Let's go", "primary", "go")
	App.push_modal(_intro)
	_intro.closed.connect(func(_r: String) -> void:
		_intro = null
		_started = true)
	var auto := create_tween()  # bound to this screen, so it cannot fire after the screen is gone
	auto.tween_interval(3.5)
	auto.tween_callback(func() -> void:
		if _intro != null and is_instance_valid(_intro):
			_intro.close("timeout"))


# ---- input -----------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if not _started or _over or autoplay or sim == null:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.x >= size.x * 0.5:
				_jump_touches[touch.index] = true
				sim.press_jump()
				_jumped = true
			elif _move_touch < 0:
				_move_touch = touch.index
				_move_origin = touch.position
				_move_buttons = hud.left_button().grow(10.0).has_point(touch.position) or hud.right_button().grow(10.0).has_point(touch.position)
				_steer(touch.position)
		else:
			if _jump_touches.has(touch.index):
				_jump_touches.erase(touch.index)
				if _jump_touches.is_empty():
					sim.release_jump()
			elif touch.index == _move_touch:
				_move_touch = -1
				sim.set_move(_key_dir)
		_sync_hud()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _move_touch:
			_steer(drag.position)
			_sync_hud()
	elif event is InputEventKey and not (event as InputEventKey).echo:
		_keys()


func _steer(at: Vector2) -> void:
	_move_at = at
	var dir := 0.0
	if _move_buttons:  # on the arrows: whichever one the thumb is over
		dir = -1.0 if at.x < (hud.left_button().end.x + hud.right_button().position.x) * 0.5 else 1.0
	else:
		var dx := at.x - _move_origin.x
		if absf(dx) > STICK_DEAD:
			dir = clampf(dx / STICK_FULL, -1.0, 1.0)
	if absf(dir) > 0.3:
		_moved = true
	sim.set_move(dir)


func _keys() -> void:
	var dir := 0.0
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		dir -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		dir += 1.0
	_key_dir = dir
	if _move_touch < 0:
		sim.set_move(dir)
	if absf(dir) > 0.3:
		_moved = true
	var want := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)
	if want and not _jump_touches.has(-1):
		_jump_touches[-1] = true
		sim.press_jump()
		_jumped = true
	elif not want and _jump_touches.has(-1):
		_jump_touches.erase(-1)
		if _jump_touches.is_empty():
			sim.release_jump()
	_sync_hud()


func _sync_hud() -> void:
	hud.set_input(sim.move, not _jump_touches.is_empty(), _move_touch >= 0 and not _move_buttons, _move_origin, _move_at)


func _drop_touches() -> void:
	_move_touch = -1
	_jump_touches.clear()
	_key_dir = 0.0
	if sim != null and not autoplay:
		sim.set_move(0.0)
		sim.release_jump()
	if hud != null and sim != null:
		_sync_hud()


func on_back() -> bool:
	return false  # default handling: dialogs close first, otherwise App pauses the run


# ---- frame loop -------------------------------------------------------------------
func _process(delta: float) -> void:
	if sim == null:
		return
	if _over:
		_over_left -= delta
		view.update_view(delta, 1.0, sim.pos)
		if _over_left <= 0.0:
			_after_death()
		return
	if _started:
		var steps := clock.advance(delta)
		for i in steps:
			if autoplay:
				_bot.act()
			_prev_pos = sim.pos
			sim.step()
			_drain_events()
			if sim.dead:
				break
		if steps > 0 and not sim.dead and not _tutorial and session.maybe_checkpoint(Save.data):
			Save.commit()
	view.update_view(delta, clock.alpha() if _started else 1.0, _prev_pos)
	hud.refresh(sim, view.water_screen_y())
	if autoplay:
		hud.set_input(sim.move, sim.jump_held, false, Vector2.ZERO, Vector2.ZERO)
	_update_coach(delta)


func _drain_events() -> void:
	if sim.events.is_empty():
		return
	var events := sim.events.duplicate()
	sim.events.clear()
	for e in events:
		_on_event(e)


func _on_event(e: Dictionary) -> void:
	var at: Vector2 = e["pos"]
	var screen := view.world_to_screen(at)
	var reduced := App.reduced_motion()
	match str(e["type"]):
		"jump":
			Audio.play("jump", -6.0, 1.0, 0.05)
		"land":
			if float(e["speed"]) > 380.0:
				Audio.play("land", -8.0, 1.0, 0.05)
				view.fx.dust(at, Draw.alpha(Pal.CREAM, 0.6), 5)
		"rescue":
			# the signature moment: the animal leaps into the climber's arms
			var kind := str(e["kind"])
			var coats: Array = GameData.animal(kind).get("coats", ["F2A65A"])
			view.leap(kind, e["at"], Pal.hex(coats[int(e["count"]) % coats.size()]))
			Audio.play("rescue_" + kind)
			Audio.play("rescue", -4.0)
			App.haptic(28)
			hud.pop(view.world_to_screen(e["at"]) + Vector2(0, -60), "RESCUED  +%d" % int(sim.t["score_per_rescue"]), Pal.GOLD, 22.0)
			view.fx.emit(e["at"] + Vector2(0, -14), 8, [Pal.DANGER, Pal.GOLD], 90.0, 0.7, -60.0, Burst.Shape.CIRCLE, 4.0)
			if not _tutorial and session.maybe_checkpoint(Save.data):
				Save.commit()
		"missed":
			Audio.play("missed", -6.0)
			hud.pop(view.world_to_screen(e["at"]) + Vector2(0, -50), "Floated away", Pal.TEXT_DIM, 16.0)
		"section":
			Audio.play("section")
			if _tutorial:
				_tutorial = false
				session.end_tutorial()
				Save.data["tutorial_complete"] = true
				App.set_state("PLAYING")
				coach.hide_hint()
				hud.banner("KEEP CLIMBING!", Pal.MINT)
			else:
				hud.banner("%d m" % (int(e["index"]) * int(float(sim.t["chunk_height"]) / float(sim.t["px_per_meter"]))), Pal.CREAM)
			if session.maybe_checkpoint(Save.data):
				Save.commit()
		"splash":
			Audio.play("splash")
			App.haptic(20)
			view.fx.emit(Vector2(at.x, sim.water_y), 10, [Pal.AQUA, Pal.CREAM], 150.0, 0.5, 500.0, Burst.Shape.CIRCLE, 4.0, PI, -PI * 0.5)
			if not _warned:
				_warned = true
				_show_hint("In the water! Jump out within 1.5 seconds", 2.5)
		"die":
			_on_death(str(e["reason"]))


func _flash_screen(color: Color, alpha: float, secs: float) -> void:
	_flash.color = Draw.alpha(color, alpha)
	var tw := _flash.create_tween()
	tw.tween_property(_flash, "color:a", 0.0, secs)


func _save_checkpoint() -> void:
	if session != null and not session.is_finished() and not sim.dead and not _tutorial:
		Progress.checkpoint(Save.data, session.run_id, sim.checkpoint())
		Save.commit()


func _on_death(reason: String) -> void:
	_drop_touches()
	Engine.time_scale = 1.0
	Audio.play("die_" + reason)
	App.haptic(60)
	coach.hide_hint()
	hud.banner(str(REASON_TEXT.get(reason, "RUN OVER")), Pal.DANGER)
	if reason == "wire":
		view.fx.emit(sim.pos + Vector2(0, -16), 18, [Pal.GOLD, Pal.AQUA, Pal.CREAM], 240.0, 0.5, 300.0, Burst.Shape.STAR, 5.0)
		if not App.reduced_motion():
			view.shake(9.0, 0.35)
			_flash_screen(Pal.GOLD, 0.35, 0.4)
	_over = true
	_over_left = 0.9 if _tutorial else 1.2


func _after_death() -> void:
	if _tutorial:  # no game over while learning: back to the last safe ledge, water pushed down
		_over = false
		sim.revive()
		sim.events.clear()
		_prev_pos = sim.pos
		view.setup(sim, view.district, view.outfit)
		clock.reset()
		_show_hint("No harm done - have another go", 2.4)
		return
	if _results_sent:
		return
	_results_sent = true
	var summary := session.summary()
	var banked := session.finish(Save.data)
	Save.flush()
	App.set_state("RESULTS")
	App.go("results", {"summary": summary, "banked": banked})


## Pause-menu actions (see main.gd for the menu itself).
func restart() -> void:
	if _results_sent:
		return
	_results_sent = true
	session.finish(Save.data)
	Save.flush()
	App.go("game", {})


func leave_to_home() -> void:
	_save_checkpoint()
	Save.flush()
	App.go("home")


# ---- tutorial / hints ----------------------------------------------------------------
func _show_hint(text: String, secs: float) -> void:
	_hint_text = text
	_hint_left = secs


func _update_coach(delta: float) -> void:
	# hints sit just above the touch controls, below the climber
	var anchor := Vector2(size.x * 0.5, hud.jump_button().position.y - 6.0)
	_hint_left = maxf(0.0, _hint_left - delta)
	if _hint_left > 0.0:
		coach.show_hint(_hint_text, anchor, "none")
		return
	if _tutorial and _started and not sim.dead:
		if not _moved:
			coach.show_hint("Hold the arrows to move left and right", anchor, "none")
			return
		if not _jumped:
			coach.show_hint("TAP the right side to jump. Hold it to jump higher", anchor, "none")
			return
		if sim.rescues() == 0 and sim.missed.is_empty():
			coach.show_hint("Climb to the cat and touch it to rescue it", anchor, "none")
			return
		coach.show_hint("The water is rising. Keep climbing!", anchor, "none")
		return
	coach.hide_hint()
