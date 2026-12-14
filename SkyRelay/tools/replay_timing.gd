extends SceneTree

# Time the actual HUD playback, including both score changes and the control handoff.
func _initialize():
	run.call_deferred()

func press_space(ui) -> void:
	var action:=InputEventAction.new()
	action.action="jump"
	action.pressed=true
	ui.key_input(action)

func run():
	var output:=OS.get_environment("SKYBOUND_TEST_DIR")
	var replay:=OS.get_environment("SKYBOUND_FILM_SAVE")
	if output.is_empty() or not FileAccess.file_exists(replay):
		printerr("Set SKYBOUND_TEST_DIR and SKYBOUND_FILM_SAVE to a finished test campaign.")
		quit(2)
		return
	var game=load("res://village.tscn").instantiate()
	game.journal.save_file=replay
	game.hud.save_path=output.path_join("test-ui.cfg")
	root.add_child(game)
	game.journal.save_file=output.path_join("replay-only.cfg")
	var args:=OS.get_cmdline_user_args()
	game.hud.chapter(3)
	for n in 7:await process_frame
	game.weather.cycle=false
	var hour:float=game.weather.hour
	var actor:Vector3=game.player.position
	var art=game.lantern.art
	var ui=game.hud.lantern_panel
	ui.frame_locked=false
	var headless:=DisplayServer.get_name()=="headless"
	var skip:="--skip" in args
	var probe:="--probe" in args
	if "--slow" in args:Engine.max_fps=6
	for n in 4:await process_frame
	ui.act(1)
	if skip:press_space(ui)
	var retried:=false
	var start:=Time.get_ticks_usec()
	var first:=Engine.get_frames_drawn()
	var night:=-1.
	var shots:=[]
	var scenes:=[]
	var audio_peak:=0.
	var frames:=0
	var wall:=0.
	var offset:=0.
	var worst:=0.
	var previous:=first
	var stale:=0
	var max_stale:=0
	while art.last_hour>=0 and wall<180.:
		var at:float=art.elapsed
		var position:float=art.festival.time if art.in_festival else at
		var track:AudioStreamPlayer=art.festival.music if art.in_festival else art.song
		if position>1. and track.playing and not headless:
			audio_peak=maxf(audio_peak,absf(position-track.get_playback_position()))
		if art.in_festival:
			if night<0.:night=wall
			if skip and not retried and position>=4.:
				press_space(ui)
				retried=true
				print("RETRY time ",position," -> ",art.festival.time)
			if art.festival.shot not in shots:
				shots.append(art.festival.shot)
				print("FIRE ",art.festival.shot," wall ",snappedf(wall,.001)," t ",snappedf(position,.001))
		elif art.view not in scenes:
			scenes.append(art.view)
			print("RECAP ",art.view," wall ",snappedf(wall,.001)," t ",snappedf(at,.001))
		offset=absf(position-(wall-night if art.in_festival else wall))
		worst=maxf(worst,offset)
		if probe and wall>=7.:break
		await create_timer(0.).timeout
		frames+=1
		wall=(Time.get_ticks_usec()-start)*.000001
		var drawn:=Engine.get_frames_drawn()
		stale=stale+1 if drawn==previous else 0
		max_stale=maxi(stale,max_stale)
		previous=drawn
	print("TIMING cap ",Engine.max_fps," frames ",frames," drawn ",previous-first," stale ",max_stale," s ",snappedf(wall,.001)," handoff ",snappedf(night,.001)," fireworks ",snappedf(wall-night,.001) if night>=0 else 0.," drift ",snappedf(worst,.001)," audio_delta ",snappedf(audio_peak,.001))
	var ok:=worst<.55 and (headless or previous-first>frames*.9)
	if probe:
		ok=ok and art.last_hour>=0 and offset<.38
		ui.leave_film()
	else:
		ok=ok and (not skip or retried) and scenes.size()==(0 if skip else 8) and shots.size()==8 and absf(night-(0. if skip else 54.))<.4 and absf(wall-night-60.)<.4
	ok=ok and not game.paused and art.last_hour<0 and not art.song.playing and not art.festival.active and not art.festival.music.playing and game.player.active and game.player.orbit_camera.current and is_equal_approx(hour,game.weather.hour) and actor.distance_to(game.player.position)<.1
	print("RESTORE player ",game.player.active," camera ",game.player.orbit_camera.current," position ",actor.distance_to(game.player.position)," hour ",hour," -> ",game.weather.hour," score ",art.song.playing," / ",art.festival.music.playing)
	print("PASS" if ok else "FAIL"," replay timing and player recovery")
	Engine.max_fps=60
	await game.sound.drain()
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if ok else 1)
