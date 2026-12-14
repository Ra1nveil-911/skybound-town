extends "res://tests/moonmirror_film.gd"

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/harvest-scene.cfg"
	game.hud.save_path=qa_dir+"/harvest-pref.cfg"
	root.add_child(game)
	await physics_frame
	game.add_child(lens)
	game.hud._begin()
	game.hud.hide()
	game.player.hide()
	game.player.active=false
	game.weather.cycle=false
	await shot("field",Vector3(34,22,45),Vector3(13,3,74),56,15.4)
	await shot("mill",Vector3(17.6,5,54.8),Vector3(12,8.1,74),60,9.55)
	await shot("west",Vector3(-13,8,79),Vector3(12,4,68),55,16.)
	await shot("crossroads",Vector3(36.4,4.9,46.4),Vector3(22,3,49.5),55,10.3)
	await shot("orchard",Vector3(6,4,37),Vector3(21,3,58),58,9.7)
	await shot("night",Vector3(-.5,4,9.4),Vector3(0,1.95,-3),63,22.2)
	await shot("market",Vector3(-12,8.8,21.3),Vector3(-2.36,2,2),58,21.)
	await shot("lane",Vector3(-3,2.41,27),Vector3(3,3,41),61,20.48)
	await shot("nightfield",Vector3(29,9,53),Vector3(13,4.87,72),55,19.95)
	await shot("port",Vector3(59,6,165),Vector3(67,0,142),54,20.75)
	await shot("tide",Vector3(90,5.4,162),Vector3(62,-2.5,148),62,10.2)
	await shot("channel",Vector3(7,7.8,264),Vector3(61,-3,146),62,10.64)
	game.weather.storm=1.
	await shot("gale",Vector3(79,4.2,208),Vector3(111,-3,304),58,14.4)
	await game.sound.drain()
	quit(errors.size())
