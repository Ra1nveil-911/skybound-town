extends "res://tests/experience.gd"

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/cockpit.cfg"
	game.hud.save_path=qa_dir+"/options.cfg"
	root.add_child(game)
	await physics_frame
	game.hud._begin()
	await press("board")
	await press("seat_view")
	var p=game.plane
	check(p.in_cockpit(),"live cockpit")
	await snap("cockpit")
	for i in 4:
		p.seat.near=[.31,.425,.52,.58][i]
		p.seat.position.z=[.04,.125,.175,.22][i]
		p.seat.position.y=[2.47,2.65,2.59,2.63][i]
		p.seat.rotation.x=[-.21,-.243,-.286,-.21][i]
		await snap("option%d"%i)
	await game.sound.drain()
	quit(errors.size())
