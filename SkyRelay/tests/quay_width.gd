extends "res://tests/letter_walk.gd"

func _run():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/quay-blank.cfg"
	game.hud.save_path=output+"/quay-options.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/quay-walk.cfg"
	ui=game.hud
	story=game.story
	await settle()
	await tap(KEY_ENTER)
	for offset in [-.34,0.,.34]:
		var z=118.15+offset
		for side in [-1,1]:
			await position_at(Vector3(65,.47,z))
			var label="ramp %d, offset %.2f "%[side,offset]
			if await walk(label+"to shop",[[65+side*3.88,z]]):
				await walk(label+"to pier",[[65,z]])
	await game.sound.drain()
	print("QUAY ",checks.size()," ",failures)
	quit(failures.size())
