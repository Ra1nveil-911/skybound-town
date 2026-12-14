extends "res://tests/journey.gd"

func _run():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/blank-scope.cfg"
	game.hud.save_path=output+"/blank-settings.cfg"
	root.add_child(game)
	for i in 5:await physics_frame
	game._set_paused(false)
	game.journal.save_file=output+"/scopes.cfg"
	for i in 2:
		var site=game.story.art.get_node("Telescope%d"%i)
		game.player.reset_to(site.to_global(Vector3(0,.18,1.26)),site.rotation.y)
		for j in 18:await physics_frame
		await tap(KEY_E)
		expect(game.story.camera.current and game.hud.letter_panel.page=="scope","use scope %d"%i)
		expect(not game.story.data.get("outlook%d"%i,false),"unread until zoom %d"%i)
		var end=game.story.SIGHTLINES[i]
		var point=game.story.camera.position
		var space=game.get_world_3d().direct_space_state
		for j in 3:
			var foot=site.to_global(Vector3(.449*cos(TAU*j/3),0,.449*sin(TAU*j/3)))
			var support=space.intersect_ray(PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.1,foot-Vector3.UP*.07,1,[site.get_child(0).get_rid()]))
			expect(support and absf(support.position.y-foot.y)<.02,"tripod %d foot %d"%( [i,j] ))
		if i==1:
			var gap=false
			for j in 29:
				var sample=Vector3(-14.11,62.885,-145.56+j*.05)
				var ray=space.intersect_ray(PhysicsRayQueryParameters3D.create(sample+Vector3.UP*.06,sample-Vector3.UP*.025,1))
				if not ray:gap=true
			expect(not gap,"joined deck surface")
		var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(point,end,1))
		expect(not hit or hit.position.distance_to(end)<10.0,"unobstructed view %d"%i)
		var bearing=point.direction_to(end)
		bearing.y=0
		expect(bearing.normalized().dot(-site.global_basis.z)>.999,"model alignment %d"%i)
		for view in 2:
			for j in 4:await process_frame
			if "--capture" in OS.get_cmdline_user_args():
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(output.path_join("scope%d-%d.png"%[i,view]))
			if view==0:
				game.hud.buttons.scope_zoom.pressed.emit()
				expect(game.story.camera.fov<15,"zoom %d"%i)
				expect(game.story.data.get("outlook%d"%i,false) and game.hud.letter_panel.inscription.visible,"read note %d"%i)
		await tap(KEY_ESCAPE)
		expect(game.player.active and not game.story.camera.current,"exit scope %d"%i)
	await tap(KEY_J)
	game.hud.buttons.letter_notes.pressed.emit()
	game.hud.buttons.margins.pressed.emit()
	var content=game.hud.letter_panel.body.text
	expect(content.contains(game.story.MARGINS[0]) and content.contains(game.story.MARGINS[1]),"both journal entries")
	if "--capture" in OS.get_cmdline_user_args():
		for i in 4:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join("margins.png"))
	await tap(KEY_ESCAPE)
	expect(game.hud.letter_panel.page=="record","back to letter")
	await tap(KEY_ESCAPE)
	await tap(KEY_J)
	expect(game.player.active and not game.paused,"back to exploring")
	await game.sound.drain()
	quit(failures.size())
