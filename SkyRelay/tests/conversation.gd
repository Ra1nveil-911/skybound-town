extends "res://tests/boarding.gd"
func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir + "/blank-session.cfg"
	game.hud.save_path=qa_dir + "/blank-options.cfg"
	root.add_child(game)
	await physics_frame
	game._set_paused(false)
	game.journal.save_file=qa_dir + "/testprogress.cfg"
	var points=[Vector3(0,.19,1.83),Vector3(-8.9,.36,9.07),Vector3(-3,.71,-8.63),Vector3(8.91,.29,.76),Vector3(12.08,2.14,-11.5)]
	for i in 5:
		game.player.reset_to(points[i],0)
		for f in 15:await physics_frame
		print("Spot ",i," ",game.player.position," ",game.hud.hint.text)
		check(game.nearby==i and game.resident_near==-1 and game.player.is_on_floor(),"landmark prompt "+str(i))
		await press("examine")
		check(game.journal.sights.has(i) and game.speaker<0,"examine "+str(i))
	for i in 5:
		var loc=game.residents.PEOPLE[i][2]
		game.player.reset_to(loc+Vector3(0,.1,1.1),0)
		for f in 8:await physics_frame
		await press("examine")
		check(game.speaker==i and not game.player.active and game.residents.portrait.current,"speak "+str(i))
		if "--capture" in OS.get_cmdline_user_args():
			for f in 23:await physics_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(qa_dir + "/chat%d.png"%i)
		if i==0:
			var frozen=game.player.position
			Input.action_press("walk_forward")
			await press("board")
			for frame in 18:await physics_frame
			Input.action_release("walk_forward")
			check(game.player.position==frozen and not game.flying,"dialogue locks movement and boarding")
			game._set_paused(true)
			await press("pause_village")
			check(not game.paused and game.speaker==0 and not game.player.active,"dialogue after refocus")
			await press("pause_village")
			check(game.speaker==-1 and game.player.active and not game.journal.met.has(0),"dismiss without accepting")
			await press("examine")
		await press("examine")
		check(game.page==1,"clue "+str(i))
		await press("examine")
		check(game.speaker==-1 and game.player.active,"exit "+str(i))
		check(game.journal.selected==i,"track "+str(i))
		game.journal.advance(.02,game.journal.STAMPS[i][1],true)
		check(game.journal.stamps.has(i) and game.journal.selected==-1 and not game.journal.spinning[i].visible,"collect "+str(i))
	check(game.journal.stamps.size()==5 and game.journal.met.size()==5,"complete")
	var restored=load("res://journal.gd").new()
	root.add_child(restored)
	restored.save_file=game.journal.save_file
	restored.restore()
	check(restored.met.size()==5 and restored.stamps.size()==5 and restored.sights.size()==5,"progress saved")
	await game.sound.drain()
	print("Finished ",errors)
	quit(errors.size())
