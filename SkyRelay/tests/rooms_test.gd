extends "res://tests/journey.gd"
func snap(label):
	if not "--capture" in OS.get_cmdline_user_args():return
	for j in 4:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label+".png"))

func _run():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/blank-house.cfg"
	game.hud.save_path=output+"/blank-house-settings.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/rooms.cfg"
	await tap(KEY_ENTER)
	var room=game.rooms
	for i in room.LABELS.size():
		game.player.reset_to(room.ENTRY[i]+Vector3.UP*.35,0)
		for j in 37:await physics_frame
		var at=game.player.position
		print("Entry ",i," ",at," ",game.prompt.text)
		expect(room.entry==i and game.player.is_on_floor() and not game.player.swimming,"door %d"%i)
		await tap(KEY_Q)
		for j in 12:await physics_frame
		expect(room.inside==i and game.player.is_on_floor() and game.player.active,"enter %d"%i)
		if room.inside!=i:continue
		await snap("room%d"%i)
		key(KEY_W,true)
		for j in 109:await physics_frame
		key(KEY_W,false)
		await tap(KEY_E)
		expect(room.near_table and game.entry.text==room.NOTES[i] and game.player.position.z>room.ORIGIN.z-.91,"counter %d"%i)
		await tap(KEY_ESCAPE)
		await tap(KEY_ESCAPE)
		await tap(KEY_Q)
		for j in 15:await physics_frame
		expect(room.inside==-1 and game.player.is_on_floor() and game.player.position.distance_to(at)<.42,"leave %d"%i)
	expect(game.journal.rooms.size()==room.LABELS.size(),"all interiors")
	print("FINISH ",failures)
	await game.sound.drain()
	quit(failures.size())
