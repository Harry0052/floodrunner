extends Screen
## Run summary: says what happened and why, shows the animals that reached the
## sanctuary (only if any did) and anything they unlocked, and offers an instant retry.

const HEADINGS := {"water": "SWEPT AWAY", "wire": "ZAPPED"}
const REASONS := {
	"water": "The water was over your waist for 1.5 seconds. Keep moving up.",
	"wire": "You touched a live wire. Watch for the striped strips with a bolt sign.",
}


func _enter() -> void:
	App.set_state("RESULTS")
	var summary: Dictionary = screen_args.get("summary", {})
	var banked: Dictionary = screen_args.get("banked", {})
	var carried: Array = summary.get("carried", [])
	var animals := int(banked.get("animals", 0)) if bool(banked.get("banked", false)) else 0
	var unlocked: Array = banked.get("unlocked", [])
	var new_best := bool(banked.get("new_best", false))
	var reason_id := str(summary.get("reason", ""))

	add_child(TowerBackdrop.new(Progress.find_item(str(summary.get("district", "district_brick"))), Progress.equipped_item(Save.data, "outfit"), 0.7))
	var burst := Burst.new()
	add_child(burst)

	var safe := UI.safe_area(20.0, 520.0)
	add_child(safe)
	# the summary scrolls if a small screen (or larger text) cannot show all of it; the buttons stay pinned below
	var page := UI.scroll_page(safe, 10.0)
	var col: VBoxContainer = page["body"]
	var actions: VBoxContainer = page["actions"]

	var heading := UI.title(str(HEADINGS.get(reason_id, "CLIMB ENDED")), 42, Pal.DANGER if not reason_id.is_empty() else Pal.CREAM)
	UI.fit(heading)  # never wider than the screen, whatever the text size
	heading.name = "Heading"
	heading.add_theme_color_override("font_outline_color", Pal.INK)
	heading.add_theme_constant_override("outline_size", 10)
	col.add_child(heading)
	var reason := UI.label(str(REASONS.get(reason_id, "This climb was ended early.")), 15, Pal.CREAM, true)
	reason.name = "ReasonLabel"
	reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reason.add_theme_color_override("font_outline_color", Pal.INK)
	reason.add_theme_constant_override("outline_size", 6)
	col.add_child(reason)

	var card := UI.card(18.0, Draw.alpha(Pal.SURFACE, 0.96))
	card.name = "SummaryCard"
	col.add_child(card)
	var body := UI.vbox(7)
	card.add_child(body)
	body.add_child(UI.label("SCORE", 14, Pal.TEXT_DIM, true))
	var score := UI.title(str(int(summary.get("score", 0))), 54, Pal.CREAM)
	UI.fit(score)  # never wider than the screen, whatever the text size
	score.name = "ScoreValue"
	body.add_child(score)
	if new_best:
		var nb := UI.center(UI.badge("NEW BEST", Pal.GOLD, Color("3A2600"), 15))
		nb.name = "NewBestBadge"
		body.add_child(nb)
	else:
		body.add_child(UI.label("Best %d" % int(Save.data["best_score"]), 15, Pal.TEXT_DIM, true))
	body.add_child(_rule())
	var secs := int(summary.get("time", 0))
	body.add_child(_stat("Height climbed", "%d m" % int(summary.get("height", 0))))
	body.add_child(_stat("Animals rescued", str(carried.size())))
	body.add_child(_stat("Time", "%d:%02d" % [secs / 60, secs % 60]))
	body.add_child(_rule())
	if animals > 0:
		# the rescued animals, safe: one compact row however many there are
		var fcol := UI.vbox(2)
		fcol.name = "RewardRow"
		var frow := UI.hbox(2)
		frow.alignment = BoxContainer.ALIGNMENT_CENTER
		var total := Progress.total_rescued(Save.data)
		for k in mini(carried.size(), 6):
			frow.add_child(Glyph.new("animal", 34.0, {"kind": str(carried[k]), "coat": Glyph.coat_for(str(carried[k]), total - carried.size() + k)}))
		fcol.add_child(frow)
		var safe_note := UI.label("%d animal%s safe in your sanctuary (%d in all)" % [animals, " is" if animals == 1 else "s are", total], 15, Pal.GOLD, true)
		safe_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # never wider than the card
		fcol.add_child(safe_note)
		body.add_child(fcol)
	else:
		var tip := UI.body("No animals rescued this time. Touch a stranded pet to carry it to safety.", 15)
		tip.name = "NoRewardTip"
		body.add_child(tip)
	if not unlocked.is_empty():
		var names: PackedStringArray = []
		for item in unlocked:
			names.append(str(item["name"]))
		var ul := UI.label("Unlocked: %s" % ", ".join(names), 15, Pal.MINT, true)
		ul.name = "UnlockedLabel"
		ul.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(ul)

	var retry := UI.button("RETRY", "primary", "retry")
	retry.name = "RetryButton"
	retry.custom_minimum_size.y = 66
	retry.pressed.connect(func() -> void: App.go("game", {}))
	actions.add_child(retry)
	var row := UI.hbox(10)
	actions.add_child(row)
	var home := UI.button("Home", "secondary", "home")
	home.name = "HomeButton"
	home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home.pressed.connect(func() -> void: App.go("home"))
	row.add_child(home)
	if Progress.total_rescued(Save.data) > 0:
		var visit := UI.button("Sanctuary", "accent" if animals > 0 else "secondary", "heart")
		visit.name = "SanctuaryButton"
		visit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		visit.pressed.connect(func() -> void: App.go("sanctuary"))
		row.add_child(visit)

	Fx.rise_in(card, 0.05)
	Fx.rise_in(retry, 0.15)
	if new_best:
		Audio.play("new_best")
		burst.confetti(Vector2(App.viewport_size().x * 0.5, App.viewport_size().y * 0.4), [Pal.GOLD, Pal.AQUA, Pal.CREAM], 46)
	elif animals > 0:
		Audio.play("rescue")


func _stat(label_text: String, value: String) -> HBoxContainer:
	var row := UI.hbox(8)
	var l := UI.label(label_text, 16, Pal.TEXT_DIM, false, HORIZONTAL_ALIGNMENT_LEFT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(UI.label(value, 17, Pal.CREAM, true, HORIZONTAL_ALIGNMENT_RIGHT))
	return row


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Draw.alpha(Pal.CREAM, 0.12)
	r.custom_minimum_size = Vector2(0, 2)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func on_back() -> bool:
	App.go("home")
	return true
