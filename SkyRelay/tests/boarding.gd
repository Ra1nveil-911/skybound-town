extends SceneTree

var qa_dir = OS.get_environment("SKYBOUND_TEST_DIR") if OS.has_environment("SKYBOUND_TEST_DIR") else OS.get_user_data_dir().path_join("qa")


var game
var errors: Array[String] = []

func _initialize():
	DirAccess.make_dir_recursive_absolute(qa_dir)
	call_deferred("test")

func press(action):
	var key = InputEventAction.new()
	key.action = action
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await physics_frame
	key = InputEventAction.new()
	key.action = action
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await physics_frame

func check(value,label):
	if not value:
		errors.append(label)
	print("PASS " if value else "FAIL ",label)

func test():
	game = load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/blank.cfg"
	game.hud.save_path=qa_dir+"/no-options.cfg"
	root.add_child(game)
	await physics_frame
	game.journal.save_file=qa_dir + "/testflight.cfg"
	game._set_paused(false)
	game.player.reset_to(Vector3(-3,.13,18),0)
	await press("board")
	check(not game.flying,"reject remote boarding")
	game.player.reset_to(Vector3(-17.5,.13,8),0)
	for i in 15:await physics_frame
	await press("board")
	check(game.flying and not game.player.visible and game.plane.chase.current,"board")
	Input.action_press("village_run")
	for i in 105:await physics_frame
	await press("board")
	check(game.flying,"reject moving exit")
	await press("pause_village")
	var before=game.plane.position
	for i in 40:await physics_frame
	check(before==game.plane.position and game.paused,"pause")
	await press("pause_village")
	for i in 440:await physics_frame
	check(game.plane.airborne,"takeoff")
	await press("flight_camera")
	check(game.plane.orbit_view==1,"camera")
	await press("board")
	check(game.flying,"reject airborne exit")
	Input.action_release("village_run")
	await press("return_home")
	for i in 4200:
		if game.plane.guidance==game.plane.Guidance.TAXI:break
		await physics_frame
	check(game.plane.position.distance_to(game.plane.PARK)<.3 and game.plane.last_impact==0,"automatic parking")
	await press("board")
	for i in 15:await physics_frame
	check(not game.flying and game.player.active and game.player.orbit_camera.current and game.player.is_on_floor(),"disembark")
	var start=game.player.position
	Input.action_press("walk_forward")
	for i in 60:await physics_frame
	Input.action_release("walk_forward")
	check(start.distance_to(game.player.position)>1,"walk after parking")
	print("Done ",errors)
	var report=FileAccess.open(qa_dir.path_join("boarding-result.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify({"errors":errors,"flights":game.journal.flights,"landings":game.journal.landings,"current_camera":root.get_camera_3d().name,"walking":game.player.active,"test_time":Time.get_unix_time_from_system()}))
	report.close()
	await game.sound.drain()
	quit(errors.size())
