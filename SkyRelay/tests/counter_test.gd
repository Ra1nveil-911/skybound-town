extends "res://tests/experience.gd"

func visit(index):
	if game.rooms.inside>=0:await press("door")
	game.player.reset_to(game.rooms.ENTRY[index]+Vector3.UP*.22,0)
	for i in 36:await physics_frame
	await press("door")
	check(game.rooms.inside==index,"entered "+str(index))
	Input.action_press("walk_forward")
	for i in 105:await physics_frame
	Input.action_release("walk_forward")
	for i in 5:await physics_frame
	await press("counter")
	check(game.hud.mode==game.hud.PanelState.COUNTER,"welcome "+str(index))

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/new-wallet.cfg"
	game.hud.save_path=qa_dir+"/options.cfg"
	root.add_child(game)
	await physics_frame
	game.journal.save_file=qa_dir+"/wallet.cfg"
	game.hud._begin()
	var box=game.counter
	var ui=game.hud
	await visit(7)
	check(not box.job.disabled and box.sale.disabled,"first errand before purchase")
	await snap("collect")
	box.deliver()
	check(box.data.parcel==0 and box.target()[0]=="晨钟教堂","destination")
	await press("door")
	await press("map")
	check(ui.atlas.destination[0]=="晨钟教堂" and ui.atlas.road_to(game.rooms.ENTRY[6]).size()>=8,"directions to chapel")
	await snap("atlas")
	await press("map")
	await visit(6)
	await snap("deliver")
	box.deliver()
	box.deliver()
	check(box.data.coins==8 and box.data.parcel==-1,"no double payment")
	await visit(7)
	box.buy()
	box.buy()
	check(box.data.keepsakes==4 and box.data.coins==3,"single purchased book")
	await press("pause_village")
	await visit(3)
	box.enter()
	for i in 21:await physics_frame
	check(box.home and box.ornaments[2].visible and game.player.is_on_floor(),"book delivered to loft")
	await snap("loft")
	var hour=game.weather.hour
	await press("examine")
	check(absf(game.weather.hour-hour)>.5,"rest at home")
	await press("door")
	check(game.rooms.inside==-1 and not box.home and game.player.position.distance_to(game.rooms.ENTRY[3])<1,"leave for inn")
	var j=preload("res://journal.gd").new()
	j.save_file=game.journal.save_file
	j.restore()
	check(j.daily==box.data,"reloaded inventory")
	j.free()
	await game.sound.drain()
	quit(errors.size())
