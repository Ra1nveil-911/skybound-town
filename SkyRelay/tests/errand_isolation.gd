extends "res://tests/last_post.gd"

func _run():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/coda-blank.cfg"
	game.hud.save_path=output+"/coda-options.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/coda-active.cfg"
	bind_game()
	await settle()
	await tap(KEY_4)
	await tap(KEY_E)
	await tap(KEY_E)
	await tap(KEY_2)
	rescue.data.step=rescue.Step.COMPLETE
	rescue.data.follow=false
	rescue.data.ending=0
	for i in [13,14]:
		var coda=0 if i==13 else 2
		rescue.data.coda=coda
		await door(i)
		expect(last.tracking and not rescue.tracking and rescue.coda==coda and ui.mode!=ui.PanelState.GALE,"no unsolicited switch in "+str(i))
		if game.paused:await tap(KEY_ESCAPE)
		await tap(KEY_Q)
		await settle()
		rescue.data.follow=false
	rescue.data.coda=0
	await tap(KEY_J)
	ui.buttons.gale_notes.pressed.emit()
	await tap(KEY_2)
	await settle()
	expect(rescue.after and rescue.tracking and not last.tracking,"explicit coda start")
	await door(13)
	expect(ui.mode==ui.PanelState.GALE and rescue.coda==2,"coffee order")
	await tap(KEY_E)
	await tap(KEY_Q)
	await settle()
	await door(14)
	expect(ui.mode==ui.PanelState.GALE and rescue.coda==3,"tavern handoff")
	await game.sound.drain()
	quit(failures.size())
