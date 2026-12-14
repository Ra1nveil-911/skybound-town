extends SceneTree

var qa_dir = OS.get_environment("SKYBOUND_TEST_DIR") if OS.has_environment("SKYBOUND_TEST_DIR") else OS.get_user_data_dir().path_join("qa")

var world
var camera
func _initialize():
	DirAccess.make_dir_recursive_absolute(qa_dir)
	call_deferred("run")

func shot(tag, point, target, hour):
	world.weather.hour=hour
	world.weather.cycle=false
	world.weather.advance(0.0)
	camera.position=point
	camera.look_at(target)
	for i in 5:
		camera.make_current()
		await process_frame
	camera.make_current()
	await RenderingServer.frame_post_draw
	if root.get_camera_3d()!=camera:
		print("Camera overridden: ",root.get_camera_3d())
		quit(1)
		return
	var img=root.get_texture().get_image()
	img.save_png(qa_dir + "/"+tag+".png")
	print(tag," ",world.weather.time_label()," daylight ",world.weather.daylight," primitives ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

func run():
	world=load("res://village.tscn").instantiate()
	world.journal.save_file=qa_dir + "/light.cfg"
	world.hud.save_path=qa_dir + "/light-options.cfg"
	root.add_child(world)
	await physics_frame
	world._set_paused(false)
	world.player.active=false
	world.player.hide()
	camera=Camera3D.new()
	world.add_child(camera)
	camera.current=true
	camera.fov=53
	for child in world.get_children():
		if child is CanvasLayer:child.hide()
	await shot("waterfall", Vector3(45,14.5,-74), Vector3(56,14,-105), 10.31)
	await shot("port",Vector3(100,29,160),Vector3(75,3,97),14.65)
	await shot("beacon",Vector3(137,23,125),Vector3(109,14,86),15.35)
	await shot("villas",Vector3(18,9,66),Vector3(4,3,40),10.8)
	await shot("valley",Vector3(-75,39,92),Vector3(0,4,-8),16.3)
	await shot("evening",Vector3(8,8,23),Vector3(-4,3,-4),17.6)
	await shot("night",Vector3(-43,9,65),Vector3(-36,3,-10),22.2)
	await shot("lakeside",Vector3(12,4,21),Vector3(21,1,5),10.5)
	await shot("baker",Vector3(-6.05,1.64,13.6),Vector3(-7.13,1.15,10.75),10.5)
	await shot("mainstreet",Vector3(-2,2.9,8.4),Vector3(0,1,-2),9.65)
	await shot("summit",Vector3(-24,74,-129),Vector3(-11,55,-157),10.5)
	await shot("showcase",Vector3(-35.5,7.4,20.5),Vector3(-13,2.8,2.7),9.8)
	var t=Time.get_ticks_msec()
	for i in 180:
		if not camera.current:camera.make_current()
		await process_frame
	print("BENCH ",(Time.get_ticks_msec()-t)/180.0," ms/frame")
	await world.sound.drain()
	quit()
