extends "res://tests/boarding.gd"

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/blank.cfg"
	game.hud.save_path=qa_dir+"/no-options.cfg"
	root.add_child(game)
	await physics_frame
	game._set_paused(false)
	game.journal.save_file=qa_dir + "/acceptance.cfg"
	var p=game.plane
	await press("board")
	var cases=[
		[Vector3(-100,29,-50),1.2,19],
		[Vector3(-13,76,-145),.56,27],
		[Vector3(118,43,89),-1.6,28],
		[Vector3(65,12,146),2.5,21],
		[Vector3(23,19,0),-2.21,24],
		[Vector3(50,21,-93),2.86,18],
		[Vector3(-38,120,245),.8,32],
		[Vector3(46,38,205),3.0,29]]
	for route in cases:
		p.park()
		p.position=route[0]
		p.rotation.y=route[1]
		p.speed=route[2]
		p.last_impact=0
		p.airborne=true
		p.flying_time=8.0
		p.guidance=p.Guidance.MANUAL
		var before=game.journal.landings
		await press("return_home")
		for i in 5000:
			if p.last_impact>0 or (not p.airborne and p.guidance==p.Guidance.TAXI):break
			await physics_frame
		check(p.last_impact==0 and p.position.distance_to(p.PARK)<.4 and game.journal.landings==before+1, "return from "+str(route[0]))
		if p.airborne:print("Stuck ",p.position," ",p.waypoint," ",p.rotation.y)
	p.park()
	p.airborne=true
	p.position=Vector3(-41,8,78)
	p.rotation.y=0
	p.speed=14
	p.flying_time=10
	p.guidance=p.Guidance.MANUAL
	Input.action_press("walk_back")
	for i in 190:
		if not p.airborne:break
		await physics_frame
	Input.action_release("walk_back")
	check(not p.airborne and p.position.x < -38 and p.last_impact<=0,"manual landing")
	var flare = p.frame.flap
	for i in 20:await physics_frame
	print("MANUAL ROLLOUT flap ",flare," to ",p.frame.flap," pitch ",p.frame.attitude," speed ",p.speed)
	check(flare>.3 and p.frame.flap>=flare-.005,"keep landing flaps through manual rollout")
	check(p.frame.attitude<.05,"nose settles without a second rotation")
	Input.action_press("jump")
	for i in 90:await physics_frame
	Input.action_release("jump")
	check(p.speed<.1 and not p.airborne,"braking")
	check(p.frame.flap<.01 and p.frame.tail_running,"landing flaps stowed after braking")
	Input.action_press("village_run")
	for i in 205:
		await physics_frame
		if p.airborne:break
	Input.action_release("village_run")
	check(p.airborne and not p.frame.landing_roll and p.frame.flap>.1,"relaunch after manual landing")
	p.park()
	p.airborne=true
	p.position=Vector3(-4,43,5)
	p.speed=21
	p.flying_time=8
	p.guidance=p.Guidance.MANUAL
	p.rotation.y=0
	Input.action_press("strafe_right")
	Input.action_press("walk_forward")
	Input.action_press("village_run")
	for i in 74:await physics_frame
	check(p.position.y>50 and p.rotation.y<-.3 and p.speed>23,"turn, climb, power")
	Input.action_release("strafe_right")
	Input.action_release("walk_forward")
	Input.action_release("village_run")
	Input.action_press("walk_slow")
	Input.action_press("strafe_left")
	for i in 105:await physics_frame
	check(p.rotation.y>-.1 and p.speed<20,"decelerate, turn back")
	Input.action_release("walk_slow")
	Input.action_release("strafe_left")
	p.park()
	p.airborne=true
	p.position=Vector3(20,6,6)
	p.speed=10
	p.climb=-8
	p.flying_time=10
	p.guidance=p.Guidance.MANUAL
	for i in 170:
		if not p.airborne:break
		await physics_frame
	check(not p.airborne and p.position.distance_to(p.PARK)<.4 and p.last_impact>0,"water recovery")
	print("Summary ",errors)
	await game.sound.drain()
	quit(errors.size())
