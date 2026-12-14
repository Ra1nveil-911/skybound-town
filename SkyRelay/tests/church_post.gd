extends "res://tests/boarding.gd"


func walk_path(line:PackedVector2Array) -> bool:
	var p=game.player
	var ok=true
	Input.action_press("village_run")
	Input.action_press("walk_forward")
	for target in line:
		var closest=INF
		var stalled=0
		for i in 1450:
			var diff=target-Vector2(p.position.x,p.position.z)
			if diff.length()<.18:break
			if diff.length()<closest-.01:
				closest=diff.length()
				stalled=0
			else:stalled+=1
			if stalled>85:break
			p.rotation.y=atan2(-diff.x,-diff.y)
			await physics_frame
		if target.distance_to(Vector2(p.position.x,p.position.z))>.32 or p.swimming:
			print("BLOCKED ",target," at ",p.position)
			for i in p.get_slide_collision_count():
				var hit=p.get_slide_collision(i)
				var body=hit.get_collider()
				print("CONTACT ",body.name," ",body.shape_owner_get_owner(body.shape_find_owner(hit.get_collider_shape_index())).name," ",hit.get_position())
			ok=false
			break
	Input.action_release("walk_forward")
	Input.action_release("village_run")
	for i in 12:await physics_frame
	return ok


func desk(index:int) -> bool:
	await press("door")
	if game.rooms.inside!=index:return false
	Input.action_press("walk_forward")
	for i in 105:await physics_frame
	Input.action_release("walk_forward")
	for i in 5:await physics_frame
	await press("counter")
	if game.hud.mode!=game.hud.PanelState.COUNTER or game.counter.job.disabled:return false
	game.counter.deliver()
	await press("door")
	for i in 12:await physics_frame
	return game.rooms.inside==-1 and game.player.is_on_floor()


func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/blank-post.cfg"
	game.hud.save_path=qa_dir+"/post-options.cfg"
	root.add_child(game)
	await physics_frame
	game.journal.save_file=qa_dir+"/post-proof.cfg"
	game.hud._begin()
	game.player.reset_to(game.rooms.ENTRY[7]+Vector3.UP*.22,0)
	for i in 36:await physics_frame
	check(await desk(7) and game.counter.data.parcel==0,"score collected in bookshop")
	await process_frame
	check(game.hud.target.text.begins_with("晨钟教堂") and game.hud.headline.text=="归航钟谱","courier guidance on HUD")
	await press("map")
	var atlas=game.hud.atlas
	var line=atlas.road_to(game.rooms.ENTRY[6])
	print("ROUTE ",line)
	check(line.size()>10 and atlas.selected==9 and not atlas.known.has(9),"directions before first visit")
	await press("map")
	check(await walk_path(line),"walk every map segment from the bookshop to the lake")
	check(game.rooms.entry==6 and atlas.known.has(9) and atlas.known.has(8),"both stops discovered by walking")
	if game.rooms.entry==6:
		check(await desk(6) and game.counter.data.coins==8 and game.counter.data.parcel==-1,"score delivered on foot")
		await process_frame
		check(game.hud.headline.text==game.story.objective() and not game.hud.target.text.begins_with("晨钟教堂"),"original objective restored")
		check(game.player.position.distance_to(game.rooms.ENTRY[6])<1.,"return to chapel steps")
	await game.sound.drain()
	quit(errors.size())
