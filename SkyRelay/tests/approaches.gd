extends "res://tests/boarding.gd"
func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir + "/approaches.cfg"
	game.hud.save_path=qa_dir + "/qa.cfg"
	root.add_child(game)
	await physics_frame
	game._set_paused(false)
	await press("board")
	var p=game.plane
	var cases=[]
	for k in 8:
		var angle=TAU*k/8.0
		var dist=12.5+7.0*(k%4)
		cases.append([Vector3(49+dist*cos(angle),19+18*(k%4),219+dist*sin(angle)),-angle,28])
	for k in 8:
		var h=130.0+7*(k%4)
		cases.append([Vector3(49.0-11*k,h,213.0+6*(k%4)),k*PI/4.0,30])
	for point in [Vector3(-42,21,27),Vector3(-135,24,-54),Vector3(103,20,80),Vector3(86,87,-140),Vector3(-103,27,88),Vector3(31,21,-50),Vector3(44,46,140),Vector3(0,18,210)]:
		cases.append([point,1.45,19])
	var swept=0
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
		var worst=0.0
		var time=0
		for i in 3800:
			if p.last_impact>0 or (not p.airborne and p.guidance==p.Guidance.TAXI):break
			var heading=p.rotation.y
			await physics_frame
			worst=maxf(worst,absf(angle_difference(p.rotation.y,heading)))
			time=i
		if worst>.05:swept+=1
		var ok=p.last_impact==0 and p.position.distance_to(p.PARK)<.4 and game.journal.landings==before+1
		check(ok,"approach %d from %s %.1fs" % [cases.find(route),route[0],time/60.])
		if not ok:print("Status ",p.position," stage ",p.waypoint," angle ",p.rotation.y," impact ",p.last_impact)
	check(swept==0,"no abrupt heading changes")
	print("TOTAL FAILURES ",errors)
	await game.sound.drain()
	quit(errors.size())
