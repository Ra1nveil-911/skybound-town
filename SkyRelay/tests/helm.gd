extends "res://tests/rooms_test.gd"

func _run():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/helm-empty.cfg"
	game.hud.save_path=output+"/helm-settings.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/helm-test.cfg"
	await tap(KEY_ENTER)
	var b=game.boats
	print("Boards ",b.home_art)
	expect(b.home_art.size()==1,"gangplank")
	for i in 2:
		if b.active:b.leave(true)
		if i==1:
			game.player.reset_to(Vector3(65,.57,145),PI)
			for j in 24:await physics_frame
			key(KEY_W,true)
			key(KEY_SHIFT,true)
			for j in 330:
				await physics_frame
				if game.player.position.z>159.65:break
			key(KEY_W,false)
			key(KEY_SHIFT,false)
			expect(game.player.position.z>159.6 and not game.player.swimming,"walk down pier")
		else:
			game.player.reset_to(b.BOARD[i]+Vector3.UP*.23,0)
		for j in 42:await physics_frame
		print("Pier ",i," ",game.player.position," ",game.prompt.text)
		expect(b.mooring==i and game.player.is_on_floor(),"pier %d"%i)
		await snap("board%d"%i)
		await tap(KEY_F)
		expect(b.active and b.selected==i and b.chase.current,"take helm %d"%i)
		if i==0:expect(not b.home_art[0].visible and game.get_node("TownCollision/Footboards").disabled,"lift gangplank")
		if not b.active:continue
		for j in 4:await physics_frame
		print("Open ",b._clear_water(b.helm.position,b.helm.rotation.y))
		await snap("boat%d"%i)
		key(KEY_W,true)
		for j in 112:await physics_frame
		print("Sailing ",b.helm.position)
		expect(b.helm.position.distance_to(b.DOCK[i])>2.0,"sail %d"%i)
		if not absf(b.speed)>.2:
			key(KEY_W,false)
			continue
		await tap(KEY_F)
		expect(b.active,"no moving exit")
		await tap(KEY_C)
		await snap("away%d"%i)
		await tap(KEY_ESCAPE)
		var fixed=b.helm.position
		for j in 16:await physics_frame
		expect(fixed==b.helm.position,"pause")
		await tap(KEY_ESCAPE)
		expect(b.chase.current and not game.player.active,"resume")
		key(KEY_W,false)
		key(KEY_SPACE,true)
		for j in 39:await physics_frame
		key(KEY_SPACE,false)
		expect(absf(b.speed)<.03,"anchor")
		key(KEY_S,true)
		for j in 31:await physics_frame
		key(KEY_S,false)
		expect(b.speed<-.1,"reverse")
		key(KEY_SPACE,true)
		for j in 30:await physics_frame
		key(KEY_SPACE,false)
		key(KEY_A,true)
		for j in 35:await physics_frame
		key(KEY_A,false)
		expect(absf(angle_difference(b.helm.rotation.y,b.YAW[i]))>.21,"turn")
		if i==0:
			expect(not b._clear_water(Vector3(12,0,7),0),"shallow shore")
		else:
			expect(not b._clear_water(Vector3(65,0,160),0),"mooring platform")
		if i==1:
			b.helm.position=Vector3(0,-3,b.OFFSHORE_LIMIT-18.)
			b.helm.rotation.y=PI
			b.casting_off=false
			key(KEY_W,true)
			key(KEY_SHIFT,true)
			var furthest:=0.
			var stopped:=false
			for tick in 770:
				await physics_frame
				furthest=maxf(furthest,b.helm.position.z)
				if b.limit or (tick>120 and b.speed<7.):stopped=true
			key(KEY_W,false)
			key(KEY_SHIFT,false)
			print("Outer current ",furthest," returned to ",b.helm.position)
			expect(not stopped and furthest>412. and b.helm.position.z<395.,"sea current turns smoothly")
		await tap(KEY_R)
		await tap(KEY_F)
		for j in 28:await physics_frame
		expect(not b.active and game.player.is_on_floor() and game.player.active and game.player.orbit_camera.current,"disembark")
		if i==0:expect(b.home_art[0].visible and not game.get_node("TownCollision/Boat").disabled,"restore gangplank")
	print("FINISH ",failures)
	await game.sound.drain()
	quit(failures.size())
