extends SceneTree

const Grotto = preload("res://grotto.gd")

var output := OS.get_environment("SKYBOUND_TEST_DIR")
var game
var grotto
var p
var failures := 0


func _initialize() -> void:
	assert(not output.is_empty())
	DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func check(value: bool, label: String) -> void:
	if value:
		return
	print("GROTTO FAIL ", label)
	failures += 1


func _walk(route: Array, label: String) -> bool:
	Input.action_press("walk_forward")
	for waypoint in route:
		var target := Vector2(waypoint.x, waypoint.z)
		var best := INF
		var stuck := 0
		for frame in 900:
			var difference := target - Vector2(p.position.x, p.position.z)
			if difference.length() < .125:
				break
			if difference.length() < best - .005:
				best = difference.length()
				stuck = 0
			else:
				stuck += 1
			if p.swimming or stuck > 44:
				break
			p.rotation.y = atan2(-difference.x,-difference.y)
			await physics_frame
		if p.swimming or target.distance_to(Vector2(p.position.x,p.position.z)) > .2 or absf(p.position.y-waypoint.y) > .19:
			Input.action_release("walk_forward")
			check(false,"%s blocked at %s to %s water=%s" % [label,p.position,target,p.swimming])
			for i in p.get_slide_collision_count():
				var contact = p.get_slide_collision(i)
				var body = contact.get_collider()
				var shape = body.shape_owner_get_owner(body.shape_find_owner(contact.get_collider_shape_index()))
				print("GROTTO HIT ",shape.name," ",contact.get_position()," ",contact.get_normal())
			return false
	Input.action_release("walk_forward")
	for frame in 12:
		await physics_frame
	print("GROTTO PASS ",label," ",p.position)
	return true


func _stations() -> void:
	for i in 3:
		var pos: Vector3 = Grotto.STANDS[i]
		p.reset_to(pos+Vector3.UP*.08,PI if i == 1 else 0.)
		for frame in 16:
			await physics_frame
		var arm: float = p.orbit_arm.get_hit_length()
		var eye: Vector3 = p.orbit_camera.global_position
		print("GROTTO station ",i," feet=",p.position," orbit=",arm," eye=",eye)
		check(p.is_on_floor() and not p.swimming and p.position.distance_to(pos)<.12,"Footing %d"%i)
		check(arm>2.7,"Short camera arm %d"%i)
		check(grotto.sheltered(eye),"Weather leaking at station %d"%i)
		var focus: Vector3 = Grotto.POINTS[i]+Vector3.UP*1.48
		var line := PhysicsRayQueryParameters3D.create(eye,focus,1)
		var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(line)
		if not hit.is_empty():
			check(hit.position.distance_to(focus)<.96,"Blocked view %d"%i)
		grotto.set_resonance(1 << i)
		for k in 3:
			var luminous: bool = grotto.art.get_node(Grotto.LENSES[k]).material_override.emission_energy_multiplier>3.
			check(luminous==(k==i),"Independent resonance %d/%d"%[i,k])
		grotto.pulse(i)
		check(grotto._signals[i].light_energy>9.,"Pulse %d"%i)
		for frame in 54:
			await physics_frame
		check(not grotto.is_processing(),"Pulse end %d"%i)
	check(not grotto.sheltered(Vector3(115,18,158)),"Lookout rain")
	check(not grotto.sheltered(Vector3(83,3,139)),"Pier rain")
	var weather = game.weather
	weather.storm = 1.
	weather.hour = 23.
	weather.advance(0.)
	check(not weather.showers.visible,"Showers in the cave")
	var night: float = grotto._glass.emission_energy_multiplier
	p.reset_to(Vector3(80,.58,136.45),PI)
	for frame in 12:
		await physics_frame
	weather.hour = 10.
	weather.advance(0.)
	check(weather.showers.visible,"Missing rain on the pier")
	check(night>grotto._glass.emission_energy_multiplier,"Navigation lights at night")
	weather.storm = 0.


func _rescue() -> void:
	var start := Vector3(70,-3,167)
	var finish := Vector3(120,-3,174)
	var direction := (finish-start).normalized()
	var boat = game.boats
	boat.selected = 1
	for i in 101:
		var point := start.lerp(finish,i/100.)
		var heading := atan2(-direction.x,-direction.z)
		if not boat._clear_water(point,heading) or not boat._clear_water(point,heading+PI):
			check(false,"Rescue vessel blocked at %s"%point)
			break
	for i in 16:
		check(boat._clear_water(finish,TAU*i/16.),"Watch turn %d"%i)
	boat.selected = -1


func _inlet() -> void:
	p.reset_to(Vector3(125,1.,158),PI)
	for frame in 20:
		await physics_frame
	var ramp := [Vector3(125,.85,159.6),Vector3(125,-1.08,163.7),Vector3(125,-2.38,166.75)]
	await _walk(ramp,"Tidal landing")
	p.rotation.y = PI
	Input.action_press("walk_forward")
	for frame in 220:
		if p.position.z>171.:
			break
		await physics_frame
	check(p.swimming and p.position.z>171.,"South window to open sea at %s"%p.position)
	p.rotation.y = 0.
	for frame in 275:
		if p.position.z<159.2:
			break
		await physics_frame
	Input.action_release("walk_forward")
	check(not p.swimming and p.position.z<159.2 and p.is_on_floor(),"Swim to deck %s"%p.position)
	print("GROTTO return from sea ",p.position)


func _round_trip(path: Array, label: String) -> void:
	p.reset_to(path.front()+Vector3.UP*.16,0)
	for frame in 13:
		await physics_frame
	var route := path.duplicate()
	await _walk(route,label)
	route.reverse()
	p.reset_to(route.front()+Vector3.UP*.16,0)
	for frame in 13:
		await physics_frame
	await _walk(route,label+" return")


func _clearance() -> void:
	var space = p.get_world_3d().direct_space_state
	var headroom := INF
	for sign in [-1.,0.,1.]:
		var strip := []
		for point in Grotto.PASSAGE:
			strip.append(point+Vector3(0,0,.62*sign))
		for i in range(strip.size()-1):
			for sample in 12:
				var foot: Vector3 = strip[i].lerp(strip[i+1],sample/12.)
				var ray := PhysicsRayQueryParameters3D.create(foot+Vector3.UP,foot+Vector3.UP*17.,1)
				var top: Dictionary = space.intersect_ray(ray)
				if top.is_empty():
					check(foot.x<93. or foot.x>138.,"Gap in cave roof at %s"%foot)
					continue
				headroom = minf(headroom,top.position.y-foot.y)
		if sign:
			await _round_trip(strip,"Passage offset %.2f"%(.62*sign))
	print("GROTTO headroom minimum ",headroom)
	check(headroom>4.,"Jump clearance")


func _run() -> void:
	game = load("res://village.tscn").instantiate()
	game.journal.save_file = output.path_join("tide-check.cfg")
	game.hud.save_path = output.path_join("tide-prefs.cfg")
	root.add_child(game)
	grotto = game.island.grotto
	await physics_frame
	game._set_paused(false)
	p = game.player
	p.reset_to(Vector3(65,.54,136.45),-PI/2)
	for frame in 18:
		await physics_frame
	Input.action_press("village_run")
	var path := Grotto.WEST+Grotto.PASSAGE.slice(1)+Grotto.EAST.slice(1)
	await _walk(path,"From the pier through the grotto")
	p.reset_to(Grotto.EAST.back()+Vector3.UP*.09,0)
	for frame in 10:
		await physics_frame
	path.reverse()
	await _walk(path,"Back to pier")
	await _round_trip(Grotto.TRAIL,"Tower trail")
	await _round_trip(Grotto.RIDGE,"Meridian lookout")
	await _round_trip([Vector3(110.2,.85,158),Vector3(110.2,.85,155)],"Old mail counter")
	await _inlet()
	await _clearance()
	Input.action_release("village_run")
	await _round_trip(Grotto.PASSAGE,"Default walk")
	await _stations()
	_rescue()
	await game.sound.drain()
	game.queue_free()
	for frame in 3:
		await process_frame
	print("GROTTO FAILURES ",failures)
	quit(1 if failures else 0)
