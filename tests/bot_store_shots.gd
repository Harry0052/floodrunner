extends Bot
## Captures the store-listing screenshots at full device resolution.
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 430x932
## (430x932 has the same aspect ratio as the 1290x2796 output.)

const SIZE := Vector2i(1290, 2796)


func run() -> void:
	await wait_state("HOME")
	await wait(2.6)
	await shot_hires("01_home", SIZE)

	await tap_node("PlayButton")
	await wait_screen("game")
	await tap_node("GoButton")
	var sim: FloodSim = App.current.get("sim")
	await wait(0.5)
	await shot_hires("02_practice", SIZE)

	App.current.set("autoplay", true)
	await wait_until(func() -> bool: return sim.rescues() >= 1 or sim.dead, 30.0)
	await wait_frames(9)
	await shot_hires("03_rescue", SIZE)
	await wait_until(func() -> bool: return App.state == "PLAYING" or sim.dead, 40.0)
	await wait_until(func() -> bool: return (sim.max_chunk >= 2 and not sim.on_ground and sim.vel.y < -200.0) or sim.dead, 60.0)
	await shot_hires("04_climb", SIZE)
	await wait_until(func() -> bool: return (sim.max_chunk >= 3 and sim.rescues() >= 4 and sim.on_ground) or sim.dead, 60.0)
	expect(not sim.dead, "auto-player alive for the screenshots")

	# let the water catch up for the close-call shot, then the run ends
	App.current.set("autoplay", false)
	sim.set_move(0.0)
	sim.release_jump()
	await wait_until(func() -> bool: return sim.water_gap() < 90.0 or sim.dead, 40.0)
	await shot_hires("05_rising_water", SIZE)
	await wait_until(func() -> bool: return sim.dead, 20.0)
	await wait_screen("results", 10.0)
	await wait(1.0)
	await shot_hires("06_results", SIZE)

	Save.data["sanctuary"]["cat"] = maxi(int(Save.data["sanctuary"]["cat"]), 6)
	Save.data["sanctuary"]["dog"] = maxi(int(Save.data["sanctuary"]["dog"]), 5)
	Progress.grant_due_unlocks(Save.data)
	Progress.equip(Save.data, "mood_play")
	await tap_node("HomeButton")
	await wait_screen("home")
	await tap_node("SanctuaryButton")
	await wait_screen("sanctuary")
	await wait(1.2)
	await shot_hires("07_sanctuary", SIZE)
