class_name ClimbArt
extends RefCounted
## Original art drawn from shapes: the climber, the animals, ledges, live
## wires and small icons. Positions are feet positions; y grows downwards.


static func _hash(a: int, b: int) -> float:
	var h: int = (a * 374761393 + b * 668265263 + 1013904223) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	return float((h ^ (h >> 16)) & 0xFFFF) / 65536.0


## The climber in a rain slicker. pose: idle | run | jump | fall | wade.
static func climber(ci: CanvasItem, feet: Vector2, facing: int, outfit: Dictionary, clock: float, pose: String, carried: int = 0, scale: float = 1.0) -> void:
	var coat := Pal.hex(outfit.get("coat", "FFCB6E"))
	var hat := Pal.hex(outfit.get("hat", "FFCB6E"))
	var boots := Pal.hex(outfit.get("boots", "324B67"))
	var skin := Color("F2C7A0")
	var stride := sin(clock * 16.0) if pose == "run" else (sin(clock * 9.0) * 0.6 if pose == "wade" else 0.0)
	var lift := -3.0 if pose == "jump" else (2.0 if pose == "fall" else 0.0)
	ci.draw_set_transform(feet, 0.0, Vector2(scale * float(facing), scale))
	# legs + boots
	for side in [-1.0, 1.0]:
		var foot := Vector2(side * 4.0 + side * stride * 4.0, -2.0 + (lift if side > 0.0 else -lift * 0.5))
		ci.draw_line(Vector2(side * 3.0, -11.0), foot + Vector2(0, -3), Pal.INK, 6.5)
		ci.draw_line(Vector2(side * 3.0, -11.0), foot + Vector2(0, -3), Draw.darken(coat, 0.35), 3.5)
		Draw.rounded_rect(ci, Rect2(foot.x - 4.5, foot.y - 5.0, 10.0, 7.0), Pal.INK, 3.0)
		Draw.rounded_rect(ci, Rect2(foot.x - 3.2, foot.y - 4.0, 7.6, 4.6), boots, 2.0)
	# a backpack the rescued animals ride in
	if carried > 0:
		Draw.rounded_rect(ci, Rect2(-15.0, -25.0, 9.0, 14.0), Pal.INK, 3.0)
		Draw.rounded_rect(ci, Rect2(-13.8, -23.8, 6.6, 11.6), Pal.WOOD, 2.0)
	# coat
	var body := PackedVector2Array([Vector2(-8, -10), Vector2(-7, -24), Vector2(0, -27), Vector2(7, -24), Vector2(9, -10)])
	var outline := PackedVector2Array([Vector2(-10, -8.5), Vector2(-9, -25), Vector2(0, -29), Vector2(9, -25), Vector2(11, -8.5)])
	ci.draw_colored_polygon(outline, Pal.INK)
	ci.draw_colored_polygon(body, coat)
	ci.draw_line(Vector2(1.5, -25), Vector2(1.5, -11), Draw.darken(coat, 0.2), 1.6)
	# arms
	var arm_y := -19.0
	var reach := Vector2(9.0 + stride * 3.0, -14.0 + stride * 2.0)
	if pose == "jump":
		reach = Vector2(10.0, -30.0)
	elif pose == "fall":
		reach = Vector2(12.0, -24.0)
	ci.draw_line(Vector2(5.0, arm_y), reach, Pal.INK, 6.0)
	ci.draw_line(Vector2(5.0, arm_y), reach, coat, 3.4)
	ci.draw_circle(reach, 2.6, skin)
	# head + rain hat
	ci.draw_circle(Vector2(1.0, -32.0), 7.6, Pal.INK)
	ci.draw_circle(Vector2(1.0, -32.0), 6.2, skin)
	ci.draw_circle(Vector2(4.2, -32.6), 1.2, Pal.INK)
	var brim := PackedVector2Array([Vector2(-9.5, -34.0), Vector2(11.5, -34.0), Vector2(7.0, -37.5), Vector2(-5.0, -37.5)])
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-11.5, -32.6), Vector2(13.5, -32.6), Vector2(8.0, -39.5), Vector2(-6.0, -39.5)]), Pal.INK)
	ci.draw_colored_polygon(brim, hat)
	Draw.rounded_rect(ci, Rect2(-5.5, -42.5, 12.0, 6.5), Pal.INK, 3.0)
	Draw.rounded_rect(ci, Rect2(-4.2, -41.4, 9.4, 4.6), hat, 2.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# passengers peeking out of the backpack (drawn unflipped so faces stay readable)
	for k in mini(carried, 3):
		var at := feet + Vector2(-11.0 * float(facing) * scale, (-27.0 - 6.0 * float(k)) * scale)
		ci.draw_circle(at, 4.6 * scale, Pal.INK)
		ci.draw_circle(at, 3.4 * scale, Color("F2A65A") if k % 2 == 0 else Color("C98B5B"))
		ci.draw_circle(at + Vector2(1.2 * float(facing), -0.6) * scale, 0.8 * scale, Pal.INK)


## A sitting cat or dog. `coat` picks its colour; `wag` animates tail and ears.
static func animal(ci: CanvasItem, feet: Vector2, kind: String, coat: Color, clock: float, facing: int = 1, scale: float = 1.0, asleep: bool = false) -> void:
	var wag := sin(clock * 9.0)
	var dark := Draw.darken(coat, 0.25)
	ci.draw_set_transform(feet, 0.0, Vector2(scale * float(facing), scale))
	Draw.ellipse(ci, Vector2(0, -1.0), Vector2(11.0, 3.0), Draw.alpha(Pal.INK, 0.25), 14)
	if kind == "cat":
		# tail, body, head with pointed ears
		var tip := Vector2(-13.0 + wag * 2.0, -16.0 if not asleep else -3.0)
		ci.draw_polyline(PackedVector2Array([Vector2(-7, -4), Vector2(-12, -8), tip]), Pal.INK, 5.5, true)
		ci.draw_polyline(PackedVector2Array([Vector2(-7, -4), Vector2(-12, -8), tip]), coat, 3.0, true)
		Draw.ellipse(ci, Vector2(0, -8.0), Vector2(9.5, 9.0), Pal.INK, 18)
		Draw.ellipse(ci, Vector2(0, -8.0), Vector2(8.0, 7.6), coat, 18)
		var head := Vector2(4.0, -17.0 if not asleep else -9.0)
		Draw.triangle(ci, head + Vector2(-7.5, -3), head + Vector2(-5, -11.5), head + Vector2(-1, -5), Pal.INK)
		Draw.triangle(ci, head + Vector2(7.5, -3), head + Vector2(5, -11.5), head + Vector2(1, -5), Pal.INK)
		ci.draw_circle(head, 7.6, Pal.INK)
		ci.draw_circle(head, 6.3, coat)
		Draw.triangle(ci, head + Vector2(-6, -3.5), head + Vector2(-4.6, -8.5), head + Vector2(-2, -4.5), dark)
		Draw.triangle(ci, head + Vector2(6, -3.5), head + Vector2(4.6, -8.5), head + Vector2(2, -4.5), dark)
		_face(ci, head, asleep)
	else:
		var tail := Vector2(-12.0, -14.0 + wag * 3.0) if not asleep else Vector2(-13.0, -4.0)
		ci.draw_line(Vector2(-7, -6), tail, Pal.INK, 5.5, true)
		ci.draw_line(Vector2(-7, -6), tail, coat, 3.0, true)
		Draw.ellipse(ci, Vector2(0, -8.0), Vector2(10.0, 9.0), Pal.INK, 18)
		Draw.ellipse(ci, Vector2(0, -8.0), Vector2(8.5, 7.6), coat, 18)
		var head2 := Vector2(4.5, -17.0 if not asleep else -9.0)
		ci.draw_circle(head2, 7.8, Pal.INK)
		ci.draw_circle(head2, 6.5, coat)
		# floppy ears and a muzzle
		Draw.ellipse(ci, head2 + Vector2(-6.5, -1.0 + wag * 0.6), Vector2(3.2, 6.0), Pal.INK, 12)
		Draw.ellipse(ci, head2 + Vector2(-6.5, -1.0 + wag * 0.6), Vector2(2.1, 4.8), dark, 12)
		Draw.ellipse(ci, head2 + Vector2(6.0, -1.5), Vector2(3.0, 5.4), Pal.INK, 12)
		Draw.ellipse(ci, head2 + Vector2(6.0, -1.5), Vector2(1.9, 4.2), dark, 12)
		Draw.ellipse(ci, head2 + Vector2(2.5, 2.4), Vector2(3.6, 2.8), Draw.lighten(coat, 0.35), 10)
		_face(ci, head2, asleep)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _face(ci: CanvasItem, head: Vector2, asleep: bool) -> void:
	if asleep:
		ci.draw_line(head + Vector2(-3.4, -0.6), head + Vector2(-1.0, -0.6), Pal.INK, 1.3)
		ci.draw_line(head + Vector2(1.6, -0.6), head + Vector2(4.0, -0.6), Pal.INK, 1.3)
	else:
		ci.draw_circle(head + Vector2(-2.2, -1.0), 1.25, Pal.INK)
		ci.draw_circle(head + Vector2(2.8, -1.0), 1.25, Pal.INK)
	ci.draw_circle(head + Vector2(0.5, 1.8), 1.0, Color("E07A7A"))


## One ledge. kind: floor | balcony | awning | ledge | rung | plank. `x0..x1` is its current span.
static func ledge(ci: CanvasItem, kind: String, x0: float, x1: float, y: float, trim: Color, slides: bool = false) -> void:
	var w := x1 - x0
	match kind:
		"floor":
			Draw.rounded_rect(ci, Rect2(x0 - 2.0, y - 1.0, w + 4.0, 14.0), Pal.INK, 3.0)
			ci.draw_rect(Rect2(x0, y, w, 5.0), trim)
			ci.draw_rect(Rect2(x0, y + 5.0, w, 6.0), Draw.darken(trim, 0.22))
		"balcony":
			Draw.rounded_rect(ci, Rect2(x0 - 2.0, y - 1.0, w + 4.0, 11.0), Pal.INK, 3.0)
			ci.draw_rect(Rect2(x0, y, w, 4.5), trim)
			ci.draw_rect(Rect2(x0, y + 4.5, w, 4.0), Draw.darken(trim, 0.25))
			# railing below the slab edge reads as a balcony front
			var bx := x0 + 6.0
			while bx < x1 - 4.0:
				ci.draw_line(Vector2(bx, y + 9.0), Vector2(bx, y + 20.0), Pal.INK, 2.0)
				bx += 12.0
			ci.draw_line(Vector2(x0 + 3.0, y + 20.0), Vector2(x1 - 3.0, y + 20.0), Pal.INK, 2.6)
		"awning":
			Draw.rounded_rect(ci, Rect2(x0 - 2.0, y - 1.0, w + 4.0, 7.0), Pal.INK, 3.0)
			ci.draw_rect(Rect2(x0, y, w, 4.5), trim)
			var sx := x0
			var k := 0
			while sx < x1 - 0.5:
				var sw := minf(14.0, x1 - sx)
				var col := Pal.GOLD if k % 2 == 0 else Pal.CREAM
				ci.draw_colored_polygon(PackedVector2Array([Vector2(sx, y + 5.0), Vector2(sx + sw, y + 5.0), Vector2(sx + sw, y + 13.0), Vector2(sx + sw * 0.5, y + 17.0), Vector2(sx, y + 13.0)]), col)
				sx += 14.0
				k += 1
			ci.draw_line(Vector2(x0, y + 5.0), Vector2(x1, y + 5.0), Pal.INK, 1.5)
		"rung":
			ci.draw_line(Vector2(x0 - 2.0, y + 3.0), Vector2(x1 + 2.0, y + 3.0), Pal.INK, 8.0)
			ci.draw_line(Vector2(x0, y + 3.0), Vector2(x1, y + 3.0), Pal.GOLD, 4.5)
		"plank":
			Draw.rounded_rect(ci, Rect2(x0 - 2.0, y - 1.0, w + 4.0, 11.0), Pal.INK, 3.0)
			ci.draw_rect(Rect2(x0, y, w, 8.0), Pal.WOOD)
			ci.draw_line(Vector2(x0, y + 4.0), Vector2(x1, y + 4.0), Draw.darken(Pal.WOOD, 0.2), 1.5)
			if slides:  # arrows on the ends: this one moves
				for side in [-1.0, 1.0]:
					var tip := Vector2(x0 - 9.0, y + 4.0) if side < 0.0 else Vector2(x1 + 9.0, y + 4.0)
					Draw.triangle(ci, tip, tip + Vector2(-side * 8.0, -6.0), tip + Vector2(-side * 8.0, 6.0), Pal.GOLD)
		_:
			Draw.rounded_rect(ci, Rect2(x0 - 2.0, y - 1.0, w + 4.0, 15.0), Pal.INK, 4.0)
			Draw.rounded_rect(ci, Rect2(x0, y, w, 12.0), Draw.darken(trim, 0.12), 3.0)
			ci.draw_rect(Rect2(x0, y, w, 4.0), trim)
			var vx := x0 + 10.0
			while vx < x1 - 6.0:
				ci.draw_line(Vector2(vx, y + 6.0), Vector2(vx, y + 10.5), Draw.darken(trim, 0.4), 1.6)
				vx += 9.0


## A live wire lying on a ledge: striped warning strip, a bolt sign and sparks.
static func wire(ci: CanvasItem, x0: float, x1: float, y: float, clock: float, reduced: bool) -> void:
	var x := x0
	var k := 0
	ci.draw_rect(Rect2(x0 - 1.0, y - 7.0, x1 - x0 + 2.0, 8.0), Pal.INK)
	while x < x1 - 0.5:
		var w := minf(8.0, x1 - x)
		ci.draw_rect(Rect2(x, y - 6.0, w, 6.0), Pal.GOLD if k % 2 == 0 else Pal.INK)
		x += 8.0
		k += 1
	var mid := Vector2((x0 + x1) * 0.5, y - 20.0)
	Draw.triangle(ci, mid + Vector2(0, -13), mid + Vector2(-12, 9), mid + Vector2(12, 9), Pal.INK)
	Draw.triangle(ci, mid + Vector2(0, -9), mid + Vector2(-8.5, 6.5), mid + Vector2(8.5, 6.5), Pal.GOLD)
	ci.draw_polyline(PackedVector2Array([mid + Vector2(1.5, -5), mid + Vector2(-2.5, 0.5), mid + Vector2(1.5, 0.5), mid + Vector2(-1.5, 5)]), Pal.INK, 2.0, true)
	var phase := 0.0 if reduced else floorf(clock * 12.0)
	for s in 3:
		var sx := lerpf(x0 + 4.0, x1 - 4.0, _hash(int(phase) + s * 7, int(x0)))
		var sy := y - 7.0 - 4.0 * _hash(int(phase) + s * 3, 11)
		ci.draw_polyline(PackedVector2Array([Vector2(sx - 4, sy), Vector2(sx - 1, sy - 5), Vector2(sx + 1, sy - 1), Vector2(sx + 4, sy - 6)]), Pal.AQUA, 1.8, true)


static func paw_icon(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	Draw.ellipse(ci, c + Vector2(0, r * 0.3), Vector2(r * 0.55, r * 0.45), color, 14)
	for k in 4:
		var a := -PI * 0.85 + PI * 0.7 * float(k) / 3.0
		ci.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.72 + Vector2(0, r * 0.25), r * 0.2, color)


static func wave_icon(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	for row in 2:
		var y := c.y - r * 0.25 + r * 0.55 * float(row)
		var pts := PackedVector2Array()
		for i in 9:
			var k := float(i) / 8.0
			pts.append(Vector2(c.x - r + 2.0 * r * k, y + sin(k * TAU * 1.5) * r * 0.22))
		ci.draw_polyline(pts, color, maxf(1.8, r * 0.2), true)
