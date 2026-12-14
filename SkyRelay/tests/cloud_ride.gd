extends "res://tests/moonmirror_film.gd"
func settle(n):
	for i in n:await physics_frame

func save_view(label):
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(qa_dir+"/"+label+".png")==OK,label)

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/trip.cfg"
	game.hud.save_path=qa_dir+"/opts.cfg"
	root.add_child(game)
	await physics_frame
	game.add_child(lens)
	game.hud._begin()
	game.weather.cycle=false
	var b=game.balloon
	if "--capture" in OS.get_cmdline_user_args():
		game.hud.hide()
		game.player.active=false
		game.player.hide()
		await shot("hut",Vector3(-90.6,16.5,-65.4),Vector3(-102.3,15.8,-61.95),47,14.3)
		await shot("lodge",Vector3(-91.6,16.1,-59.8),Vector3(-102.3,15.8,-61.95),48,20.3)
		await shot("star",Vector3(32,6.1,26.8),Vector3(36,5.3,8.8),46,10.4)
		await shot("field",Vector3(-62,31,61),Vector3(-32,0,2),52,10.3)
		await shot("apron",Vector3(-32,7.2,18),Vector3(-20,1.44,7.2),56,14.2)
		await shot("threshold",Vector3(-46,8,-92),Vector3(-40,0,-59),48,17.1)
		await shot("night",Vector3(-56,15,42),Vector3(-33,1,6),52,20.72)
		game.weather.hour=10.5
		game.player.show()
		game.hud.show()
		game.player.active=true
	game.player.reset_to(Vector3(-95,12.56,-61.95),PI*.5)
	await settle(26)
	Input.action_press("walk_forward")
	Input.action_press("village_run")
	for i in 140:
		await physics_frame
		if game.player.position.x< -101.04:break
	Input.action_release("walk_forward")
	Input.action_release("village_run")
	await settle(18)
	print("Cabin porch ",game.player.position)
	check(game.player.position.x< -100.9 and game.player.position.y>14.17 and game.player.is_on_floor(),"climb lodge staircase")
	game.player.reset_to(Vector3(36,.48,19.8),0)
	await settle(28)
	Input.action_press("walk_forward")
	Input.action_press("village_run")
	for i in 165:
		await physics_frame
		if game.player.position.z<11.38:break
	Input.action_release("walk_forward")
	Input.action_release("village_run")
	await settle(14)
	print("Approach ",game.player.position,game.prompt.text)
	check(b.available(),"walk from bridge to launch")
	if not b.available():
		quit(1)
		return
	await press("board")
	check(b.active and b.camera.current and not game.player.active,"embark")
	Input.action_press("walk_forward")
	await settle(141)
	Input.action_release("walk_forward")
	await settle(110)
	check(b.height>5 and is_zero_approx(b.speed),"climb then hover")
	var fixed=b.height
	await press("board")
	check(b.active and is_equal_approx(b.height,fixed),"reject airborne exit")
	await press("pause_village")
	Input.action_press("walk_forward")
	await settle(9)
	check(game.paused and b.height==fixed,"pause aloft")
	await press("pause_village")
	check(b.camera.current and not game.player.active,"restore view")
	await settle(15)
	Input.action_release("walk_forward")
	await press("map")
	check(not game.hud.atlas.can_go() and game.paused,"no teleport aloft")
	await press("pause_village")
	if "--capture" in OS.get_cmdline_user_args():
		b.height=29
		b.speed=0.
		game.remaining=0.
		await save_view("air")
		await press("flight_camera")
		await save_view("view")
		await press("flight_camera")
		await game.sound.drain()
		quit(errors.size())
		return
	Input.action_press("walk_forward")
	await settle(890)
	Input.action_release("walk_forward")
	check(b.height==b.HEIGHT and b.speed==0,"upper limit")
	await press("flight_camera")
	check(b.onboard and not game.player.adventurer.visible,"basket view")
	var angle=b.azimuth
	Input.action_press("strafe_right")
	await settle(40)
	Input.action_release("strafe_right")
	check(abs(b.azimuth-angle)>.2,"pan")
	Input.action_press("walk_back")
	await settle(120)
	Input.action_release("walk_back")
	check(b.height<b.HEIGHT-3,"manual descent")
	await press("return_home")
	await settle(900)
	check(b.height==0. and not b.returning,"auto descent")
	await press("board")
	await settle(28)
	check(not b.active and game.player.active and game.player.orbit_camera.current and game.player.is_on_floor(),"disembark and walk")
	await press("board")
	b.height=9.
	game.hud._rescue()
	await settle(12)
	check(not b.active and b.height==0 and game.player.active and game.player.position.distance_to(game.START)<.5,"reset to airfield")
	await game.sound.drain()
	quit(errors.size())
