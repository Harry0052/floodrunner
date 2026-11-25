class_name TowerView
extends Node2D
## Renderer + CameraTracker for a FloodSim: the building cutaway, ledges,
## animals, live wires, the climber and the rising water. Ledges and wires are
## drawn from the same spans the rules use.
##
## The camera follows the climber upwards but can never run ahead of them: the
## climber is kept between 30% and 70% of the screen height.

const WORLD_W := 390.0
const VISIBLE_H := 760.0
const FLOOR_H := 150.0

var sim: FloodSim
var district: Dictionary = {}
var outfit: Dictionary = {}
var view_size: Vector2 = Vector2(390, 844)
var unit: float = 1.0
var cam_y: float = 0.0          ## world y shown at the camera's anchor line
var clock: float = 0.0
var fx: Burst
var draw_pos: Vector2 = Vector2.ZERO
## Where the climber's feet sit on screen when standing still (fraction of the height from the top).
var anchor: float = 0.6

var _world: Node2D
var _water: Node2D
var _leaps: Array[Dictionary] = []
var _shake_left: float = 0.0
var _shake_time: float = 0.3
var _shake_strength: float = 0.0
var _offset: Vector2 = Vector2.ZERO
var _dead_clock: float = 0.0


func _init() -> void:
	_world = Node2D.new()
	_world.name = "World"
	_world.draw.connect(_draw_world)
	add_child(_world)
	fx = Burst.new()
	fx.name = "Fx"
	_world.add_child(fx)
	_water = Node2D.new()
	_water.name = "Water"
	_water.draw.connect(_draw_water)
	add_child(_water)


func setup(p_sim: FloodSim, p_district: Dictionary, p_outfit: Dictionary) -> void:
	sim = p_sim
	district = p_district
	outfit = p_outfit
	draw_pos = sim.pos
	cam_y = sim.pos.y
	_leaps.clear()
	_dead_clock = 0.0
	fx.clear()
	_apply_camera()
	_world.queue_redraw()
	_water.queue_redraw()


func set_view_size(sz: Vector2) -> void:
	view_size = sz
	unit = minf(sz.x / WORLD_W, sz.y / VISIBLE_H)
	_apply_camera()


func world_to_screen(p: Vector2) -> Vector2:
	return _world.position + p * unit


func shake(strength: float, secs: float = 0.3) -> void:
	_shake_strength = strength
	_shake_time = secs
	_shake_left = secs


## The rescued animal leaps from where it sat into the climber's arms.
func leap(kind: String, from: Vector2, coat: Color) -> void:
	_leaps.append({"kind": kind, "from": from, "age": 0.0, "coat": coat})


## Screen y of the water surface (may be below the bottom edge).
func water_screen_y() -> float:
	return world_to_screen(Vector2(0.0, sim.water_y)).y


func update_view(delta: float, alpha: float, prev_pos: Vector2) -> void:
	if sim == null:
		return
	clock += delta
	if sim.dead:
		_dead_clock += delta
	draw_pos = prev_pos.lerp(sim.pos, alpha)
	# CameraTracker: ease towards the climber, then clamp so they can never leave the middle band
	cam_y = lerpf(cam_y, draw_pos.y, 1.0 - exp(-delta * 6.0))
	var band_up := (anchor - 0.3) * view_size.y / unit    # climber may rise this far above the anchor line
	var band_down := (0.7 - anchor) * view_size.y / unit  # or fall this far below it
	cam_y = clampf(cam_y, draw_pos.y - band_down, draw_pos.y + band_up)
	for l in _leaps:
		l["age"] = float(l["age"]) + delta
	while not _leaps.is_empty() and float(_leaps[0]["age"]) > 0.38:
		_leaps.remove_at(0)
	_shake_left = maxf(0.0, _shake_left - delta)
	_offset = Fx.shake_offset(_shake_left, _shake_time, _shake_strength)
	_apply_camera()
	_world.queue_redraw()
	_water.queue_redraw()


func _apply_camera() -> void:
	_world.scale = Vector2(unit, unit)
	_world.position = Vector2(view_size.x * 0.5 - WORLD_W * 0.5 * unit, view_size.y * anchor - cam_y * unit) + _offset
	_water.scale = _world.scale
	_water.position = _world.position


## World y range on screen: [top, bottom].
func visible_range() -> Vector2:
	return Vector2(cam_y - view_size.y * anchor / unit, cam_y + view_size.y * (1.0 - anchor) / unit)


func _pose() -> String:
	if sim.in_water:
		return "wade"
	if not sim.on_ground:
		return "jump" if sim.vel.y < 0.0 else "fall"
	return "run" if absf(sim.vel.x) > 25.0 else "idle"


func _draw_world() -> void:
	if sim == null:
		return
	var d := _world
	var reduced := App.reduced_motion()
	var vis := visible_range()
	var wall := Pal.hex(district.get("wall", "3E5878"))
	var wall_alt := Pal.hex(district.get("wall_alt", "45618A"))
	var trim := Pal.hex(district.get("trim", "FBF4E6"))
	var window := Pal.hex(district.get("window", "FFCB6E"))
	var sky := Pal.hex(district.get("sky", "324B67"))
	var left := float(sim.t["wall_left"])
	var right := float(sim.t["wall_right"])
	var span := maxf(WORLD_W, view_size.x / unit) + 40.0
	var x_out := WORLD_W * 0.5 - span * 0.5

	# sky outside the building, then the cutaway wall
	d.draw_rect(Rect2(x_out, vis.x - 20.0, span, vis.y - vis.x + 40.0), sky)
	d.draw_rect(Rect2(left, vis.x - 20.0, right - left, vis.y - vis.x + 40.0), wall)
	var first_floor := int(floor(-vis.y / FLOOR_H)) - 1
	var last_floor := int(ceil(-vis.x / FLOOR_H)) + 1
	for f in range(first_floor, last_floor + 1):
		var fy := -float(f) * FLOOR_H  # floor line of storey f
		if f % 2 == 0:
			d.draw_rect(Rect2(left, fy - FLOOR_H, right - left, FLOOR_H), wall_alt)
		d.draw_line(Vector2(left, fy), Vector2(right, fy), Draw.darken(wall, 0.25), 3.0)
		# three windows per storey; a seeded few are lit
		for k in 3:
			var wx := left + 46.0 + 110.0 * float(k)
			var lit := ClimbArt._hash(f * 5 + k, 77) < 0.45
			var r := Rect2(wx, fy - 112.0, 50.0, 64.0)
			Draw.rounded_rect(d, r.grow(3.0), Draw.darken(wall, 0.35), 5.0)
			Draw.rounded_rect(d, r, Draw.alpha(window, 0.9) if lit else Draw.darken(wall, 0.18), 3.0)
			d.draw_line(Vector2(r.position.x + 25.0, r.position.y), Vector2(r.position.x + 25.0, r.end.y), Draw.darken(wall, 0.35), 2.5)
			d.draw_line(Vector2(r.position.x, r.position.y + 30.0), Vector2(r.end.x, r.position.y + 30.0), Draw.darken(wall, 0.35), 2.5)
			d.draw_rect(Rect2(r.position.x - 5.0, r.end.y + 3.0, 60.0, 5.0), Draw.darken(wall, 0.3))
	# side walls of the cutaway
	d.draw_rect(Rect2(x_out, vis.x - 20.0, left - x_out, vis.y - vis.x + 40.0), Draw.darken(wall, 0.42))
	d.draw_rect(Rect2(right, vis.x - 20.0, x_out + span - right, vis.y - vis.x + 40.0), Draw.darken(wall, 0.42))
	d.draw_line(Vector2(left, vis.x - 20.0), Vector2(left, vis.y + 20.0), Pal.INK, 4.0)
	d.draw_line(Vector2(right, vis.x - 20.0), Vector2(right, vis.y + 20.0), Pal.INK, 4.0)

	var i0 := maxi(sim.tower.first_index(), sim.tower.index_at(vis.y) - 1)
	var i1 := sim.tower.index_at(vis.x) + 1
	var chunks := sim.tower.window(i0, i1)
	# ladder rails behind stacked rungs
	for c in chunks:
		var platforms: Array = c["platforms"]
		for a in platforms.size():
			var p: Dictionary = platforms[a]
			if str(p["kind"]) != "rung":
				continue
			for b in platforms.size():
				var q: Dictionary = platforms[b]
				if str(q["kind"]) == "rung" and absf(float(q["x0"]) - float(p["x0"])) < 1.0 and float(q["y"]) < float(p["y"]) and float(p["y"]) - float(q["y"]) < 90.0:
					for edge in [float(p["x0"]) + 3.0, float(p["x1"]) - 3.0]:
						d.draw_line(Vector2(edge, float(p["y"]) + 34.0), Vector2(edge, float(q["y"]) - 26.0), Pal.INK, 6.0)
						d.draw_line(Vector2(edge, float(p["y"]) + 34.0), Vector2(edge, float(q["y"]) - 26.0), Draw.darken(Pal.GOLD, 0.25), 3.0)
	for c in chunks:
		for p in c["platforms"]:
			var py := float(p["y"])
			if py < vis.x - 40.0 or py > vis.y + 40.0:
				continue
			var s := TowerGen.span(p, sim.time)
			ClimbArt.ledge(d, str(p["kind"]), s.x, s.y, py, trim, float(p["amp"]) != 0.0)
		for h in c["hazards"]:
			ClimbArt.wire(d, float(h["x0"]), float(h["x1"]), float(h["y"]), clock, reduced)
		for a in c["animals"]:
			var uid := str(a["uid"])
			if sim.rescued.has(uid):
				continue
			var at: Vector2 = a["pos"]
			var info := GameData.animal(str(a["kind"]))
			var coats: Array = info.get("coats", ["F2A65A"])
			var coat := Pal.hex(coats[int(ClimbArt._hash(int(c["i"]) * 3 + int(a["on"]), 5) * coats.size()) % coats.size()])
			if sim.missed.has(uid):
				# floated away on a crate: still fine, just out of reach
				var bob := 0.0 if reduced else sin(clock * 2.0 + at.x) * 2.0
				var raft := Vector2(at.x, sim.water_y - 4.0 + bob)
				Draw.rounded_rect(d, Rect2(raft.x - 15.0, raft.y - 6.0, 30.0, 11.0), Pal.INK, 3.0)
				Draw.rounded_rect(d, Rect2(raft.x - 13.5, raft.y - 4.5, 27.0, 8.0), Pal.WOOD, 2.0)
				ClimbArt.animal(d, raft + Vector2(0, -5), str(a["kind"]), coat, clock, 1, 0.9)
				continue
			var hop := 0.0 if reduced else absf(sin(clock * 5.0 + at.x)) * 3.0
			ClimbArt.animal(d, at + Vector2(0, -hop), str(a["kind"]), coat, clock, -1 if at.x > draw_pos.x else 1)
			# "help!" marker: a gold bubble with a paw, so animals read at a glance
			var bubble := at + Vector2(0, -44.0 - (0.0 if reduced else sin(clock * 4.0) * 2.0))
			d.draw_circle(bubble, 11.5, Pal.INK)
			d.draw_circle(bubble, 9.5, Pal.GOLD)
			ClimbArt.paw_icon(d, bubble + Vector2(0, -1.5), 7.0, Pal.INK)
			Draw.triangle(d, bubble + Vector2(-4, 9), bubble + Vector2(4, 9), bubble + Vector2(0, 15), Pal.INK)

	# animals leaping into the climber's arms
	for l in _leaps:
		var k := float(l["age"]) / 0.38
		var from: Vector2 = l["from"]
		var to := draw_pos + Vector2(0, -22.0)
		var mid := from.lerp(to, k) + Vector2(0, -34.0 * sin(k * PI))
		ClimbArt.animal(d, mid, str(l["kind"]), l["coat"], clock * 2.0, 1 if to.x > from.x else -1, 1.0 - 0.35 * k)

	if not sim.dead:
		ClimbArt.climber(d, draw_pos, sim.facing, outfit, clock, _pose(), sim.rescues(), 1.15)
		if sim.in_water:  # drowning clock above the head: a ring that empties in 1.5 s
			var left_k := clampf(1.0 - sim.submerged / float(sim.t["drown_seconds"]), 0.0, 1.0)
			var c2 := draw_pos + Vector2(0, -62.0)
			d.draw_circle(c2, 13.0, Pal.INK)
			d.draw_arc(c2, 9.0, -PI * 0.5, -PI * 0.5 + TAU * left_k, 24, Pal.DANGER if left_k < 0.5 else Pal.GOLD, 4.5, true)
	elif _dead_clock < 0.6:
		var fade := 1.0 - _dead_clock / 0.6
		d.draw_set_transform(draw_pos + Vector2(0, -18), _dead_clock * 9.0, Vector2(fade, fade))
		ClimbArt.climber(d, Vector2(0, 18), sim.facing, outfit, clock, "fall", 0, 1.15)
		d.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## RisingWater: drawn over everything in the world, translucent, with a moving crest.
func _draw_water() -> void:
	if sim == null:
		return
	var d := _water
	var vis := visible_range()
	var wy := sim.water_y
	if wy > vis.y + 30.0:
		return
	var span := maxf(WORLD_W, view_size.x / unit) + 40.0
	var x0 := WORLD_W * 0.5 - span * 0.5
	var reduced := App.reduced_motion()
	var crest := PackedVector2Array()
	var steps := 26
	for i in steps + 1:
		var x := x0 + span * float(i) / float(steps)
		var wave := 0.0 if reduced else sin(clock * 2.6 + x * 0.045) * 3.5 + sin(clock * 1.7 + x * 0.021) * 2.0
		crest.append(Vector2(x, wy + wave))
	var body := crest.duplicate()
	body.append(Vector2(x0 + span, vis.y + 40.0))
	body.append(Vector2(x0, vis.y + 40.0))
	d.draw_colored_polygon(body, Draw.alpha(Pal.AQUA, 0.62))
	d.draw_rect(Rect2(x0, wy + 46.0, span, maxf(0.0, vis.y + 40.0 - wy - 46.0)), Draw.alpha(Pal.WATER_DEEP, 0.45))
	d.draw_polyline(crest, Draw.alpha(Pal.CREAM, 0.9), 4.0, true)
	var lower := PackedVector2Array()
	for p in crest:
		lower.append(p + Vector2(0, 9.0))
	d.draw_polyline(lower, Draw.alpha(Pal.CREAM, 0.35), 2.5, true)
	for k in 7:  # a few bubbles of foam riding the crest
		var fx_x := x0 + fposmod(float(k) * 71.0 + (0.0 if reduced else clock * 12.0), span)
		d.draw_circle(Vector2(fx_x, wy + 3.0 + (0.0 if reduced else sin(clock * 3.0 + float(k)) * 2.0)), 2.6, Draw.alpha(Pal.CREAM, 0.8))
