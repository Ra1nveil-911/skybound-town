extends "res://tests/last_post.gd"

var lens:=Camera3D.new()

func view(label,eye,aim,angle,hour):
	game.weather.hour=hour
	game.weather.advance(0.)
	lens.global_position=eye
	lens.look_at(aim)
	lens.fov=angle
	lens.make_current()
	game.island.detail.update_view(eye)
	await settle(3)
	await snap(label)

func _run():
	capture=true
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/views-blank.cfg"
	game.hud.save_path=output+"/views-options.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/views-current.cfg"
	bind_game()
	game.add_child(lens)
	await settle(16)
	await snap("title")
	await tap(KEY_4)
	await snap("record")
	await tap(KEY_E)
	await settle(12)
	await snap("start")
	await tap(KEY_E)
	await snap("invitation")
	await tap(KEY_2)
	await tap(KEY_M)
	await snap("routes")
	await tap(KEY_M)
	await tap(KEY_J)
	await snap("journal")
	await tap(KEY_J)
	last.show_page("mill")
	await snap("mill")
	await tap(KEY_ESCAPE)
	game.weather.cycle=false
	game.weather.fog=.1
	game.weather.rain=0.
	if "--panels" not in OS.get_cmdline_user_args():
		ui.hide()
		game.player.hide()
		game.player.active=false
		await view("balloon",Vector3(22.5,6.6,24.7),Vector3(36,6.8,8.8),50.,10.45)
		await view("balloon-bank",Vector3(47.3,5.4,22.4),Vector3(29.,6.1,7.),53.,16.24)
		await view("lighthouse",Vector3(132.,14.,113.),Vector3(115.,18.,88.),47.,10.5)
		await view("sunset",Vector3(92.,17.8,122.),Vector3(115.,18.,88.),42.,18.6)
		await view("summit",Vector3(43.,62.,-80.),Vector3(71.,30.,-129.),48.,10.56)
		await view("falls",Vector3(49.,37.,-52.),Vector3(64.,23.,-116.),43.,10.14)
		await view("post",Vector3(77.,34.,-152.),Vector3(88.,33.,-144.),54.,15.33)
		await view("grotto",Vector3(93.07,2.6,149.21),Vector3(100.,2.47,153.18),65.,10.53)
		await view("drawer",Vector3(113.42,2.92,159.13),Vector3(110.8,2.44,154),71.,14.8)
		await view("lookout",Vector3(108.27,17.34,154.2),Vector3(114.2,17.04,158),61.,18.41)
		await view("port",Vector3(70.,20.,182.),Vector3(107.,5.,143.),52.,10.34)
		last.data.step=last.Step.BUOYS
		last.refresh()
		await view("buoy",Vector3(28.,-.7,220.),Vector3(25.,-1.45,214.),51.,17.9)
		ui.show()
		game.player.show()
		game.player.active=true
		await position_at(boat.BOARD[1]+Vector3.UP*.13)
		await tap(KEY_F)
		expect(boat.active,"boat")
		if boat.active:
			boat.casting_off=false
			boat.helm.position=Vector3(25,-3,219)
			boat.helm.rotation.y=0.
			await settle(16)
			await snap("boat")
			await tap(KEY_M)
			await snap("sea")
			await tap(KEY_M)
			await tap(KEY_R)
	last.data.step=last.Step.REPLY
	last.conclude(0 if "--direct" in OS.get_cmdline_user_args() else 1)
	for i in 4:
		last.art.elapsed=6.75*i+2.4
		await snap("film"+str(i))
		if i==0 or i==3:
			last.art.elapsed=6.75*i+6.35
			await snap("out"+str(i))
	await tap(KEY_E)
	expect(not game.paused,"film closed")
	await game.sound.drain()
	quit(failures.size())
