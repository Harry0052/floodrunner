extends Screen
## Title screen: one prominent PLAY / CONTINUE button, a compact progress
## badge, and secondary entries for the sanctuary and settings.


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	add_child(TowerBackdrop.new(Progress.equipped_item(Save.data, "district"), Progress.equipped_item(Save.data, "outfit"), 0.45))

	var safe := UI.safe_area(20.0, 520.0)
	add_child(safe)
	var col := UI.vbox(10)
	safe.add_child(col)

	# top row: sanctuary count + settings
	var total := Progress.total_rescued(Save.data)
	var top := UI.hbox(8)
	col.add_child(top)
	var wallet := UI.card(0.0, Draw.alpha(Pal.INK, 0.8), false)
	wallet.name = "Wallet"
	var wsb := wallet.get_theme_stylebox("panel") as StyleBoxFlat
	wsb.set_corner_radius_all(26)
	wsb.content_margin_left = 12
	wsb.content_margin_right = 16
	wsb.content_margin_top = 8
	wsb.content_margin_bottom = 8
	var wrow := UI.hbox(6)
	wrow.add_child(Glyph.new("paw", 24.0))
	wrow.add_child(UI.label("%d safe" % total, 18, Pal.CREAM, true))
	wallet.add_child(wrow)
	wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(wallet)
	top.add_child(UI.spacer(true))
	var settings := UI.icon_button("gear", 52.0, "secondary")
	settings.name = "SettingsButton"
	settings.pressed.connect(func() -> void: Panels.open_settings())
	top.add_child(settings)

	col.add_child(UI.spacer(false, Vector2(0, 14)))
	# the logo keeps its size with "Larger text" (it is big already) and shrinks to fit a narrow screen
	var t1 := UI.fit(UI.title("FLOOD", 66.0 / UI.text_scale, Pal.AQUA))
	_outlined(t1)
	col.add_child(t1)
	var t2 := UI.fit(UI.title("RUNNER", 54.0 / UI.text_scale, Pal.GOLD))
	_outlined(t2)
	col.add_child(t2)
	var tag := UI.label("Climb fast. Leave no one behind.", 17, Pal.CREAM, true)
	_outlined(tag, 6)
	col.add_child(tag)
	col.add_child(UI.spacer(true))

	# progress badge
	if int(Save.data["best_height"]) > 0:
		var badge := UI.card(12.0, Draw.alpha(Pal.INK, 0.8), false)
		badge.name = "BestBadge"
		var brow := UI.hbox(10)
		brow.alignment = BoxContainer.ALIGNMENT_CENTER
		brow.add_child(KitIcon.new("trophy", Pal.GOLD, 24))
		brow.add_child(UI.label("Best %d m   |   %d rescued in a run" % [int(Save.data["best_height"]), int(Save.data["best_rescues"])], 16, Pal.CREAM, true))
		badge.add_child(brow)
		col.add_child(badge)

	# the one prominent call to action
	var resumable := Progress.has_resumable_session(Save.data)
	var play := UI.button("CONTINUE CLIMB" if resumable else "PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 68
	play.pressed.connect(func() -> void: App.go("game", {"resume": resumable}))
	col.add_child(play)
	if resumable:
		var session: Dictionary = Save.data["session"]
		var note := UI.label("Saved at %d m with %d rescued" % [int(session["height"]), (session["carried"] as Array).size()], 14, Pal.CREAM, true)
		_outlined(note, 5)
		col.add_child(note)
		var fresh := UI.button("New climb", "secondary", "retry")
		fresh.name = "NewRunButton"
		fresh.pressed.connect(func() -> void: App.go("game", {"resume": false}))
		col.add_child(fresh)

	var sanctuary := UI.button("Sanctuary", "secondary", "heart")
	sanctuary.name = "SanctuaryButton"
	sanctuary.pressed.connect(func() -> void: App.go("sanctuary"))
	col.add_child(sanctuary)
	var next := Progress.next_unlock(Save.data)
	if not next.is_empty():
		var more := int(next["need"]) - total
		var tip := UI.label("%d more rescue%s to unlock %s" % [more, "" if more == 1 else "s", str(next["name"])], 14, Pal.GOLD, true)
		tip.name = "UnlockTip"
		_outlined(tip, 5)
		col.add_child(tip)
	col.add_child(UI.spacer(false, Vector2(0, 4)))

	Fx.rise_in(play, 0.05)
	Fx.rise_in(sanctuary, 0.12)


func _outlined(l: Label, width: int = 12) -> void:
	l.add_theme_color_override("font_outline_color", Pal.INK)
	l.add_theme_constant_override("outline_size", width)


func on_back() -> bool:
	return false
