extends "res://tests/letter_walk.gd"

func follow(label:String, goal:Vector3) -> bool:
	ui.atlas.location=game.player.position
	var route=ui.atlas.road_to(goal)
	var steps=[]
	for v in route:steps.append([v.x,v.y])
	if steps.is_empty():
		expect(false,"no path "+label)
		return false
	var clear=await walk(label,steps)
	if not clear:print("Route ",steps)
	return clear

func _run():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/street-new.cfg"
	game.hud.save_path=output+"/street-options.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/street-run.cfg"
	ui=game.hud
	story=game.story
	await settle()
	await tap(KEY_ENTER)
	var gate=Vector3(-3,.09,19.65)
	for id in [1,2,3,0,4,5,7,8,13,14,11,9,10,6,12]:
		await position_at(gate)
		var label=game.rooms.LABELS[id]
		if not await follow(label,game.rooms.ENTRY[id]):continue
		await tap(KEY_Q)
		expect(game.rooms.inside==id,"threshold "+label)
		if game.rooms.inside>=0:
			await tap(KEY_Q)
			await settle()
		await follow("return from "+label,gate)
	await position_at(gate)
	if await follow("rental dock",game.boats.BOARD[0]):
		expect(game.boats.mooring==0,"board from highlighted trail")
		await follow("from rental dock",gate)
	print("STREET GUIDE ",checks.size()," ",failures)
	await game.sound.drain()
	quit(failures.size())
