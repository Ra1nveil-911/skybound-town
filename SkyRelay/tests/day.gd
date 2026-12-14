extends "res://tests/boarding.gd"

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir + "/day.cfg"
	game.hud.save_path=qa_dir + "/dayoptions.cfg"
	root.add_child(game)
	await physics_frame
	game._set_paused(false)
	game.weather.cycle=true
	for f in 60:await physics_frame
	var start=game.weather.hour
	var mem0=Performance.get_monitor(Performance.MEMORY_STATIC)
	var count=Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var minimum=1.0
	var maximum=0.0
	var dark=false
	var daylight=false
	var sounds=true
	var stood=true
	var lunch=false
	var supper=false
	var night_watch=false
	var residents=game.residents
	var shifts=residents.schedule
	var loose_feet=0
	var days:=8 if "--endurance" in OS.get_cmdline_user_args() else 1
	for i in 54000*days:
		await physics_frame
		if i%60==0:
			var hour=game.weather.hour
			if hour>=12.19 and hour<=12.44:
				lunch=lunch or (shifts.routes.all(func(r):return r.is_empty()) and shifts.duty.all(func(d):return d.ends_with("午餐")))
			if hour>=19.8 and hour<20.27:
				supper=supper or (shifts.goal[4]=="bar" and shifts.routes[4].is_empty())
			if hour>=22. and hour<=23.:
				night_watch=night_watch or (shifts.goal[4]=="beacon" and shifts.routes[4].is_empty())
			for actor in residents.actors:
				var feet=actor.global_position
				var ray=PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.32,feet-Vector3.UP*.3,1,shifts.excluded)
				var hit=game.get_world_3d().direct_space_state.intersect_ray(ray)
				if hit.is_empty() or game.island.water_at(feet)>feet.y+.17:
					if loose_feet<6:print("GROUND ",hour," ",actor.name," ",feet)
					loose_feet+=1
			minimum=minf(minimum,game.weather.daylight)
			maximum=maxf(maximum,game.weather.daylight)
			dark=dark or (game.weather.lanterns[0].visible and game.weather.beacon.light_energy>8)
			daylight=daylight or (not game.weather.lanterns[0].visible and game.weather.beacon.light_energy<.1)
			for voice in game.sound.loops.values():
				if not voice.playing:sounds=false
			stood=stood and game.player.is_on_floor() and game.player.position.is_finite() and game.player.position.distance_to(game.START)<.35
			if i%9000==0:print("Time ", game.weather.time_label(), " light ",game.weather.daylight, " nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		if (i+1)%54000==0:
			var index:=(i+1)/54000
			print("DIARY ",index," nodes ",Performance.get_monitor(Performance.OBJECT_NODE_COUNT)," memory ",Performance.get_monitor(Performance.MEMORY_STATIC))
			if days>1:
				check(lunch and supper and night_watch,"daily schedule "+str(index))
				check(minimum<.01 and maximum>.99 and daylight and dark,"light cycle "+str(index))
			if index<days:
				lunch=false
				supper=false
				night_watch=false
				daylight=false
				dark=false
				minimum=1.
				maximum=0.
	var mem1=Performance.get_monitor(Performance.MEMORY_STATIC)
	print("Time ",start," -> ",game.weather.hour," Memory ",mem0," -> ",mem1)
	check(abs(game.weather.hour-start)<.005,"%d s day wrap"%(900*days))
	check(minimum<.01 and maximum>.99 and daylight and dark,"dawn dusk street lamps and beacon")
	check(stood,"standing stable for %d steps"%(54000*days))
	check(lunch,"all residents reach lunch on foot")
	check(supper,"supper at tavern")
	check(night_watch,"lighthouse watch on foot")
	check(loose_feet==0,"resident feet on dry ground")
	check(sounds,"all audio players still running")
	check(count==Performance.get_monitor(Performance.OBJECT_NODE_COUNT),"stable scene tree")
	check(mem1-mem0<3145728,"memory growth under 3 MiB")
	await game.sound.drain()
	quit(errors.size())
