extends "res://tests/boarding.gd"

func frame(label):
	for i in 4:await process_frame
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var prefix="square-" if "--small" in OS.get_cmdline_user_args() else ""
		var path=qa_dir + "/"+prefix+label+".png"
		print("VIEW ",label," ",root.get_texture().get_image().save_png(path))

func click(key):
	var b=game.hud.buttons[key]
	if not b.is_visible_in_tree():
		printerr("Button hidden: ",key," mode ",game.hud.mode)
		quit(1)
		return
	var v=b.get_global_rect().get_center()
	var motion=InputEventMouseMotion.new()
	motion.position=v
	root.push_input(motion,true)
	await process_frame
	for state in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=v
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=state
		e.button_mask=MOUSE_BUTTON_MASK_LEFT if state else 0
		e.global_position=v
		root.push_input(e,true)
		await process_frame

func test():
	game=load("res://village.tscn").instantiate()
	game.hud.save_path=qa_dir + "/options-test.cfg"
	game.journal.save_file=qa_dir + "/ui-blank.cfg"
	root.add_child(game)
	await physics_frame
	game.journal.save_file=qa_dir + "/ui-test.cfg"
	var ui=game.hud
	ui.save_path=qa_dir + "/options-test.cfg"
	for key in ui.buttons:
		ui.buttons[key].pressed.connect(func():print("BUTTON ",key," mode ",ui.mode))
	print("SIZE ",root.size," ",root.get_visible_rect())
	await frame("title")
	check(game.paused and ui.title_camera.current and ui.buttons.start.is_visible_in_tree(),"title")
	await click("settings")
	await frame("settings")
	check(ui.mode==ui.PanelState.SETTINGS,"settings")
	await click("back")
	await click("start")
	await frame("walking")
	check(not game.paused and game.player.active,"start")
	await press("pause_village")
	await frame("pause")
	check(game.paused and ui.mode==ui.PanelState.PAUSE,"pause")
	if ui.mode!=ui.PanelState.PAUSE:
		printerr("Unexpected panel at pause: ",ui.mode, " pointer ",root.get_mouse_position())
		quit(1)
		return
	await click("journal")
	await frame("journal")
	check(ui.mode==ui.PanelState.JOURNAL,"journal")
	await click("close_journal")
	await click("resume")
	check(not game.paused,"resume")
	await press("open_journal")
	check(ui.mode==ui.PanelState.JOURNAL,"journal keyboard")
	await press("open_journal")
	check(not game.paused,"journal close keyboard")
	game.player.reset_to(Vector3(-18.1,.15,5.68),.53)
	for i in 10:await physics_frame
	await press("examine")
	await frame("dialogue")
	check(game.speaker==0,"airport conversation")
	for i in 2:await press("examine")
	game.player.reset_to(game.START, game.START_HEADING)
	for i in 12:await physics_frame
	await press("board")
	await frame("cockpit")
	check(game.flying,"board")
	game.plane.position=Vector3(-53,39,85)
	game.plane.rotation.y=.0
	game.plane.airborne=true
	game.plane.speed=14.0
	game.plane.guidance=game.plane.Guidance.MANUAL
	game.plane.flying_time=12
	game.plane._update_camera(0,true)
	await frame("flying")
	await press("flight_camera")
	await process_frame
	await process_frame
	print("CAMERA ",game.plane.orbit_view," ",root.get_camera_3d().name," paused ",game.paused)
	await frame("altitude")
	check(game.sound.loops.size()==7 and game.sound.samples.size()==7,"audio sources")
	await press("flight_camera")
	await process_frame
	await process_frame
	print("CAMERA ",game.plane.orbit_view," ",root.get_camera_3d().name," paused ",game.paused)
	check(game.plane.nose.current,"forward camera")
	await press("switch_view")
	await frame("inspection")
	check(game.plane.chase.current and game.plane.inspection,"inspection view")
	await press("pause_village")
	await press("pause_village")
	check(game.plane.chase.current and game.plane.inspection,"resume inspection")
	await press("switch_view")
	check(game.plane.nose.current and not game.plane.inspection,"exit inspection restores last camera")
	await press("flight_camera")
	await process_frame
	await process_frame
	print("CAMERA ",game.plane.orbit_view," ",root.get_camera_3d().name," paused ",game.paused)
	check(game.plane.chase.current and game.plane.orbit_view==0,"chase camera")
	print("FINISH ",errors)
	await game.sound.drain()
	quit(errors.size())
