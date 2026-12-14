extends "res://tests/boarding.gd"

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir.path_join("beam-blank.cfg")
	game.hud.save_path=qa_dir.path_join("beam-prefs.cfg")
	root.add_child(game)
	game.journal.save_file=qa_dir.path_join("beam-temp.cfg")
	for i in 3:await process_frame
	var weather=game.weather
	var beam:SpotLight3D=weather.beacon
	weather.cycle=false
	weather.rescue_light=-1
	weather.storm=0.
	weather.hour=14.3
	weather.advance(0.)
	check(not beam.visible and beam.light_energy==0.,"idle daylight beam removed")
	weather.hour=22.5
	weather.advance(0.)
	check(beam.is_visible_in_tree() and beam.light_energy>11.9,"night watch lights the cape")
	var bearing:=beam.rotation
	weather.advance(.2)
	check(not bearing.is_equal_approx(beam.rotation),"beam rotates at night")
	weather.storm=1.
	weather.advance(0.)
	check(not beam.visible and beam.light_energy==0.,"storm blackout")
	weather.rescue_light=0
	weather.advance(0.)
	check(beam.visible and beam.light_energy==19. and beam.light_color.is_equal_approx(Color("#ffbf68")),"amber rescue signal")
	weather.hour=13.
	weather.storm=0.
	weather.rescue_light=1
	weather.elapsed=.45
	weather.advance(0.)
	check(beam.visible and beam.light_energy==27. and beam.light_color.is_equal_approx(Color("#5bffe5")),"daytime green signal")
	weather.elapsed=1.8
	weather.advance(0.)
	check(beam.visible and beam.light_energy==3.,"dim pulse remains visible")
	weather.rescue_light=-1
	weather.advance(0.)
	var art=game.lantern.art
	art.start_film()
	art.elapsed=3.5*art.Memories.BEAT
	art.roll(0.)
	check(beam.visible and beam.light_energy>1.,"cinematic beacon without prior rescue")
	art.skip_to_festival()
	check(beam.visible and art.festival.active,"celebration at dusk")
	art.close_film()
	check(not beam.visible and weather.hour==13. and is_equal_approx(weather.elapsed,1.8),"film restores dormant daylight beam")
	check(game.hud.title_camera.current and game.paused,"return to original menu camera")
	await game.sound.drain()
	game.queue_free()
	await process_frame
	await process_frame
	quit(errors.size())
