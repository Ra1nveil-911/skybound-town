extends "res://tests/moonmirror_film.gd"
func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/survey.cfg"
	game.hud.save_path=qa_dir+"/survey-options.cfg"
	root.add_child(game)
	await physics_frame
	game.add_child(lens)
	game.hud._begin()
	game.hud.hide()
	game.weather.cycle=false
	await physics_frame
	var world=game.get_world_3d().direct_space_state
	for z in range(-12,31,2):
		var line=""
		for x in range(28,51,2):
			var ray=world.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,95,z),Vector3(x,-5,z),1))
			line+=" %4.1f"%(ray.position.y if ray else -9.)
		print(z,line)
	await shot("east",Vector3(42,48,35),Vector3(38,0,7),62,10.5)
	await shot("shore",Vector3(25,4,18),Vector3(36,3,10),64,10.5)
	await game.sound.drain()
	quit()
