class_name GameHud
extends Control
## In-run HUD: height and pause on top, rescues and the water gauge under
## them, warning arrows at the bottom when the water is close but off screen,
## and the touch controls (they only show where to press; the game screen
## reads the touches).

signal pause_pressed

var _height: Label
var _rescues: Control
var _water: Control
var _pause: KitButton
var _float_host: Control
var _controls: Control

var rescued: int = 0
var gap_m: float = 0.0
var in_water: bool = false
var water_on_screen: bool = false
var move_dir: float = 0.0
var jump_down: bool = false
var stick_on: bool = false
var stick_origin: Vector2 = Vector2.ZERO
var stick_pos: Vector2 = Vector2.ZERO
var show_controls: bool = true
var _clock: float = 0.0
var _last_height: int = -1
var _recent: Array[Dictionary] = []


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_controls = Control.new()
	_controls.name = "TouchControls"
	_controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls.draw.connect(_draw_controls)
	add_child(_controls)
	_float_host = Control.new()
	_float_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_float_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_float_host)

	var safe := UI.safe_area(12.0, 560.0)
	add_child(safe)
	var col := UI.vbox(4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(col)
	var top := UI.hbox(8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	_height = UI.title("0 m", 38, Pal.CREAM)
	_height.name = "HeightLabel"
	_height.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_outline(_height)
	top.add_child(_height)
	top.add_child(UI.spacer(true))
	_pause = UI.icon_button("pause", 52.0, "secondary")
	_pause.name = "PauseButton"
	_pause.pressed.connect(func() -> void: pause_pressed.emit())
	top.add_child(_pause)

	var row := UI.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	_rescues = Control.new()
	_rescues.name = "RescueBadge"
	_rescues.custom_minimum_size = Vector2(62.0 + 14.0 * UI.text_scale, 32)
	_rescues.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rescues.draw.connect(_draw_rescues)
	row.add_child(_rescues)
	row.add_child(UI.spacer(true))
	_water = Control.new()
	_water.name = "WaterGauge"
	_water.custom_minimum_size = Vector2(108.0 * UI.text_scale + 30.0, 32)
	_water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_water.draw.connect(_draw_water)
	row.add_child(_water)


func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Draw.alpha(Pal.INK, 0.9))
	l.add_theme_constant_override("outline_size", 8)


func _process(delta: float) -> void:
	_clock += delta
	if (gap_m < 5.0 or in_water) and not App.reduced_motion():
		_water.queue_redraw()
		_controls.queue_redraw()


func refresh(sim: FloodSim, water_screen_y: float) -> void:
	if sim.height_m != _last_height:
		_last_height = sim.height_m
		_height.text = "%d m" % sim.height_m
	if rescued != sim.rescues():
		rescued = sim.rescues()
		Fx.punch(_rescues, 0.2, 0.25)
		_rescues.queue_redraw()
	var gap := maxf(0.0, sim.water_gap()) / float(sim.t["px_per_meter"])
	var on_screen := water_screen_y < size.y
	if absf(gap - gap_m) > 0.05 or in_water != sim.in_water or on_screen != water_on_screen:
		gap_m = gap
		in_water = sim.in_water
		water_on_screen = on_screen
		_water.queue_redraw()
		_controls.queue_redraw()


## Called by the game screen so the drawn controls light up under the thumbs.
func set_input(dir: float, jumping: bool, p_stick_on: bool, origin: Vector2, at: Vector2) -> void:
	if is_equal_approx(dir, move_dir) and jumping == jump_down and p_stick_on == stick_on and at == stick_pos:
		return
	move_dir = dir
	jump_down = jumping
	stick_on = p_stick_on
	stick_origin = origin
	stick_pos = at
	_controls.queue_redraw()


## Rects of the drawn buttons (the game screen uses them to place hints and read arrow presses).
func left_button() -> Rect2:
	var m := App.safe_margins()
	return Rect2(18.0 + float(m.get("left", 0.0)), size.y - 96.0 - float(m.get("bottom", 0.0)), 76.0, 76.0)


func right_button() -> Rect2:
	var l := left_button()
	return Rect2(l.end.x + 10.0, l.position.y, 76.0, 76.0)


func jump_button() -> Rect2:
	var m := App.safe_margins()
	return Rect2(size.x - 18.0 - 92.0 - float(m.get("right", 0.0)), size.y - 104.0 - float(m.get("bottom", 0.0)), 92.0, 92.0)


func pop(screen_pos: Vector2, text: String, color: Color, size_px: float = 22.0) -> void:
	var sz := App.viewport_size()
	var now := Time.get_ticks_msec()
	var p := Vector2(clampf(screen_pos.x, 96.0, sz.x - 96.0), clampf(screen_pos.y, 170.0, sz.y - 150.0))
	_recent = _recent.filter(func(r: Dictionary) -> bool: return now - int(r["msec"]) < 700)
	var moved := true
	while moved:
		moved = false
		for r in _recent:
			var other: Vector2 = r["pos"]
			if absf(other.x - p.x) < 200.0 and absf(other.y - p.y) < 32.0:
				p.y = other.y - 32.0
				moved = true
	p.y = maxf(p.y, 170.0)
	_recent.append({"pos": p, "msec": now})
	Fx.float_text(_float_host, p, text, color, size_px)


func banner(text: String, color: Color) -> void:
	var sz := App.viewport_size()
	Fx.float_text(_float_host, Vector2(sz.x * 0.5, sz.y * 0.28), text, color, 30.0, 30.0)


func _draw_rescues() -> void:
	var w := _rescues.size.x
	Draw.rounded_rect(_rescues, Rect2(0, 0, w, 32), Draw.alpha(Pal.INK, 0.75), 16.0)
	ClimbArt.paw_icon(_rescues, Vector2(19, 15), 11.0, Pal.GOLD)
	if UI.font_bold != null:
		_rescues.draw_string(UI.font_bold, Vector2(36, 23), str(rescued), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(19), Pal.CREAM)


## Distance to the water: a wave symbol, the number and a down arrow - readable without colour.
func _draw_water() -> void:
	var w := _water.size.x
	var danger := gap_m < 5.0 or in_water
	var pulse := 1.0
	if danger and not App.reduced_motion():
		pulse = 0.7 + 0.3 * sin(_clock * 10.0)
	Draw.rounded_rect(_water, Rect2(0, 0, w, 32), Draw.alpha(Pal.DANGER if danger else Pal.INK, 0.9 * pulse if danger else 0.75), 16.0)
	ClimbArt.wave_icon(_water, Vector2(19, 16), 10.0, Pal.CREAM if danger else Pal.AQUA)
	if UI.font_bold != null:
		var text := "IN WATER!" if in_water else "%d m below" % int(ceil(gap_m))
		_water.draw_string(UI.font_bold, Vector2(36, 22), text, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(15), Pal.CREAM)


func _draw_controls() -> void:
	var c := _controls
	# water warning arrows: the water is close but still below the bottom of the screen
	if gap_m < 7.0 and not water_on_screen and not in_water:
		var bob := 0.0 if App.reduced_motion() else fposmod(_clock * 1.6, 1.0) * 10.0
		for k in 3:
			var cx := size.x * 0.5 + (float(k) - 1.0) * 44.0
			var cy := size.y - 150.0 + bob
			c.draw_polyline(PackedVector2Array([Vector2(cx - 13, cy - 8), Vector2(cx, cy + 6), Vector2(cx + 13, cy - 8)]), Pal.INK, 9.0, true)
			c.draw_polyline(PackedVector2Array([Vector2(cx - 13, cy - 8), Vector2(cx, cy + 6), Vector2(cx + 13, cy - 8)]), Pal.AQUA, 5.0, true)
	if not show_controls:
		return
	for side in [-1.0, 1.0]:
		var r: Rect2 = left_button() if side < 0.0 else right_button()
		var on: bool = (move_dir < -0.2 and side < 0.0) or (move_dir > 0.2 and side > 0.0)
		c.draw_circle(r.get_center(), r.size.x * 0.5, Draw.alpha(Pal.INK, 0.5))
		c.draw_circle(r.get_center(), r.size.x * 0.5 - 4.0, Draw.alpha(Pal.GOLD if on else Pal.CREAM, 0.85 if on else 0.22))
		var tip: Vector2 = r.get_center() + Vector2(float(side) * 13.0, 0)
		Draw.triangle(c, tip, tip + Vector2(-float(side) * 22.0, -15.0), tip + Vector2(-float(side) * 22.0, 15.0), Pal.INK if on else Draw.alpha(Pal.CREAM, 0.9))
	var j := jump_button()
	c.draw_circle(j.get_center(), j.size.x * 0.5, Draw.alpha(Pal.INK, 0.5))
	c.draw_circle(j.get_center(), j.size.x * 0.5 - 4.0, Draw.alpha(Pal.GOLD if jump_down else Pal.CREAM, 0.85 if jump_down else 0.22))
	var up := j.get_center() + Vector2(0, -17.0)
	Draw.triangle(c, up, up + Vector2(-18.0, 22.0), up + Vector2(18.0, 22.0), Pal.INK if jump_down else Draw.alpha(Pal.CREAM, 0.9))
	c.draw_rect(Rect2(j.get_center().x - 7.0, j.get_center().y + 4.0, 14.0, 14.0), Pal.INK if jump_down else Draw.alpha(Pal.CREAM, 0.9))
	if stick_on:  # the floating stick, where a thumb landed away from the arrows
		Draw.ring(c, stick_origin, 40.0, Draw.alpha(Pal.CREAM, 0.35), 3.0)
		var knob := Vector2(stick_origin.x + clampf(stick_pos.x - stick_origin.x, -40.0, 40.0), stick_origin.y)
		c.draw_circle(knob, 18.0, Draw.alpha(Pal.INK, 0.5))
		c.draw_circle(knob, 14.0, Draw.alpha(Pal.CREAM, 0.6))
