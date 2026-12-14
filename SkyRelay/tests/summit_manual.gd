extends "res://tests/summit_flight.gd"


func _hold(action: String, down: bool) -> void:
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)


# Fly by the player's controls from the southern departure, then cross the
# centreline from the west and descend over runway 36. No pilot assist on arrival.
func _hand_fly() -> void:
	var established := false
	for i in 2400:
		if not p.airborne or p.last_impact > 0:
			break
		var here := Vector2(p.position.x,p.position.z)
		var goal := Vector2(68,30)
		if here.distance_to(goal) < 17:
			established = true
		if established:
			goal.y = here.y-18
		var offset := goal-here
		var diff: float = angle_difference(p.rotation.y,atan2(-offset.x,-offset.y))-.16*p.steering
		_hold("strafe_left",diff>.016)
		_hold("strafe_right",diff<-.016)
		_hold("walk_forward",here.y > -80.0 and p.position.y+maxf(p.climb,0)*.38 < 41.0)
		_hold("walk_back",here.y < -95.0)
		if i%180 == 0:
			print("HAND ",p.position," rate ",p.climb, " speed ",p.speed)
		await physics_frame
	for action in ["strafe_left","strafe_right","walk_forward","walk_back"]:
		Input.action_release(action)


func test():
	game = load("res://village.tscn").instantiate()
	game.journal.save_file = qa_dir+"/blank.cfg"
	game.hud.save_path = qa_dir+"/options.cfg"
	root.add_child(game)
	await physics_frame
	game.journal.save_file = qa_dir+"/manual.cfg"
	game.hud._begin()
	game.weather.dynamic = false
	game.weather.advance(0)
	p = game.plane
	previous_position = p.position
	previous_yaw = p.rotation.y
	physics_frame.connect(_trace)
	p.took_off.connect(func(): takeoffs.append(p.position))
	p.landed.connect(func(): landings.append(p.position))
	await _launch()
	await _hand_fly()
	check(p.last_impact == 0 and p.at_summit() and p.guidance == p.Guidance.MANUAL,"land manually on runway 36")
	if not p.at_summit():
		await _finish()
		return
	print("CONTACT ",p.position," rate ",p.touchdown_rate)
	await press("board")
	check(game.flying and not game.can_leave(),"reject exit on landing roll")
	Input.action_press("jump")
	for i in 80:
		await physics_frame
	Input.action_release("jump")
	check(game.can_leave() and p.speed < .01,"brake on short field")
	await press("board")
	for i in 15:
		await physics_frame
	check(game.player.is_on_floor() and game.can_board(), "step off and reboard on the runway")
	await _launch()
	check(Summit.on_runway(p.position) and p.airborne and p.basis.z.z < -.99, "turn back on the ground and rotate toward the long end")
	await press("summit_approach")
	await press("return_home")
	check(not p.to_summit and p.guidance == p.Guidance.RETURNING, "change destination to Willow")
	await press("return_home")
	check(p.guidance == p.Guidance.MANUAL, "cancel return assistance")
	await press("return_home")
	await _arrive(p.PARK)
	await _finish()
