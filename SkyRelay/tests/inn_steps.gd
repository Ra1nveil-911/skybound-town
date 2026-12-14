extends "res://tests/letter_walk.gd"
func _run():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/stair-blank.cfg"
	game.hud.save_path=output+"/stair-settings-blank.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/stair-run.cfg"
	await tap(KEY_ENTER)
	for x in [9.08,9.25,9.5]:
		await position_at(Vector3(x,.18,-5.31))
		for i in 3:
			if not await walk("climb %.2f %d"%[x,i],[[x,-6.25],[x,-9.88]]):break
			if not await walk("descend %.2f %d"%[x,i],[[x,-6.25],[x,-5.31]]):break
	print("INN ",checks.size()," ",failures)
	await game.sound.drain()
	quit(failures.size())
