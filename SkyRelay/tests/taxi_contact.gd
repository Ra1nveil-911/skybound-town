extends "res://tests/boarding.gd"

var plane
var rig
var previous_heading := 0.0
var previous_axle: Vector3
var worst_slip := 0.0
var skid := 0.0
var caster_error := 0.0
var worst_radius := INF
var step_yaw := 0.0
var caster_samples := 0
var stopped_swing := 0.0
var pad_gap := 0.0
var worst_grade := 0.0
var touched := false
var fork_gap := 0.0
var caster_step := 0.0
var last_angle := 0.0
var lamp_clearance := INF

func axle() -> Vector3:
	return (rig.pieces.WheelL.global_position+rig.pieces.WheelR.global_position)*.5

func track():
	var heading = plane.rotation.y
	var turn = angle_difference(previous_heading,heading)
	var center = axle()
	var motion = (center-previous_axle).rotated(Vector3.UP,-previous_heading-turn*.5)
	previous_heading = heading
	previous_axle = center
	caster_step = maxf(caster_step, absf(last_angle - rig.tail_yaw))
	last_angle = rig.tail_yaw
	if plane.position.z < 15 and plane.position.x > -32:
		for sign_x in [-1,1]:
			var local: Vector3 = game.story.lamps[0].to_local(rig.to_global(Vector3(sign_x*3.23,1.45,-.22)))
			var edge := Vector3(clampf(local.x,-2.49,2.49),clampf(local.y,0,3.13),clampf(local.z,-.36,.36))
			lamp_clearance = minf(lamp_clearance,edge.distance_to(local))
	fork_gap = maxf(fork_gap,rig.pieces.TailFork.global_position.distance_to(rig.pieces.TailWheel.global_position))
	fork_gap = maxf(fork_gap,absf(rig.pieces.TailFork.rotation.y-rig.pieces.TailWheel.rotation.y))
	worst_slip = maxf(worst_slip,absf(motion.x))
	skid += absf(motion.x)
	step_yaw = maxf(step_yaw,absf(turn))
	if plane.speed<.01: stopped_swing += absf(turn)
	if absf(turn)>.007:
		worst_radius = minf(worst_radius,-motion.z/absf(turn))
		var base = rig.pieces.TailWheel.global_position.distance_to(center)
		if rig.tail_running and absf(turn)>.012 and -motion.z>.009:
			caster_samples += 1
			var expected = -atan2(turn*base,-motion.z)
			caster_error = maxf(caster_error,absf(rig.tail_yaw-expected))
	for wheel in [rig.pieces.WheelL,rig.pieces.WheelR,rig.pieces.TailWheel]:
		var point: Vector3 = wheel.global_position
		var gap = point.y - plane._ground_at(point,.08) - (rig.TAIL_RADIUS if wheel==rig.pieces.TailWheel else rig.MAIN_RADIUS)
		if wheel!=rig.pieces.TailWheel:
			pad_gap = maxf(pad_gap,absf(gap))
		worst_grade = minf(worst_grade,gap)

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/blank-taxi.cfg"
	game.hud.save_path=qa_dir+"/taxi-settings.cfg"
	root.add_child(game)
	game.journal.save_file=qa_dir+"/taxi-scratch.cfg"
	game.hud._begin()
	plane=game.plane
	rig=plane.frame
	await physics_frame
	await press("board")
	print("GEAR ",rig.rest.WheelL," ",rig.rest.TailWheel," pad ",plane.PARK)
	previous_heading=plane.rotation.y
	previous_axle=axle()
	Input.action_press("village_run")
	for i in 550:
		await physics_frame
		if plane.airborne:break
		track()
	check(plane.airborne,"depart along taxiway")
	Input.action_release("village_run")
	print("OUT lateral distance ",skid," worst step ",worst_slip)
	for i in 172:await physics_frame
	plane.toggle_return()
	for i in 4200:
		await physics_frame
		if plane.last_impact>0:break
		if not plane.airborne:
			if not touched:
				touched=true
				previous_heading=plane.rotation.y
				previous_axle=axle()
			else:
				track()
			if plane.guidance==plane.Guidance.TAXI:break
	print("TAXI ",plane.position," guidance ",plane.guidance," slip ",skid," worst ",worst_slip," min radius ",worst_radius," yaw step ",step_yaw," pivot ",stopped_swing," caster ",caster_error," gap ",pad_gap," sink ",worst_grade)
	check(touched and plane.last_impact==0 and plane.guidance==plane.Guidance.TAXI,"unobstructed arrival and parking")
	check(plane.position.distance_to(plane.PARK)<.01 and absf(angle_difference(plane.rotation.y,PI*.5))<.001,"parked at the original stand, facing runway")
	check(stopped_swing<.01 and step_yaw<.04,"no stationary pivot or heading snap")
	check(worst_slip<.003 and skid<.06,"main axle rolls without lateral skid")
	check(worst_radius>=absf(rig.rest.WheelL.x)-.02,"inner wheel never reverses")
	check(caster_samples>50 and caster_error<.14,"tail caster follows tyre track")
	print("FORK ",fork_gap," peak steering step ",caster_step)
	check(fork_gap<.0001 and caster_step<.17,"fork stays on hub and steers progressively")
	check(pad_gap<.018 and worst_grade>-.018,"taxi deck and tyre contact")
	var lamp = game.story.lamps[0]
	var count := 0
	for item in game.get_node("Island").town.get_children():
		if item.name.begins_with("Lane border flowers") and Rect2(-20.1,13.2,1.9,1.25).has_point(Vector2(item.position.x,item.position.z)):
			count+=1
	print("MOVED BORDER ",count)
	check(count==5,"garland flower bed clear of the tail wheel")
	print("LAMP gap ",lamp_clearance," anchor ",lamp.global_position)
	check(lamp_clearance>.6 and lamp.position.distance_to(game.story.art.get_node("Lanterns0").position)<.01,"wingtip clearance and lantern alignment")
	var top = lamp.to_global(Vector3(-2.36,1.55,0))
	var post = plane.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top-Vector3.BACK,top+Vector3.BACK,1))
	check(not post.is_empty() and post.collider.get_parent()==lamp,"lamp post collision at wing height")
	await press("board")
	check(not game.flying and game.player.active,"clear disembarkation spot")
	await game.sound.drain()
	quit(errors.size())
