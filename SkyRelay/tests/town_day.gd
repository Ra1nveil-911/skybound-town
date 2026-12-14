extends "res://tests/boarding.gd"
var cam:=Camera3D.new()
var life
var people

func set_hour(h):
	game.weather.hour=h
	for i in 9:await physics_frame
	print("SHIFT ",h," ",life.duty," ",people.actors.map(func(a):return a.global_position))

func shot(label:String,eye:Vector3,point:Vector3,fov:=56.) -> void:
	if not "--capture" in OS.get_cmdline_user_args():return
	cam.global_position=eye
	cam.look_at(point)
	cam.fov=fov
	cam.make_current()
	game.hud.hide()
	for i in 6:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(qa_dir+"/"+label+".png")
	game.hud.show()
	game.player._update_view()
	if game.paused:game.hud._begin()

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/empty-town.cfg"
	game.hud.save_path=qa_dir+"/options.cfg"
	root.add_child(game)
	await physics_frame
	game.journal.save_file=qa_dir+"/town-day.cfg"
	game.hud._begin()
	game.add_child(cam)
	people=game.residents
	life=people.schedule
	game.weather.cycle=false
	for person in people.actors:check(person.player.has_animation("Walk") and person.player.has_animation("Work"),"Blender clips "+person.name)
	await set_hour(6.04)
	check(life.duty[1]=="烤面包" and game.daily.bakery.visible and game.daily.smoke[0].visible,"baker on duty")
	await shot("bake",Vector3(-3.9,5.15,18.5),Vector3(-9,3.43,8.5))
	await set_hour(8.1)
	check(life.duty[0]=="检查飞机" and life.duty[2]=="浇花" and game.daily.water.visible,"early shift")
	await shot("spray",Vector3(4.75,1.81,5.6),Vector3(6.9,1.12,2.58))
	await set_hour(11.42)
	game.weather.hour=11.49
	for i in 16:await physics_frame
	check(life.moving[0] and people.actors[0].active_clip==&"Walk","walking to plaza")
	var spot=people.actors[0].global_position
	game.player.reset_to(spot+Vector3(.87,.13,.48),0)
	for i in 7:await physics_frame
	await press("examine")
	check(game.speaker==0,"talk while walking")
	spot=people.actors[0].global_position
	for i in 24:await physics_frame
	check(spot.distance_to(people.actors[0].global_position)<.005,"speaker stays still")
	await press("pause_village")
	game.player.reset_to(Vector3(-21,.22,14.5),0)
	await set_hour(12.1)
	check(life.duty.all(func(d):return "午餐" in d),"lunch shift")
	check(people.actors[3].global_position.y<.23,"lunch at plaza level")
	var walk_time=0.
	var line=life.network.get_point_path(life.ids[life.places.job4],life.ids[life.places.terrace])
	for i in range(1,line.size()):walk_time+=line[i-1].distance_to(line[i])/life.PACE[4]
	var shift=life.TIMETABLE[4]
	var lunch_time=(shift[3][0]-shift[2][0])*game.weather.DAY_SECONDS/24.
	check(walk_time>0. and walk_time+10.<=lunch_time,"lake resident has time for lunch")
	await shot("lunch",Vector3(5.21,2.52,7.4),Vector3(0,1.06,1.28))
	await set_hour(16.06)
	check(life.duty[4]=="钓鱼" and life.duty[0]=="码头卸货" and life.duty[1]=="补货","afternoon duties")
	for i in 96:await physics_frame
	var feet=people.actors[4].global_position
	var bobber=game.daily.tools[1].to_global(Vector3(0,-.88,2.03))
	check(game.island.water_at(feet)<feet.y and Vector2(bobber.x-20,bobber.z-5).length()<6.6 and absf(bobber.y-.195)<.085,"dry pier and float in pond")
	await shot("dock",Vector3(23.8,2.42,11.84),Vector3(20.63,1.01,14.26),66.)
	await set_hour(19.23)
	check(life.goal[4]=="bar" and game.weather.lanterns[0].visible and game.daily.tavern_open,"tavern and lamps")
	await shot("tavern",Vector3(67.8,3,103.4),Vector3(79.2,3.2,107.6),55.)
	await set_hour(22.1)
	check(life.duty.count("休息")==4 and life.duty[4]=="灯塔值守","home and night watch")
	await set_hour(.16)
	check(life.goal[4]=="beacon","midnight duty")
	await set_hour(9.65)
	check(life.route_faults==0,"connected route graph")
	for i in 5:
		check(people.actors[i].global_position.distance_to(people.PEOPLE[i][2])<.11,"workplace "+str(i))
	# Opposite directions on the same centreline, even if the regular route is offset.
	var baker=people.actors[1].get_parent()
	baker.position=Vector3(-3.86,.001,21.8)
	life.routes[1].append(Vector2(-3.86,28.13))
	game.player.reset_to(Vector3(-3.86,.15,27.9),0.)
	for j in 12:await physics_frame
	Input.action_press("walk_forward")
	Input.action_press("village_run")
	var closest=INF
	var shifted=0.
	for j in 104:
		await physics_frame
		closest=minf(closest,baker.position.distance_to(game.player.position))
		shifted=maxf(shifted,absf(baker.position.x+3.86))
	Input.action_release("walk_forward")
	Input.action_release("village_run")
	print("PASSING ",game.player.position," ",baker.position," clearance ",closest," sidestep ",shifted)
	check(shifted>.58 and closest>=.595 and game.player.position.z<21.6,"pass oncoming baker without overlap")
	for j in 340:await physics_frame
	check(life.routes[1].is_empty() and absf(baker.position.z-28.13)<.08,"resume after sidestep")
	await game.sound.drain()
	quit(errors.size())
