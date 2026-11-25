extends Screen
## The sanctuary: every animal ever rescued lives here, in the room you pick.
## Below the room, the milestones (rooms, moods, districts, outfits) that
## lifetime rescues unlock. Nothing here is bought and nothing is decorative.

const SECTIONS := [["room", "ROOMS"], ["mood", "ANIMAL MOODS"], ["outfit", "CLIMBER OUTFITS"], ["district", "CITY DISTRICTS"]]
const MAX_SHOWN := 14

var _room: Control
var _list: VBoxContainer
var _clock: float = 0.0
var _animals: Array[Dictionary] = []


func _enter() -> void:
	App.set_state("HOME")
	add_child(TowerBackdrop.new(Progress.equipped_item(Save.data, "district"), Progress.equipped_item(Save.data, "outfit"), 0.82))

	var safe := UI.safe_area(16.0, 560.0)
	add_child(safe)
	var col := UI.vbox(10)
	safe.add_child(col)

	var total := Progress.total_rescued(Save.data)
	var header := UI.hbox(10)
	col.add_child(header)
	var back := UI.icon_button("back", 52.0, "secondary")
	back.name = "BackButton"
	back.sound = "back"
	back.pressed.connect(func() -> void: App.go("home"))
	header.add_child(back)
	var title := UI.title("Sanctuary", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var count_row := UI.hbox(4)
	count_row.custom_minimum_size.x = 52
	count_row.alignment = BoxContainer.ALIGNMENT_END
	count_row.add_child(Glyph.new("paw", 24.0))
	var count := UI.label(str(total), 20, Pal.GOLD, true)
	count.name = "SanctuaryCount"
	count_row.add_child(count)
	header.add_child(count_row)

	# the one-room view
	_room = Control.new()
	_room.name = "RoomView"
	_room.custom_minimum_size = Vector2(0, 190)
	_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room.clip_contents = true
	_room.draw.connect(_draw_room)
	col.add_child(_room)
	var cats := int(Save.data["sanctuary"].get("cat", 0))
	var dogs := int(Save.data["sanctuary"].get("dog", 0))
	var who := UI.label("%d cat%s and %d dog%s live here" % [cats, "" if cats == 1 else "s", dogs, "" if dogs == 1 else "s"] if total > 0 else "No one here yet. Rescue a stranded pet on a climb.", 14, Pal.CREAM, true)
	who.name = "ResidentsLabel"
	who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(who)
	_seat_animals()

	_list = UI.vbox(8)
	_list.name = "UnlockList"
	col.add_child(UI.scroll(_list))
	_rebuild()


## Who is shown: the most recent arrivals, alternating kinds in the proportion rescued.
func _seat_animals() -> void:
	_animals.clear()
	var cats := int(Save.data["sanctuary"].get("cat", 0))
	var dogs := int(Save.data["sanctuary"].get("dog", 0))
	var shown := mini(cats + dogs, MAX_SHOWN)
	var c := 0
	var g := 0
	for k in shown:
		var want_cat := (g >= dogs) or (c < cats and float(c) / float(maxi(1, cats)) <= float(g) / float(maxi(1, dogs)))
		var kind := "cat" if want_cat else "dog"
		var n := c if want_cat else g
		if want_cat:
			c += 1
		else:
			g += 1
		_animals.append({"kind": kind, "coat": Glyph.coat_for(kind, n), "slot": k, "phase": ClimbArt._hash(k, 31) * TAU})


func _process(delta: float) -> void:
	_clock += delta
	if _room != null and not App.reduced_motion():
		_room.queue_redraw()


func _rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var total := Progress.total_rescued(Save.data)
	for section in SECTIONS:
		var slot: String = section[0]
		_list.add_child(UI.label(str(section[1]), 14, Pal.TEXT_DIM, true, HORIZONTAL_ALIGNMENT_LEFT))
		for item in Progress.items_in(slot):
			_list.add_child(_card(slot, item, total))
	var foot := UI.label("Everything here is unlocked by rescuing animals. Nothing is for sale.", 13, Pal.TEXT_DIM)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(foot)


func _card(slot: String, item: Dictionary, total: int) -> Control:
	var id := str(item["id"])
	var owned := Progress.owns(Save.data, id)
	var equipped := str(Save.data["equipped"][slot]) == id
	var need := int(item["need"])
	var short := need - total

	var card := UI.card(10.0, Pal.SURFACE if not equipped else Pal.SURFACE_ALT, false)
	card.name = "Card_" + id
	if equipped:
		var sb := card.get_theme_stylebox("panel") as StyleBoxFlat
		sb.border_color = Pal.GOLD
		sb.set_border_width_all(2)
	var row := UI.hbox(10)
	card.add_child(row)

	var preview := Control.new()
	preview.custom_minimum_size = Vector2(56, 56)
	preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.draw.connect(func() -> void: _draw_preview(preview, slot, item, owned))
	row.add_child(preview)

	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_label := UI.label(str(item["name"]), 17, Pal.CREAM, true, HORIZONTAL_ALIGNMENT_LEFT)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(name_label)
	var status := "Selected" if equipped else ("Unlocked" if owned else "Rescue %d more (%d of %d)" % [short, total, need])
	var status_label := UI.label(status, 14, Pal.GOLD if equipped else Pal.TEXT_DIM, true, HORIZONTAL_ALIGNMENT_LEFT)
	status_label.name = "Status"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(status_label)
	if item.has("text"):
		var note := UI.label(str(item["text"]), 13, Pal.TEXT_DIM, false, HORIZONTAL_ALIGNMENT_LEFT)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(note)
	if not owned:
		var bar := KitBar.new(float(total) / float(maxi(1, need)), Pal.GOLD, 8.0)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(bar)
	row.add_child(info)

	var action: KitButton
	if equipped:
		action = UI.icon_button("check", 52.0, "secondary")
		action.disabled = true
	elif owned:
		action = UI.button("Select", "secondary")
		action.pressed.connect(func() -> void: _select(id))
	else:
		action = UI.icon_button("lock", 52.0, "ghost")
		action.sound = "locked"
		action.pressed.connect(func() -> void: App.toast("Rescue %d more animal%s to unlock %s" % [short, "" if short == 1 else "s", str(item["name"])]))
	action.name = "Action_" + id
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(action)
	return card


func _select(id: String) -> void:
	if Progress.equip(Save.data, id):
		Save.commit()
		Audio.play("equip")
		_room.queue_redraw()
		_rebuild()


func _draw_room() -> void:
	var room := Progress.equipped_item(Save.data, "room")
	var mood := str(Save.data["equipped"]["mood"])
	var w := _room.size.x
	var h := _room.size.y
	var wall := Pal.hex(room.get("wall", "F3E3C3"))
	var floor_c := Pal.hex(room.get("floor", "C99B6B"))
	var floor_y := h - 46.0
	Draw.rounded_rect(_room, Rect2(0, 0, w, h), Pal.INK, 16.0)
	Draw.rounded_rect(_room, Rect2(3, 3, w - 6, h - 6), wall, 13.0)
	_room.draw_rect(Rect2(3, floor_y, w - 6, h - floor_y - 3), floor_c)
	_room.draw_line(Vector2(3, floor_y), Vector2(w - 3, floor_y), Draw.darken(floor_c, 0.3), 3.0)
	# room dressing by kind of room
	match str(room.get("id", "room_den")):
		"room_porch":
			for k in 3:
				var wx := w * (0.18 + 0.32 * float(k))
				Draw.rounded_rect(_room, Rect2(wx - 34, 18, 68, floor_y - 40), Pal.INK, 6.0)
				Draw.rounded_rect(_room, Rect2(wx - 31, 21, 62, floor_y - 46), Color("EAF8FF"), 4.0)
				_room.draw_line(Vector2(wx, 21), Vector2(wx, floor_y - 25), Pal.INK, 2.5)
			_room.draw_circle(Vector2(w * 0.5 + 12, 44), 13.0, Pal.GOLD)
		"room_roof":
			_room.draw_rect(Rect2(3, 3, w - 6, floor_y - 3), Color("9FD3F0"))
			for k in 4:
				var bx := w * (0.1 + 0.26 * float(k))
				var bh := 46.0 + 30.0 * ClimbArt._hash(k, 3)
				_room.draw_rect(Rect2(bx - 22, floor_y - bh, 44, bh), Draw.alpha(Pal.SLATE, 0.45))
			for k in 3:
				var px := w * (0.2 + 0.3 * float(k))
				Draw.rounded_rect(_room, Rect2(px - 20, floor_y - 14, 40, 14), Pal.WOOD, 3.0)
				_room.draw_circle(Vector2(px - 8, floor_y - 20), 9.0, Color("5FA05A"))
				_room.draw_circle(Vector2(px + 7, floor_y - 23), 11.0, Color("6FB56A"))
		_:
			Draw.rounded_rect(_room, Rect2(w * 0.5 - 50, 20, 100, 62), Pal.INK, 6.0)
			Draw.rounded_rect(_room, Rect2(w * 0.5 - 47, 23, 94, 56), Color("BFE3F5"), 4.0)
			_room.draw_line(Vector2(w * 0.5, 23), Vector2(w * 0.5, 79), Pal.INK, 2.5)
			Draw.ellipse(_room, Vector2(w * 0.5, floor_y + 22), Vector2(w * 0.3, 12), Draw.alpha(Pal.DANGER, 0.55), 24)
			Draw.ellipse(_room, Vector2(w * 0.5, floor_y + 22), Vector2(w * 0.22, 8), Draw.alpha(Pal.GOLD, 0.6), 24)
	if _animals.is_empty():
		# an empty basket, waiting
		Draw.rounded_rect(_room, Rect2(w * 0.5 - 30, floor_y - 12, 60, 22), Pal.INK, 8.0)
		Draw.rounded_rect(_room, Rect2(w * 0.5 - 27, floor_y - 9, 54, 16), Pal.WOOD, 6.0)
		return
	var reduced := App.reduced_motion()
	var n := _animals.size()
	var ball := Vector2(w * 0.5 + (0.0 if reduced else sin(_clock * 1.3) * w * 0.3), floor_y + 14.0 - (0.0 if reduced else absf(sin(_clock * 4.0)) * 16.0))
	if mood == "mood_play":
		_room.draw_circle(ball, 7.0, Pal.INK)
		_room.draw_circle(ball, 5.5, Pal.AQUA)
	for a in _animals:
		var k := int(a["slot"])
		var phase := float(a["phase"])
		var row_i := k % 2
		var base_x := w * (0.08 + 0.84 * (float(k) + 0.5) / float(n))
		var y := floor_y + 12.0 + 18.0 * float(row_i)
		var x := base_x
		var facing := 1 if k % 3 != 0 else -1
		var asleep := false
		var hop := 0.0
		match mood:
			"mood_play":
				if not reduced:
					x = lerpf(base_x, ball.x, 0.35 + 0.2 * sin(_clock * 0.9 + phase))
					hop = absf(sin(_clock * 6.0 + phase)) * 7.0
				facing = 1 if ball.x > x else -1
			"mood_nap":
				asleep = true
				x = lerpf(base_x, w * 0.5, 0.45)
			_:
				hop = 0.0 if reduced else maxf(0.0, sin(_clock * 2.2 + phase * 3.0)) * 3.0
		ClimbArt.animal(_room, Vector2(x, y - hop), str(a["kind"]), a["coat"], _clock + phase if not reduced else phase, facing, 1.25, asleep)
		if asleep and not reduced and k % 4 == 0:
			var z := Vector2(x + 12.0, y - 34.0 - fposmod(_clock * 8.0 + phase * 5.0, 14.0))
			if UI.font_bold != null:
				_room.draw_string(UI.font_bold, z, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Draw.alpha(Pal.INK, 0.6))


func _draw_preview(c: Control, slot: String, item: Dictionary, owned: bool) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	Draw.rounded_rect(c, r, Pal.INK, 12.0)
	var inner := r.grow(-4.0)
	match slot:
		"room":
			Draw.rounded_rect(c, inner, Pal.hex(item.get("wall", "F3E3C3")), 9.0)
			c.draw_rect(Rect2(inner.position.x, inner.end.y - 16.0, inner.size.x, 16.0), Pal.hex(item.get("floor", "C99B6B")))
			ClimbArt.animal(c, Vector2(inner.get_center().x, inner.end.y - 6.0), "cat", Color("F2A65A"), 0.3, 1, 0.9)
		"mood":
			Draw.rounded_rect(c, inner, Pal.SURFACE_ALT, 9.0)
			var id := str(item["id"])
			ClimbArt.animal(c, Vector2(inner.get_center().x - 4.0, inner.end.y - 8.0), "dog", Color("C98B5B"), 0.3, 1, 1.0, id == "mood_nap")
			if id == "mood_play":
				c.draw_circle(Vector2(inner.end.x - 11.0, inner.end.y - 13.0), 5.5, Pal.AQUA)
		"outfit":
			Draw.rounded_rect(c, inner, Pal.SURFACE_ALT, 9.0)
			ClimbArt.climber(c, Vector2(inner.get_center().x, inner.end.y - 4.0), 1, item, 0.2, "idle", 0, 1.0)
		"district":
			Draw.rounded_rect(c, inner, Pal.hex(item.get("wall", "3E5878")), 9.0)
			for k in 4:
				var wx := inner.position.x + 6.0 + 22.0 * float(k % 2)
				var wy := inner.position.y + 6.0 + 22.0 * float(k / 2)
				Draw.rounded_rect(c, Rect2(wx, wy, 16, 16), Pal.hex(item.get("window", "FFCB6E")) if k % 3 != 1 else Draw.darken(Pal.hex(item.get("wall", "3E5878")), 0.2), 3.0)
	if not owned:
		Draw.rounded_rect(c, inner, Draw.alpha(Pal.INK, 0.55), 9.0)
		c.draw_set_transform(Vector2(r.get_center().x - 8.5, r.get_center().y - 8.5), 0.0, Vector2(0.7, 0.7))
		KitIcon.paint(c, "lock", Pal.CREAM)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func on_back() -> bool:
	App.go("home")
	return true
