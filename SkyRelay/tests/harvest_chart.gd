extends "res://tests/gale_test.gd"

func _run():
	capture="--capture" in OS.get_cmdline_user_args()
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/chart-blank.cfg"
	game.hud.save_path=output+"/chart-opts.cfg"
	root.add_child(game)
	ui=game.hud
	rescue=game.gale
	boat=game.boats
	await tap(KEY_ENTER)
	await settle(6)
	game.weather.cycle=false
	game.weather.hour=13.
	rescue.data.kit=1
	rescue.data.follow=true
	rescue._set_stage(rescue.Step.HARBOR)
	await position_at(boat.BOARD[1]+Vector3.UP*.08)
	await tap(KEY_F)
	expect(boat.active and boat.selected==1,"south port")
	boat.casting_off=false
	boat.helm.position=Vector3(132,-3,314)
	boat.helm.rotation.y=PI+.37
	boat.speed=8.
	game.weather.storm=1.
	key(KEY_W,true)
	await settle(28)
	key(KEY_W,false)
	expect(rescue.running and boat.helm.position.z>315,"underway east flare")
	await shot("offshore")
	await tap(KEY_M)
	var atlas=ui.atlas
	expect(game.paused and atlas.extent>335,"offshore chart")
	for point in rescue.DRIFT+rescue.EDDIES+[boat.DOCK[1]]:
		var pos=atlas.project(point)
		expect(pos.distance_to(Vector2(285,285))<260,"marker inside chart")
	await shot("chart")
	await tap(KEY_ESCAPE)
	boat.helm.position=Vector3(0,-3,416)
	await settle(3)
	expect("航区边缘" in game.prompt.text,"boundary during rescue")
	await game.sound.drain()
	quit(failures.size())
