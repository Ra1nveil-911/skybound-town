extends "res://tests/boarding.gd"

var p
var cam:=Camera3D.new()
var mark:={}
var measured:=false
var costs:=[]
var clock:=0
var in_movie:=false

func shot(label):
	mark[label]=Engine.get_frames_drawn()
	print("SHOT ",label," ",mark[label]," ",p.position)

func record():
	if not measured:return
	var t=Time.get_ticks_usec()
	if clock>0:costs.append((t-clock)*.001)
	clock=t

func follow(offset:Vector3,look:=Vector3(0,1.37,0),fov:=41.0):
	if not in_movie:return
	cam.global_position=p.to_global(offset)
	cam.look_at(p.to_global(look))
	cam.fov=fov
	cam.make_current()

func segment(n,eye1,eye2,focus=Vector3(0,1.37,0),field=41.0):
	for i in n:
		var blend=smoothstep(0,1,i/float(n))
		follow(eye1.lerp(eye2,blend),focus,field)
		await physics_frame

func test():
	in_movie="--reel" in OS.get_cmdline_user_args()
	if "--boot" in OS.get_cmdline_user_args():
		if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
			quit(2)
			return
		for i in 300:
			await process_frame
			if current_scene and current_scene.name=="WillowSquare":break
		if not current_scene or current_scene.name!="WillowSquare":
			printerr("FAIL early launch")
			quit(2)
			return
		game=current_scene
	else:
		game=load("res://village.tscn").instantiate()
		game.journal.save_file=qa_dir+"/blank-reel.cfg"
		game.hud.save_path=qa_dir+"/reel-options.cfg"
		root.add_child(game)
	game.journal.save_file=qa_dir+"/reel-scratch.cfg"
	var normal_start="--normal" in OS.get_cmdline_user_args()
	if normal_start:
		for i in 90:await process_frame
	game.hud._begin()
	game.weather.hour=14.3
	game.weather.cycle=false
	game.add_child(cam)
	if in_movie:game.hud.hide()
	p=game.plane
	await physics_frame
	if normal_start:
		for i in 90:await process_frame
	await press("board")
	check(game.flying,"departure")
	if "--probe" in OS.get_cmdline_user_args():
		for i in 34:await physics_frame
		await finish()
		return
	var start=Time.get_ticks_msec()
	process_frame.connect(record)
	measured=true
	shot("ignition")
	await segment(98,Vector3(5.6,2.25,-6.7),Vector3(6.85,1.92,-4.8))
	Input.action_press("village_run")
	shot("taxi")
	await segment(144,Vector3(7.12,1.75,-3.81),Vector3(8.01,1.47,-1.96))
	shot("turn")
	for n in 270:
		follow(Vector3(0,4.9,9.1),Vector3(0,1.23,-1.22),49)
		if p.speed>6.55:break
		await physics_frame
	shot("roll")
	for n in 180:
		follow(Vector3(-8.9,1.18,2.28),Vector3(0,1.12,-.12),35)
		if p.airborne:break
		await physics_frame
	check(p.airborne,"lift off")
	shot("rotate")
	await segment(49,Vector3(-8.9,1.18,2.28),Vector3(-8.5,1.32,2.99),Vector3(0,1.12,-.12),35)
	Input.action_release("village_run")
	Input.action_press("strafe_left")
	Input.action_press("walk_forward")
	shot("bank")
	await segment(49,Vector3(-3.7,6.2,8.55),Vector3(-2.4,6.61,8.7),Vector3(0,1.41,.05),43)
	Input.action_release("strafe_left")
	Input.action_release("walk_forward")
	Input.action_press("strafe_right")
	Input.action_press("walk_back")
	shot("reverse")
	await segment(58,Vector3(-2.4,6.61,8.7),Vector3(1.37,7.1,8.71),Vector3(0,1.41,.05),43)
	Input.action_release("strafe_right")
	Input.action_release("walk_back")
	shot("cruise")
	await segment(110,Vector3(4.48,3.4,7.2),Vector3(6,3.86,6.2),Vector3(0,1.47,0),43)
	p.toggle_return()
	shot("return")
	p.chase.make_current()
	var contact=-1
	for i in 3700:
		if game.paused:
			check(false,"unexpected pause during recording at "+str(p.position))
			break
		if p.last_impact>0:break
		if p.airborne and p.altitude<14 and p.waypoint==3:
			if not mark.has("approach"):shot("approach")
			if p.altitude>2.3:
				follow(Vector3(3.55,5.47,9.4),Vector3(0,1.22,-1.94),43)
			else:
				if not mark.has("flare"):shot("flare")
				follow(Vector3(7.38,1.19,-3.56),Vector3(0,1.21,.04),34)
		if not p.airborne:
			if contact<0:
				contact=i
				shot("touch")
			if i-contact<113:
				follow(Vector3(7.38,1.19,-3.56),Vector3(0,1.21,.04),34)
			elif (p.guidance==p.Guidance.PARKING and p.position.x>-25.35) or mark.has("stand"):
				if not mark.has("stand"):shot("stand")
				if in_movie:
					cam.global_position=Vector3(-29.4,7.6,11.4)
					cam.look_at(Vector3(-22.3,1.14,9.1))
					cam.fov=43
					cam.make_current()
			else:
				follow(Vector3(-6.91,2.71,5.98))
		if not p.airborne and p.guidance==p.Guidance.TAXI:break
		await physics_frame
	check(contact>0 and p.position.distance_to(p.PARK)<.2 and p.last_impact==0,"return to apron")
	shot("park")
	measured=false
	var elapsed=(Time.get_ticks_msec()-start)*.001
	if costs.size()>100:
		costs.sort()
		print("ROUTE seconds ",elapsed," frames ",costs.size()," p50 ",costs[costs.size()/2]," p95 ",costs[floori(costs.size()*.95)]," p99 ",costs[floori(costs.size()*.99)]," peak ",costs[-1])
	await press("board")
	await segment(130,Vector3(6.68,2.74,-5.67),Vector3(6.1,3.92,-7.1))
	check(not game.flying and game.player.active,"back on foot")
	shot("end")
	var log=FileAccess.open(qa_dir+"/film.json",FileAccess.WRITE)
	log.store_string(JSON.stringify(mark))
	log.close()
	await finish()


func finish():
	if process_frame.is_connected(record):process_frame.disconnect(record)
	await game.sound.drain()
	game.queue_free()
	await process_frame
	await process_frame
	quit(errors.size())
