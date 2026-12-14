extends "res://tests/last_post.gd"

func _run():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/intro-blank.cfg"
	game.hud.save_path=output+"/intro-opts.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/intro.cfg"
	bind_game()
	await settle()
	await tap(KEY_4)
	await tap(KEY_E)
	last.data.step=last.Step.POST
	last.data.buoys=7
	last.data.traces=7
	last.data.notes=3
	last.persist()
	await restart()
	bind_game()
	await settle(28)
	expect(game.plane.at_summit() and game.can_board() and game.player.is_on_floor(),"resume on summit stand")
	expect(last.step==last.Step.POST and game.navigation_goal(game.player.position)[1]==last.POST,"resume next to radio")
	if await walk("through gate",[[91.45,-146.5],[87,-145.25]]):
		await tap(KEY_E)
		expect(page.page=="signal","resume signal")
		await tap(KEY_1)
		await tap(KEY_E)
		expect(last.step==last.Step.RETURN,"return due")
	await restart()
	bind_game()
	await settle(26)
	expect(game.can_board() and game.plane.at_summit() and last.step==last.Step.RETURN,"restore return flight")
	ui._title()
	await tap(KEY_1)
	await tap(KEY_E)
	await settle()
	expect(not last.tracking and not game.plane.at_summit() and game.can_board(),"choose unrelated chapter")
	ui._title()
	await tap(KEY_4)
	await tap(KEY_E)
	await settle(24)
	expect(game.plane.at_summit() and game.can_board() and last.tracking,"chapter selection restores correct plane")
	last.launched_from=0
	game.plane.position=Vector3(-41,.02,-30)
	last.landed()
	expect(last.step==last.Step.RETURN,"a local circuit cannot skip the return")
	last.restore_airfield()
	await settle(22)
	if failures.is_empty():await fly_to(false)
	expect(last.step==last.Step.REPLY and last.data.choice==0,"land with an archived reply")
	await game.sound.drain()
	print("HOMEWARD CHECKPOINTS ",failures)
	quit(failures.size())
