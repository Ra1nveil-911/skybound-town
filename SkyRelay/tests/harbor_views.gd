extends "res://tests/lightcheck.gd"
func run():
	world=load("res://village.tscn").instantiate()
	world.journal.save_file=qa_dir+"/vistas-empty.cfg"
	world.hud.save_path=qa_dir+"/vistas-empty-options.cfg"
	root.add_child(world)
	await physics_frame
	world._set_paused(false)
	world.player.active=false
	world.player.hide()
	camera=Camera3D.new()
	world.add_child(camera)
	camera.current=true
	camera.fov=52
	world.hud.hide()
	await shot("orange",Vector3(18.16,4.25,42.64),Vector3(12.4,3.85,27.9),9.62)
	await shot("mariners",Vector3(65.2,5.9,100.8),Vector3(83.0,5.19,107.07),15.91)
	await shot("seafox",Vector3(76.6,1.44,167.3),Vector3(69.71,-1.5,159.87),10.53)
	await shot("south",Vector3(46,24,131),Vector3(73,3,104),16.26)
	await shot("orchard",Vector3(23,19,52),Vector3(7,3,24),10.11)
	await shot("night_port",Vector3(68.33,3.0,102.19),Vector3(81.83,4.63,107.23),18.11)
	await shot("ridge",Vector3(-99,19.1,-32),Vector3(-85,18.4,-79),10.75)
	await shot("cliff",Vector3(46,14.5,-74),Vector3(56,14,-105),10.31)
	await shot("shore",Vector3(109,28,174),Vector3(77,5,103),15.87)
	await world.sound.drain()
	quit()
