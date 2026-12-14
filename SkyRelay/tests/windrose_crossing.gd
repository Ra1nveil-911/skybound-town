extends "res://tests/gale_test.gd"

func _run():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/ferry-empty.cfg"
	game.hud.save_path=output+"/ferry-settings.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/ferry-result.cfg"
	ui=game.hud
	boat=game.boats
	rescue=game.gale
	await tap(KEY_ENTER)
	await settle(12)
	await position_at(boat.BOARD[1]+Vector3.UP*.1)
	await tap(KEY_F)
	expect(boat.active and boat.selected==1,"launch south port")
	await sail(Vector3(70,-3,192),1.6,"past harbor")
	await sail(Vector3(-10,-3,225),1.6,"westward")
	await sail(Vector3(-130,-3,232),1.6,"south of shore")
	await sail(boat.ISLET_DOCK,1.85,"approach hidden inlet")
	expect(boat.island_stop() and not boat.dockable(),"distinguish home and island")
	await tap(KEY_F)
	await settle(23)
	expect(not boat.active and boat.waiting_at_islet and game.player.is_on_floor(),"walk off ship")
	expect(game.journal.travel.found and game.drop.on_islet,"discover shore")
	expect(rescue.step==rescue.Step.IDLE and game.lantern.step==game.lantern.Step.IDLE,"no story gain")
	await tap(KEY_F)
	expect(boat.active and not boat.waiting_at_islet and boat.helm.position.distance_to(boat.ISLET_DOCK)<1.,"reboard same boat")
	await sail(Vector3(-130,-3,232),1.6,"leaving island")
	await sail(Vector3(-10,-3,225),1.6,"eastward")
	await sail(Vector3(70,-3,192),1.6,"back to harbor")
	await sail(boat.DOCK[1],1.5,"original berth")
	await tap(KEY_F)
	await settle(14)
	expect(not boat.active and game.player.position.distance_to(boat.BOARD[1])<.6,"land at original ramp")
	for keycode in [KEY_M,KEY_L,KEY_X]:await tap(keycode)
	expect(game.drop.active and game.drop.pad_index==14,"new island ticket")
	await settle(620)
	expect(game.player.is_on_floor() and game.player.position.distance_to(game.windrose.CENTER)<.4 and not game.drop.active,"return to rose by parachute")
	var saved=preload("res://journal.gd").new()
	saved.save_file=game.journal.save_file
	root.add_child(saved)
	saved.restore()
	expect(saved.travel.landings==1 and saved.travel.found and saved.landings==0,"travel saved separately")
	saved.free()
	for keycode in [KEY_M,KEY_1,KEY_E]:await tap(keycode)
	await settle(12)
	expect(game.can_board() and game.player.is_on_floor(),"mail coach back to airfield")
	await game.sound.drain()
	print("CROSSING ",failures)
	quit(failures.size())
