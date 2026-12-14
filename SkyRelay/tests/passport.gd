extends "res://tests/last_post.gd"

func _run():
	capture="--capture" in OS.get_cmdline_user_args()
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/book-empty.cfg"
	game.hud.save_path=output+"/book-options.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/book.cfg"
	bind_game()
	await settle(10)
	await tap(KEY_ENTER)
	await settle(12)
	await tap(KEY_J)
	ui.buttons.album.pressed.emit()
	await settle(2)
	expect(ui.mode==ui.PanelState.ALBUM and game.paused,"open travel journal")
	await snap("album")
	ui.album.select(3)
	expect(ui.album.action.disabled,"no future postcards")
	await tap(KEY_ESCAPE)
	expect(ui.mode==ui.PanelState.JOURNAL,"back to journal")
	await tap(KEY_J)
	await position_at(ui.tideglass.SITES[0]+Vector3.UP*.12)
	await tap(KEY_E)
	expect(ui.mode==ui.PanelState.TIDEGLASS,"read first chart")
	await snap("chart-paper")
	await tap(KEY_E)
	await tap(KEY_E)
	expect(game.navigation_goal(game.player.position)[0] in ui.tideglass.PLACES,"chart first before unopened mail")
	ui.tideglass.data.sheets=7
	await position_at(ui.tideglass.SITES[3]+Vector3.UP*.11)
	await tap(KEY_E)
	expect(ui.mode==ui.PanelState.TIDEGLASS,"align stars")
	await snap("optics")
	await tap(KEY_ESCAPE)
	game.plane.park(true)
	await position_at(last.POST+Vector3.UP*.09)
	await tap(KEY_E)
	expect(ui.mode==ui.PanelState.AIR_LOG,"mountain log")
	await snap("airlog")
	await tap(KEY_ESCAPE)
	await tap(KEY_J)
	ui.buttons.album.pressed.emit()
	ui.album.select(0)
	await tap(KEY_E)
	await settle(3)
	expect(game.navigation_goal(game.player.position).is_empty(),"independent exploration")
	game.prepare_departure()
	last.data.ending=1
	last.data.step=last.Step.COMPLETE
	last.data.follow=false
	last.data.runs=1
	last.refresh()
	game.weather.cycle=false
	game.weather.hour=9.2
	await settle(8)
	for i in 5:
		var actor=game.residents.actors[i]
		var p:Vector3=actor.global_position
		await position_at(p+Vector3(0,.12,1.1))
		if i==0:
			await tap(KEY_E)
			await tap(KEY_ESCAPE)
			expect(last.data.letters==0,"postcards are collected only at dialogue end")
		await tap(KEY_E)
		expect(game.speaker==i and game.taking_reply and game.speech[0]==ui.album.NOTES[i][0],"resident letter "+str(i))
		if i==0:await snap("resident")
		await tap(KEY_E)
		await tap(KEY_E)
		expect(last.data.letters&(1<<i),"archive letter "+str(i))
	await tap(KEY_J)
	ui.buttons.album.pressed.emit()
	ui.album.select_letter(2)
	await snap("album-post")
	expect(ui.album.message.text.contains("苍月草") and last.data.letters==31,"read archived postcards")
	await tap(KEY_ESCAPE)
	await tap(KEY_J)
	await restart()
	bind_game()
	expect(last.data.letters==31 and last.data.ink==31,"postcard save")
	await tap(KEY_J)
	ui.buttons.lantern_notes.pressed.emit()
	await tap(KEY_1)
	expect(last.step==last.Step.LETTER and last.data.letters==31 and last.tracking,"replay retains letters and restores tracking")
	await game.sound.drain()
	print("ALBUM ",checks.size()," failures ",failures)
	quit(failures.size())
