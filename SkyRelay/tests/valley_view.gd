extends "res://tests/boarding.gd"
var cam:=Camera3D.new()

func shot(label,eye,subject,fov=49):
	if not "--capture" in OS.get_cmdline_user_args():return
	cam.global_position=eye
	cam.look_at(subject)
	cam.fov=fov
	cam.make_current()
	for i in 6:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(qa_dir+"/"+label+".png")

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/new-valley.cfg"
	game.hud.save_path=qa_dir+"/options.cfg"
	root.add_child(game)
	game.journal.save_file=qa_dir+"/scratch.cfg"
	await physics_frame
	game.hud._begin()
	await physics_frame
	game.add_child(cam)
	game.weather.cycle=false
	game.weather.hour=10.2
	game.weather.advance(0)
	game.hud.hide()
	await shot("district",Vector3(13,13,15),Vector3(-2,5,42),42)
	await shot("books",Vector3(6.7,3.69,30.4),Vector3(4.66,4.04,41.4),44)
	await shot("spire",Vector3(-40.6,33.6,-141.9),Vector3(-64,38.9,-149),51)
	await shot("arrival",Vector3(-46.1,32.87,-136.7),Vector3(-61,36.85,-148),62)
	await shot("crossing",Vector3(-35.2,46.9,-121.5),Vector3(-55.6,35.6,-145),48)
	await shot("blue-hour",Vector3(-38.4,37,-136),Vector3(-59,37.5,-146.1),58)
	await shot("portico",Vector3(-53,34,-145),Vector3(-66,36,-149),53)
	game.weather.hour=18.4
	game.weather.advance(0)
	await shot("lamps",Vector3(-40.6,33.6,-141.9),Vector3(-64,38.9,-149),51)
	game.weather.hour=21.4
	game.weather.advance(0)
	await shot("nightbooks",Vector3(7.3,3.7,30.8),Vector3(4.6,4,41.35),46)
	game.weather.hour=10.2
	game.weather.advance(0)
	await shot("street",Vector3(-18,8,32),Vector3(-4,5,45),54)
	for n in [6,7]:
		if game.paused:game.hud._begin()
		var entry=game.rooms.ENTRY[n]
		var front=game.island.abbey_pose.basis.z if n==6 else Vector3.FORWARD
		var yaw=atan2(front.x,front.z)
		game.player.reset_to(entry+Vector3.UP*.37+front*3.4,yaw)
		for j in 48:await physics_frame
		Input.action_press("walk_forward")
		for m in 146:
			if (game.player.position-entry).dot(front)<.25:break
			await physics_frame
		Input.action_release("walk_forward")
		for j in 14:await physics_frame
		print("DOOR ",n," ",game.player.position," ",game.prompt.text)
		check(game.rooms.entry==n and game.player.is_on_floor(),"walk up "+str(n))
		await press("door")
		check(game.rooms.inside==n,"enter "+str(n))
		game.player.hide()
		await shot("inside"+str(n),Vector3(0,341.82,3.22),Vector3(0,341.94,-2.52),61)
		game.player.show()
		await press("door")
		check(game.rooms.inside==-1,"leave "+str(n))
	await game.sound.drain()
	quit(errors.size())
