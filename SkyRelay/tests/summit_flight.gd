extends "res://tests/boarding.gd"

const Summit = preload("res://summit.gd")
var p
var max_step := 0.0
var max_yaw := 0.0
var previous_position: Vector3
var previous_yaw := 0.0
var takeoffs: Array[Vector3] = []
var landings: Array[Vector3] = []


func _trace() -> void:
	max_step = maxf(max_step, previous_position.distance_to(p.position))
	max_yaw = maxf(max_yaw, absf(angle_difference(previous_yaw, p.rotation.y)))
	previous_position = p.position
	previous_yaw = p.rotation.y


func _check_strip() -> void:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var count := 0
	for x in range(62, 75):
		for z in range(-160, -103):
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				Vector3(x,90,z), Vector3(x,0,z), 1))
			if hit and absf(hit.position.y - Summit.CENTRE.y) < .01:
				count += 1
	check(count == 741, "all 741 runway samples are level and unobstructed")
	check(InputMap.action_get_events("summit_approach")[0].physical_keycode == KEY_G, "physical G binding")


func _launch() -> void:
	await press("board")
	check(game.flying and p.piloted, "board on foot")
	Input.action_press("village_run")
	for i in 680:
		await physics_frame
		if p.airborne or p.last_impact > 0:
			break
	Input.action_release("village_run")
	print("DEPART ", p.position, " speed ", p.speed)
	check(p.airborne and game.recorder.active, "taxi, rotate and begin recording")


func _arrive(stand: Vector3) -> bool:
	var stage := -1
	for i in 3800:
		await physics_frame
		if p.waypoint != stage:
			stage = p.waypoint
			print("FIX ", stage, " ", p.position, " speed ", p.speed)
		if p.last_impact > 0 or (not p.airborne and p.guidance == p.Guidance.TAXI):
			break
	print("STAND ",p.position, " rate ", p.touchdown_rate, " state ", p.guidance)
	var parked: bool = p.last_impact == 0 and p.position.distance_to(stand)<.02 and game.can_leave()
	check(parked, "land without a recovery and park at " + str(stand))
	return parked


func _walk(target: Vector2) -> void:
	var player = game.player
	Input.action_press("walk_forward")
	Input.action_press("village_run")
	for i in 150:
		var delta := target - Vector2(player.position.x, player.position.z)
		if delta.length() < .3:
			break
		player.rotation.y = atan2(-delta.x, -delta.y)
		await physics_frame
	Input.action_release("walk_forward")
	Input.action_release("village_run")
	for i in 15:
		await physics_frame
	var here := Vector2(player.position.x, player.position.z)
	print("FEET ",player.position)
	check(here.distance_to(target)<.4 and player.is_on_floor() and absf(player.position.y - Summit.CENTRE.y)<.02, "walk on paving to "+str(target))


func _replay() -> void:
	var at: Vector3 = p.position
	await press("watch_flight")
	check(game.recorder.playing and game.recorder.camera.current, "view summit flight on foot")
	game.recorder.cursor = game.recorder.touchdown
	await physics_frame
	await physics_frame
	check(game.recorder.model.position.distance_to(landings.back())<1.3, "replay shows actual touchdown")
	await press("pause_village")
	check(at == p.position and game.player.active and game.player.orbit_camera.current, "return to walking without moving airplane")


func _finish() -> void:
	physics_frame.disconnect(_trace)
	print("END takeoffs ", takeoffs, " landings ",landings, " max step ", max_step, " yaw ", max_yaw)
	check(max_step < .66 and max_yaw < .05, "continuous motion at 60 Hz")
	await game.sound.drain()
	quit(errors.size())


func test():
	game = load("res://village.tscn").instantiate()
	game.journal.save_file = qa_dir+"/blank.cfg"
	game.hud.save_path = qa_dir+"/options.cfg"
	root.add_child(game)
	await physics_frame
	game.journal.save_file = qa_dir+"/summit-flight.cfg"
	game.hud._begin()
	p = game.plane
	_check_strip()
	previous_position = p.position
	previous_yaw = p.rotation.y
	physics_frame.connect(_trace)
	p.took_off.connect(func(): takeoffs.append(p.position))
	p.landed.connect(func(): landings.append(p.position))
	await _launch()
	Input.action_press("village_run")
	await press("summit_approach")
	check(p.airborne and p.to_summit and p.guidance == p.Guidance.RETURNING, "G selects summit")
	if not await _arrive(p.SUMMIT_PARK):
		await _finish()
		return
	for i in 60:
		await physics_frame
	Input.action_release("village_run")
	check(game.can_leave() and p.position.distance_to(p.SUMMIT_PARK)<.02,"holding power cannot restart a parked plane")
	check(p.at_summit() and landings.size() == 1 and Summit.on_runway(landings[0]), "touchdown on summit strip")
	check(game.recorder.available() and game.recorder.sink > 0 and game.recorder.sink < 2., "gentle touchdown on tape")
	await press("board")
	for i in 18:
		await physics_frame
	check(not game.flying and game.player.active and game.player.is_on_floor(), "disembark at summit")
	await _replay()
	await _walk(Vector2(91.45, -146.5))
	await _walk(Vector2(87, -145.25))
	check(Summit.MAILBOX.distance_to(game.player.position)<1.6, "reach airmail box")
	await _walk(Vector2(91.45, -146.5))
	await _walk(Vector2(91.45, -151))
	await _launch()
	await press("return_home")
	check(not p.to_summit and p.guidance == p.Guidance.RETURNING, "R selects Willow")
	await _arrive(p.PARK)
	check(takeoffs.size() == 2 and landings.size() == 2 and Summit.on_runway(takeoffs[1]), "return flight departs the same strip")
	check(game.journal.flights == 2 and game.journal.landings == 2 and game.recorder.available(), "log and replay both legs")
	await _finish()
