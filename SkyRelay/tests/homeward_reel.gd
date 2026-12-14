extends "res://tests/last_post.gd"

var lens:=Camera3D.new()
var frames:=0
var light
var aircraft
var strip

func record(n:int,tag:String,shot:Callable=Callable()):
	print("VIEW ",tag," ",frames,"  ",root.get_camera_3d().name)
	for i in n:
		if shot.is_valid():shot.call(i/float(n-1))
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		if i==n/2:
			image.save_png(output.path_join(tag+".png"))
		var next=image.save_jpg(output.path_join("shot-%04d.jpg"%frames),.967)
		if next!=OK:
			print("FAIL capture ",next)
			quit(1)
			return
		frames+=1
		await process_frame

func time_of_day(hour:float):
	light.hour=hour
	light.cycle=false
	light.dynamic=false
	light.rain=0.
	light.fog=.048
	light.advance(0.)

func frame_view(eye:Vector3,aim:Vector3,angle:float):
	lens.position=eye
	lens.fov=angle
	lens.look_at(aim)
	lens.make_current()
	game.island.detail.update_view(eye)

func _run():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/reel-fresh.cfg"
	game.hud.save_path=output+"/reel-options.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/reel-used.cfg"
	bind_game()
	light=game.weather
	aircraft=game.plane
	game.add_child(lens)
	time_of_day(10.08)
	await settle(40)
	await record(60,"home")
	await tap(KEY_4)
	await tap(KEY_E)
	await settle(16)
	await tap(KEY_E)
	await tap(KEY_2)
	ui.hide()
	await position_at(Vector3(36,.24,11.18))
	await tap(KEY_F)
	expect(game.balloon.active,"balloon lift")
	key(KEY_W,true)
	await settle(55)
	await record(90,"starwind",func(t):
		var b:Vector3=game.balloon.balloon.position
		frame_view(Vector3(19.+t*4.,b.y+7.,23.+t*2.),b+Vector3.UP*6.,45.))
	key(KEY_W,false)
	game.balloon.reset_ride()
	game.player.active=false
	time_of_day(14.12)
	await record(75,"tower",func(t):frame_view(Vector3(138.-12.*t,17.+4.*t,117.),Vector3(115.,19.,88.),43.5))
	last.data.step=last.Step.CAVE
	last.refresh()
	await position_at(Vector3(93.4,1.,150.2),-1.97)
	game.player.active=true
	game.player._update_view()
	await settle(8)
	key(KEY_W,true)
	await record(78,"passage")
	key(KEY_W,false)
	await settle(7)
	last.chime(0)
	time_of_day(17.86)
	await record(57,"dusk",func(t):frame_view(Vector3(107.7+t*1.91,17.77,153.95),Vector3(113.28,17.02,157.59),49.))
	time_of_day(15.46)
	last.data.step=last.Step.BUOYS
	last.refresh()
	await position_at(boat.BOARD[1]+Vector3.UP*.12)
	await tap(KEY_F)
	expect(boat.active,"sail")
	key(KEY_W,true)
	await settle(170)
	await record(90,"rescue",func(t):
		var p:Vector3=boat.helm.position
		frame_view(p+Vector3(8.4-t*6.,3.3+t*2.1,8.5),p+Vector3(0,2.06,-1.4),46.5))
	key(KEY_W,false)
	game.prepare_departure()
	last.data.step=last.Step.ASCENT
	last.refresh()
	time_of_day(10.37)
	await settle(8)
	await tap(KEY_F)
	key(KEY_SHIFT,true)
	for i in 800:
		await physics_frame
		if aircraft.airborne:break
	key(KEY_SHIFT,false)
	await tap(KEY_G)
	expect(aircraft.airborne and aircraft.to_summit,"ascent")
	await record(90,"updraft",func(t):frame_view(aircraft.to_global(Vector3(-7.2,3.4+t*2.5,7.25)),aircraft.to_global(Vector3(0,1.44,-.75)),44.))
	aircraft.restore_view()
	ui.show()
	for i in 2600:
		await physics_frame
		if aircraft.waypoint>=2 and aircraft.position.z<8.:break
	print("AT ",aircraft.position)
	await record(90,"approach")
	ui.hide()
	for i in 1300:
		if aircraft.position.z< -68. or not aircraft.airborne:break
		await physics_frame
	await record(90,"runway",func(t):frame_view(aircraft.to_global(Vector3(4.75-2.5*t,4.7+1.6*t,10.9)),aircraft.to_global(Vector3(0,1.5,-3.6)),49.))
	for i in 1700:
		if game.can_leave() or aircraft.last_impact>0.:break
		await physics_frame
	expect(aircraft.at_summit() and game.can_leave() and aircraft.last_impact==0,"land on strip")
	await tap(KEY_F)
	await settle(6)
	await record(60,"runway36",func(t):frame_view(Vector3(53.+6.*t,44.-t*3.,-107.-6.*t),Vector3(78.,31.,-141.),45.))
	time_of_day(19.58)
	last.data.ending=1
	last.data.step=last.Step.COMPLETE
	last.data.follow=false
	last.refresh()
	await record(60,"village",func(t):frame_view(Vector3(-3.+t*1.7,9.1-2.*t,13.-3.*t),Vector3(0,2.6,-1.6),54.))
	print("REEL ",frames," ",failures)
	await game.sound.drain()
	quit(failures.size())
