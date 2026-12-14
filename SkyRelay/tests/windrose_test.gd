extends SceneTree

const Rose := preload("res://windrose.gd")
var output := OS.get_environment("SKYBOUND_TEST_DIR")
var game
var isle
var player
var failures := 0
var assertions := 0
var lens: Camera3D
var captures := "--capture" in OS.get_cmdline_user_args()


func _initialize() -> void:
	if output.is_empty():
		output = OS.get_user_data_dir().path_join("qa-windrose")
	DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func expect(ok: bool, label: String) -> void:
	assertions += 1
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1
		print("Position ",player.position," wet ",player.swimming," grounded ",player.is_on_floor())
		for i in player.get_slide_collision_count():
			var contact = player.get_slide_collision(i)
			var body = contact.get_collider()
			var shape = body.shape_owner_get_owner(body.shape_find_owner(contact.get_collider_shape_index()))
			print("Hit ",shape.name," ",contact.get_position()," ",contact.get_normal())


func _walk(destination: Vector3, label: String, wet := false) -> void:
	var aim := Vector2(destination.x, destination.z)
	var near := INF
	var blocked := 0
	Input.action_press("walk_forward")
	Input.action_press("village_run")
	for frame in 1500:
		var offset := aim - Vector2(player.position.x, player.position.z)
		if offset.length() < .135: break
		if offset.length() < near - .005:
			near = offset.length()
			blocked = 0
		else:
			blocked += 1
		if blocked > 68: break
		player.rotation.y = atan2(-offset.x, -offset.y)
		await physics_frame
	Input.action_release("walk_forward")
	Input.action_release("village_run")
	for i in 19: await physics_frame
	var gap := aim.distance_to(Vector2(player.position.x, player.position.z))
	var dry: bool = not player.swimming and player.is_on_floor() and absf(player.position.y - destination.y) < .2
	expect(gap < .5 and (player.swimming if wet else dry),label)


func _capture(label: String, eye: Vector3, aim: Vector3, fov := 49.) -> void:
	lens.make_current()
	lens.global_position = eye
	lens.look_at(aim)
	lens.fov = fov
	game.island.detail.update_view(eye)
	for i in 7: await process_frame
	await RenderingServer.frame_post_draw
	var code = root.get_texture().get_image().save_png(output.path_join("islet-"+label+".png"))
	expect(code == OK, "capture " + label)


func _examine() -> void:
	for down in [true, false]:
		var event := InputEventAction.new()
		event.action = "examine"
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await physics_frame


func _photos() -> void:
	game.hud.hide()
	game.weather.cycle = false
	game.weather.hour = 15.8
	game.weather.rain = 0.
	game.weather.advance(0.)
	lens = Camera3D.new()
	game.add_child(lens)
	player.hide()
	var c := Rose.CENTER
	await _capture("air", c + Vector3(23, 45, 55), c + Vector3(0, 0, 1), 44.)
	await _capture("rose", c + Vector3(-3, 61, 13), c, 49.)
	await _capture("quay", c + Vector3(3, 1, 32), c + Vector3(0, .7, 9))
	for i in 4:
		var anchor: Vector3 = Rose.LANDMARKS[i]
		var to := (anchor - c).normalized()
		await _capture("station"+str(i), anchor - to * 4.2 + Vector3.UP*2.12 + Vector3.UP.cross(to)*1.05,
			anchor + to*1.65 + Vector3.UP*(2.94 if i==3 else 1.72), 69. if i==3 else 52.)
	game.weather.hour = 20.83
	game.weather.advance(0.)
	isle.set_lit(15)
	await _capture("dusk", c + Vector3(14, 15, 32), c + Vector3(0, 1, 0), 49.)
	await _capture("watch", c + Vector3(-2, 3.42, 15), Rose.LANDMARKS[3]+Vector3(-1.8,2.65,1.8), 47.)


func _run() -> void:
	game = load("res://village.tscn").instantiate()
	game.journal.save_file = output.path_join("windrose-empty.cfg")
	game.hud.save_path = output.path_join("windrose-prefs.cfg")
	root.add_child(game)
	game.journal.save_file = output.path_join("windrose-scratch.cfg")
	isle = game.windrose
	player = game.player
	game._set_paused(false)
	player.reset_to(Rose.CENTER + Vector3.UP*.28, 0.)
	for i in 25: await physics_frame
	var space = game.get_world_3d().direct_space_state
	if captures:
		await _photos()
	else:
		var clean := true
		var count := 0
		for i in range(-14,15):
			for j in range(-14,15):
				var d := Vector3(i*.5,0,j*.5)
				if d.length_squared() > 49.: continue
				var at := Rose.CENTER + d
				var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP*75., at - Vector3.UP, 1)
				var hit: Dictionary = space.intersect_ray(ray)
				if hit.is_empty() or absf(hit.position.y-at.y) > .07 or hit.normal.y < .995:
					if clean: print("Obstructed at ", at, " ", hit)
					clean = false
				count += 1
		expect(clean, "%d samples in clear 14 m landing circle"%count)
		expect(player.is_on_floor() and not player.swimming, "center on foot")
		expect(game.drop.on_islet and game.journal.travel.found, "landing discovers Windrose")
		for i in 4:
			var spot: Vector3 = Rose.LANDMARKS[i]
			await _walk(spot, "walk from landing pad to station %d"%i)
			var away := (spot - Rose.CENTER).normalized()
			player.rotation.y = atan2(-away.x,-away.z)
			for k in 14: await physics_frame
			expect(player.orbit_arm.get_hit_length() > 3.1, "camera arm at station %d"%i)
			var focus: Vector3 = spot + away*1.69 + Vector3.UP*1.54
			var sight = PhysicsRayQueryParameters3D.create(player.orbit_camera.global_position, focus, 1)
			var contact: Dictionary = space.intersect_ray(sight)
			expect(contact.is_empty() or contact.position.distance_to(focus)<.86,"station sightline %d"%i)
			isle.set_lit(1<<i)
			var independent := true
			for k in 4:
				var lens_energy: float = isle.art.get_node(Rose.LENSES[k]).material_override.emission_energy_multiplier
				independent = independent and (lens_energy > 3.) == (i==k)
			expect(independent, "independent illumination at station %d"%i)
			isle.set_lit(game.journal.travel.cards)
			expect(game.drop.focus == i and game.prompt.text.contains(game.drop.NAMES[i]), "in reach of memory %d"%i)
			await _examine()
			var earned: int = (1 << (i + 1)) - 1
			expect(isle.lit_mask == earned and game.journal.travel.cards == earned, "read and retain memory %d"%i)
			await _examine()
			expect(game.drop.count() == i + 1, "no extra cards for reading twice %d"%i)
			await _walk(Rose.CENTER, "station %d back to center"%i)
		var saved := preload("res://journal.gd").new()
		saved.save_file = game.journal.save_file
		root.add_child(saved)
		saved.restore()
		expect(saved.travel.found and saved.travel.cards == 15, "four cards and map discovery persist after reload")
		saved.queue_free()
		await _walk(Rose.LANDMARKS[0], "first stop")
		for i in [1,2,3,0,3,2,1,0]:
			await _walk(Rose.LANDMARKS[i], "ring to %d"%i)
		await _walk(Rose.CENTER, "center from ring")
		player.reset_to(Rose.CENTER + Vector3(13,.09,0), 0.)
		for k in 14: await physics_frame
		for i in range(1,25):
			var a := TAU * i / 24.
			var r := 13. + .43*sin(a*3.) + .21*cos(a*5.)
			await _walk(Rose.CENTER + Vector3(cos(a)*r,0,sin(a)*r), "follow paved loop %d"%i)
		await _walk(Rose.CENTER, "return through east meadow")
		await _walk(Rose.PIER, "cross dock downhill")
		await _walk(Rose.PIER + Vector3(0,-1.75,10), "swim into open sea", true)
		await _walk(Rose.PIER, "swim up sand ramp")
		await _walk(Rose.CENTER, "ascend dock")
		for signum in [-1.,1.]:
			var offset := Vector3(signum*.67,0,0)
			player.reset_to(Rose.PIER + offset + Vector3(0,-1.75,7), 0.)
			for k in 12: await physics_frame
			await _walk(Rose.PIER + offset, "reach dock off center %d"%int(signum))
			await _walk(Rose.CENTER + offset, "ascend off center %d"%int(signum))
			player.reset_to(Rose.PIER + Vector3(signum*4.,-1.75,8), 0.)
			for k in 12: await physics_frame
			expect(player.swimming, "swimming beside dock %d"%int(signum))
			await _walk(Rose.CENTER + Vector3(signum*4.,0,11), "swim to shore beside dock %d"%int(signum))
		var boats = game.boats
		boats.selected = 1
		var clear := true
		for i in 120:
			var a := TAU*i/120.
			var sample := Vector3(Rose.CENTER.x,-3.,Rose.CENTER.z) + Vector3(cos(a),0,sin(a))*34.
			if not boats._clear_water(sample, a):
				if clear: print("shore obstruction ",sample)
				clear = false
		expect(clear, "watercraft circle outside reef")
		expect(boats._clear_water(Vector3(-130,-3,216.6),0.), "dock approach open")
		expect(not boats._clear_water(Rose.PIER,0.), "ship cannot enter the dock")
		boats.selected = -1
		isle.advance(1./60.)
		expect(isle.lit_mask == 15, "all four memories lit")
	print("WINDROSE ",assertions," checks and ",failures," failures")
	await game.sound.drain()
	quit(failures)
