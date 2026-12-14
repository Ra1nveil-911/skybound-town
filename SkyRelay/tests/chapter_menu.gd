extends "res://tests/letter_test.gd"

func _run():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/chapters-blank.cfg"
	game.hud.save_path=output+"/chapters-options.cfg"
	root.add_child(game)
	ui=game.hud
	game.journal.save_file=output+"/chapters.cfg"
	await settle()
	for id in ["letters","storm","echo","homeward"]:
		expect(ui.buttons.has(id) and ui.buttons[id].is_visible_in_tree(),"title offers "+id)
	await game.sound.drain()
	quit(failures.size())
