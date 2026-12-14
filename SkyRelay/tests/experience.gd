extends "res://tests/boarding.gd"

func snap(label):
	if not "--capture" in OS.get_cmdline_user_args():return
	for i in 2:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(qa_dir+"/"+label+".png")

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/v11-blank.cfg"
	game.hud.save_path=qa_dir+"/options.cfg"
	root.add_child(game)
	game.journal.save_file=qa_dir+"/v11-progress.cfg"
	game.hud._begin()
	await physics_frame
	var p=game.plane
	var weather=game.weather
	var tape=game.get_node_or_null("FlightRecorder")
	check(p.get_node_or_null("Airframe/Seat")!=null,"pilot camera inside cockpit")
	check(tape!=null,"flight recorder installed")
	check(weather.has_method("forecast"),"weather system available")
	if not errors.is_empty():
		await game.sound.drain()
		quit(errors.size())
		return
	await press("board")
	await press("seat_view")
	check(p.seat.current and p.in_cockpit() and not p.frame.pieces.CockpitPilot.visible,"in seat and pilot head hidden")
	await snap("taxi")
	await press("switch_view")
	check(p.chase.current and p.frame.pieces.CockpitPilot.visible,"pilot visible in exterior")
	await press("switch_view")
	await press("pause_village")
	await press("pause_village")
	check(p.seat.current and p.in_cockpit(),"resume seat")
	weather.hour=13.4
	weather.advance(0)
	await snap("shower")
	Input.action_press("village_run")
	for n in 580:
		await physics_frame
		if p.airborne:break
	check(p.airborne and tape.active,"record on takeoff")
	for n in 59:await physics_frame
	Input.action_release("village_run")
	Input.action_press("strafe_left")
	for n in 28:await physics_frame
	check(abs(p.deck.stick.rotation.z)>.05 and p.deck.needles[0].rotation.z!=0,"live needles and control column")
	await snap("seat-bank")
	Input.action_release("strafe_left")
	check(abs(p.breeze)>.01 and weather.rain>.3,"free flight wind and rain")
	weather.hour=14.5
	await physics_frame
	await snap("sunbreak")
	await press("seat_view")
	await press("return_home")
	var impact=false
	for n in 4300:
		await physics_frame
		if not p.airborne and not impact:
			impact=true
			check(tape.touchdown>=0 and tape.sink>0,"measure landing")
			for j in 8:await physics_frame
			await snap("contact")
		if p.last_impact>0 or p.guidance==p.Guidance.TAXI:break
	check(impact and game.can_leave() and tape.available(),"replay ready on parking")
	var before=[game.journal.flights,game.journal.landings,p.position,game.weather.hour]
	await press("watch_flight")
	check(tape.playing and game.paused and tape.camera.current,"watch replay")
	await snap("replay")
	var first=tape.cursor
	await press("flight_camera")
	for i in 20:await physics_frame
	check(tape.cursor>first and tape.angle==1,"replay camera and progression")
	await press("jump")
	first=tape.cursor
	for i in 20:await physics_frame
	check(tape.cursor==first,"replay pause")
	await press("pause_village")
	check(not tape.playing and not game.paused and p.chase.current,"return to parked pilot")
	check(before.slice(0,3)==[game.journal.flights,game.journal.landings,p.position] and absf(before[3]-game.weather.hour)<.01,"replay does not progress world")
	await press("board")
	await press("watch_flight")
	check(tape.playing and not game.flying,"review on foot")
	tape.cursor=tape.length()-.01
	tape.held=false
	for i in 6:await physics_frame
	check(not tape.playing and game.player.active and game.player.orbit_camera.current,"end restores player")
	weather.hour=6.25
	weather.advance(0)
	check(weather.fog>.5 and weather.rain<.01,"morning mist")
	weather.hour=13.4
	weather.dynamic=false
	weather.advance(0)
	check(weather.rain<.01 and weather.breeze==0,"fair weather option")
	weather.storm=1
	weather.advance(0)
	check(weather.rain>.7,"story storm overrides preference")
	await game.sound.drain()
	quit(errors.size())
