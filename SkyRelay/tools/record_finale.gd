extends SceneTree

var out:=OS.get_environment("SKYBOUND_TEST_DIR")
var game
var panel
var a
var args:=OS.get_cmdline_user_args()

func _initialize():
	run.call_deferred()

func shot(label):
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(out.path_join(label+".png"))!=OK:
		quit(12)

func run():
	if out.is_empty() or not out.is_absolute_path() or DirAccess.make_dir_recursive_absolute(out)!=OK:
		printerr("SKYBOUND_TEST_DIR must point to an absolute recording directory")
		quit(2)
		return
	game=load("res://village.tscn").instantiate()
	var replay:=OS.get_environment("SKYBOUND_FILM_SAVE")
	if replay.is_empty():replay=out.path_join("campaign.cfg")
	game.journal.save_file=replay
	game.hud.save_path=out+"/record-ui.cfg"
	root.add_child(game)
	game.journal.save_file=out+"/record-test.cfg"
	panel=game.hud.lantern_panel
	a=game.lantern.art
	if game.lantern.step!=game.lantern.Step.COMPLETE:
		printerr("Please supply a completed campaign in SKYBOUND_FILM_SAVE")
		quit(2)
		return
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	for i in 6:await process_frame
	game.hud.chapter(3)
	panel.set_process(false)
	if "--alternate" in args:
		game.lantern.data.memories=[0,1,0,1]
		game.lantern.data.ending=0
	if "--single" in args:game.lantern.data.memories=[-1,-1,-1,0]
	await process_frame
	print("FILM first ",Engine.get_frames_drawn())
	panel.act(1)
	panel.controls.visible="--sample" in args
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	var frames:=int(a.DURATION*30)
	if "--sample" in args:
		for i in 8:
			for n in 3:
				a.elapsed=i*a.Memories.BEAT+[.7,3.375,6.05][n]
				a.roll(0)
				panel._caption()
				await process_frame
				await shot("shot%d-%d"%[i,n])
		if "--survey" in args:
			for route in [0,1,-1]:
				a.memories.choices=[route,0,route,1]
				for i in [1,5,7]:
					for n in 3:
						a.elapsed=i*6.75+[.8,3.35,5.95][n]
						a.roll(0.)
						panel._caption()
						await process_frame
						await shot("extra%d-%d-%d"%[route,i,n])
		for i in [3.,17.,36.,56.]:
			a.elapsed=a.Memories.LENGTH+i
			a.roll(0.)
			panel._caption()
			await process_frame
			await shot("night%d"%i)
	else:
		for tick in frames:
			a.elapsed=tick/30.
			a.roll(0.)
			panel._caption()
			if tick%300==0:print("FILM frame ",tick," rendering frame ",Engine.get_frames_drawn())
			await process_frame
	print("FILM after ",Engine.get_frames_drawn()," active ",a.last_hour>=0)
	panel.leave_film()
	await game.sound.drain()
	game.queue_free()
	await process_frame
	await process_frame
	quit()
