extends "res://tests/boarding.gd"

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/blank.cfg"
	game.hud.save_path=qa_dir+"/opts.cfg"
	root.add_child(game)
	game.hud.hide()
	game.weather.hour=21.
	game.weather.advance(0.)
	var cam:=Camera3D.new()
	game.add_child(cam)
	cam.make_current()
	var fire=preload("res://festival.gd").new()
	game.add_child(fire)
	fire.setup(game,cam)
	await physics_frame
	fire.start()
	check(fire.music.stream and absf(fire.music.stream.get_length()-60.)<.001,"score lasts exactly 60 seconds")
	var shots=[]
	var max_layer:=0
	var least:=99
	var district={}
	for frame in 1800:
		var t:=frame/30.
		fire.seek(t)
		var n=fire.surfaces.filter(func(s):return s.visible).size()
		max_layer=maxi(max_layer,n)
		if t>1. and t<59.:least=mini(least,n)
		for item in fire.surfaces:
			if item.visible:
				for i in fire.DISTRICTS.size():
					if item.position.distance_to(fire.DISTRICTS[i])<21.:district[i]=true
		if fire.shot not in shots:shots.append(fire.shot)
		if "--capture" in OS.get_cmdline_user_args() and frame in [18,137,321,610,818,1090,1327,1557,1711,1752]:
			for j in 4:await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(qa_dir+"/night%d.png"%frame)
	print("FIREWORKS ",shots," pools ",least," to ",max_layer)
	check(least>0 and max_layer<fire.surfaces.size(),"bounded continuous display")
	check(district.size()==10 and shots.size()==8,"ten island districts and eight views")
	fire.seek(60.)
	check(fire.surfaces.all(func(s):return not s.visible),"all embers out at deadline")
	fire.stop()
	check(not fire.active and not fire.music.playing and is_equal_approx(cam.fov,75.),"restore lens and stop score")
	game.plane.reduced_motion=true
	fire.start()
	fire.seek(11.)
	var eye=cam.position
	fire.seek(14.)
	check(cam.position==eye,"reduced camera motion")
	fire.stop()
	await game.sound.drain()
	quit(errors.size())
