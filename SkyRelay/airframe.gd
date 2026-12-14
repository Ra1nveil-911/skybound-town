extends Node3D

# Local axes in the fitted Blender export: +X right, +Y up, -Z forward.
const SOURCE := "res://assets/skylark_post.glb"
const PARTS := [
	"WheelL", "WheelR", "TailWheel", "StrutL", "StrutR", "TailStrut", "TailFork",
	"AileronL", "AileronR", "FlapL", "FlapR", "ElevatorL", "ElevatorR",
	"Rudder", "Propeller", "Engine", "FlightBag", "Bedroll", "CockpitPilot"
]
const MAIN_RADIUS := .3458
const CONTACT_OFFSET := .016
const TAIL_RADIUS := .16625
const STATIC_TRAVEL := .033
const MAX_TRAVEL := .105
var pieces := {}
var rest := {}
var rotation_rates := Vector3.ZERO
var compression := STATIC_TRAVEL
var strut_speed := 0.0
var flap := 0.0
var aileron := 0.0
var elevator := 0.0
var rudder := 0.0
var tail_yaw := 0.0
var tail_running := false
var engine_rate := 0.0
var attitude := .13
var roll := 0.0
var elapsed := 0.0
var load_sway := 0.0
var last_speed := 0.0
var wheels_down := true
var landing_roll := false
var mount: Node3D


func fit() -> bool:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(SOURCE, state) != OK:
		push_error("Cannot load " + SOURCE)
		return false
	mount = document.generate_scene(state) as Node3D
	add_child(mount)
	for surface in mount.find_children("*", "MeshInstance3D", true, false):
		if not (surface.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR):
			continue
		var enamel := surface.mesh.surface_get_material(0) as StandardMaterial3D
		enamel.vertex_color_use_as_albedo = true
		enamel.vertex_color_is_srgb = false
		enamel.roughness = maxf(enamel.roughness, .62)
	for key in PARTS:
		var piece := mount.find_child(key, true, false) as Node3D
		if not piece:
			push_error("Missing fitted aircraft part " + key)
			return false
		pieces[key] = piece
		rest[key] = piece.position
	pieces.CockpitPilot.hide()
	return true


func reset_rig() -> void:
	if pieces.size() != PARTS.size():
		return
	for key in PARTS:
		pieces[key].position = rest[key]
		pieces[key].rotation = Vector3.ZERO
		pieces[key].scale = Vector3.ONE
	rotation_rates = Vector3.ZERO
	compression = STATIC_TRAVEL
	strut_speed = 0.0
	engine_rate = 0
	aileron = 0
	elevator = 0
	flap = 0
	rudder = 0
	tail_yaw = 0
	elapsed = 0
	load_sway = 0
	last_speed = 0
	wheels_down = true
	landing_roll = false
	roll = 0
	attitude = _three_point_angle()
	_pose_gear(0, 0)


func _three_point_angle() -> float:
	var separation: Vector3 = rest.TailWheel - rest.WheelL
	separation.y -= compression * .6
	var arm := Vector2(separation.z, separation.y)
	return arm.angle() + asin((MAIN_RADIUS - TAIL_RADIUS) / arm.length())


func _pose_gear(height: float, speed: float) -> void:
	# Rotate about the loaded main axle. Spring travel moves the body, not the contact patch.
	var main: Vector3 = rest.WheelL + Vector3.UP * compression
	var tail: Vector3 = rest.TailWheel + Vector3.UP * compression * .4
	pieces.WheelL.position.y = main.y
	pieces.WheelR.position.y = main.y
	pieces.TailWheel.position.y = tail.y
	pieces.TailFork.position.y = tail.y
	var shortening: float = compression / (rest.StrutL.y - rest.WheelL.y)
	pieces.StrutL.scale.y = 1.0 - shortening
	pieces.StrutR.scale.y = 1.0 - shortening
	pieces.TailStrut.scale.y = 1.0 - compression * .4 / (rest.TailStrut.y - rest.TailWheel.y)
	rotation = Vector3(attitude, 0, roll)
	var pivot := Vector3(0, main.y, main.z)
	var offset := pivot - basis * pivot
	offset.y -= compression
	position = offset * (1.0 - smoothstep(.4, 4.0, height))
	position.y -= CONTACT_OFFSET * (1.0 - smoothstep(.1, .8, height))
	var gap := (position + basis * tail).y - TAIL_RADIUS + CONTACT_OFFSET
	tail_running = wheels_down and gap < .012 and speed < 9.0


func _spin(delta: float, speed: float, yaw_rate: float) -> void:
	var width: float = rest.WheelR.x
	if wheels_down:
		rotation_rates.x = (speed - yaw_rate * width) / MAIN_RADIUS
		rotation_rates.y = (speed + yaw_rate * width) / MAIN_RADIUS
	else:
		rotation_rates.x = move_toward(rotation_rates.x, 0, delta * 11.0)
		rotation_rates.y = move_toward(rotation_rates.y, 0, delta * 11.0)
	if tail_running:
		var lateral: float = yaw_rate * (rest.TailWheel.z - rest.WheelL.z)
		rotation_rates.z = Vector2(speed, lateral).length() / TAIL_RADIUS
		var caster := clampf(-atan2(lateral, maxf(.025, speed)), -1.34, 1.34)
		var response := 22.0 + rotation_rates.z * 2.2
		tail_yaw = lerp_angle(tail_yaw, caster, 1.0-exp(-response*delta))
	else:
		rotation_rates.z = move_toward(rotation_rates.z, 0, delta * 25)
		tail_yaw = move_toward(tail_yaw, 0, delta * 1.7)
	pieces.WheelL.rotation.x = wrapf(pieces.WheelL.rotation.x - rotation_rates.x * delta, -PI, PI)
	pieces.WheelR.rotation.x = wrapf(pieces.WheelR.rotation.x - rotation_rates.y * delta, -PI, PI)
	pieces.TailWheel.rotation.y = tail_yaw
	pieces.TailFork.rotation.y = tail_yaw
	pieces.TailWheel.rotation.x = wrapf(pieces.TailWheel.rotation.x - rotation_rates.z * delta, -PI, PI)
	pieces.Propeller.rotation.z = wrapf(pieces.Propeller.rotation.z + engine_rate * delta, -PI, PI)


func _surfaces(delta: float, plane, stick: float, yaw_rate: float, braking: bool) -> void:
	var speed: float = plane.speed
	var height: float = plane.altitude
	var turning: float = plane.steering if plane.airborne else clampf(yaw_rate, -1, 1)
	var lift := smoothstep(4.0, 13.0, speed)
	var rotate := smoothstep(10.3, 13.0, speed)
	var approach: bool = plane.airborne and plane.climb < -.25 and height < 15 and speed < 22
	var target_flap := 0.0
	if approach or landing_roll:
		target_flap = .39 * smoothstep(3, 10, speed)
	elif plane.airborne:
		target_flap = .18 * (1.0 - smoothstep(2, 13, height))
	elif not braking:
		target_flap = .18 * smoothstep(5.0, 10.0, speed)
	var target_pitch: float = stick
	if plane.airborne:
		target_pitch = clampf(stick * .75 + plane.pitch * .65, -1, 1)
		if approach:
			target_pitch = lerpf(.69, target_pitch, smoothstep(0, 3.5, height))
	elif not braking and not landing_roll and plane.guidance == plane.Guidance.MANUAL:
		target_pitch = maxf(rotate * .75, stick)
	else:
		target_pitch = .16 if braking else 0.0
	# Surface deflection leads the response, then relaxes in a steady coordinated turn.
	var roll_command: float = turning * .29 - plane.bank * .30
	aileron = lerpf(aileron, roll_command * lift if plane.airborne else 0.0, 1.0-exp(-12*delta))
	elevator = lerpf(elevator, -.245 * target_pitch, 1.0-exp(-9*delta))
	rudder = lerpf(rudder, -.29 * turning, 1.0-exp(-10*delta))
	flap = move_toward(flap, target_flap, delta * .34)
	pieces.AileronL.rotation.x = -aileron
	pieces.AileronR.rotation.x = aileron
	pieces.ElevatorL.rotation.x = elevator
	pieces.ElevatorR.rotation.x = elevator
	pieces.FlapL.rotation.x = flap
	pieces.FlapR.rotation.x = flap
	pieces.Rudder.rotation.y = rudder


func advance(delta: float, plane, stick: float, yaw_rate: float, power: float, braking: bool, sink_speed: float) -> void:
	var speed: float = plane.speed
	var height: float = plane.altitude if plane.airborne else 0.0
	if not plane.piloted and engine_rate == 0 and absf(compression - STATIC_TRAVEL) < .0001 and absf(attitude - _three_point_angle()) < .0001 and absf(rudder)+absf(elevator)+absf(aileron)+absf(flap)+absf(load_sway) < .001:
		return
	elapsed += delta
	var throttle := clampf(.017 * speed + .4 * maxf(power, 0) + .12 * float(plane.airborne), 0, 1)
	var rpm_goal := 12.0 + throttle * 38.0 if plane.piloted else 0.0
	engine_rate = move_toward(engine_rate, rpm_goal, (29.0 if rpm_goal > engine_rate else 14.0) * delta)
	if not wheels_down and not plane.airborne:
		landing_roll = true
		strut_speed = clampf(.65 + .41 * sink_speed, .7, 2.1)
	if plane.airborne or speed < 3.0 or (plane.guidance == plane.Guidance.MANUAL and power > 0 and not braking):
		landing_roll = false
	wheels_down = not plane.airborne
	var brake_load := clampf((last_speed-speed) / (delta * 13), 0, 1)
	var goal := 0.0 if plane.airborne else STATIC_TRAVEL * (1.0 - .63*smoothstep(5,13,speed)) + .014*brake_load
	strut_speed += ((goal - compression) * 333 - strut_speed * 19) * delta
	compression = clampf(compression + strut_speed * delta, 0, MAX_TRAVEL)
	var ground_limit := _three_point_angle()
	var ground_pose := ground_limit - .103*smoothstep(5.5, 11.0, speed) - .014*brake_load
	if not braking and not landing_roll and plane.guidance == plane.Guidance.MANUAL:
		ground_pose += .064 * smoothstep(10.8,13,speed)
	var desired: float = ground_pose
	if plane.airborne:
		var flare := .054 if plane.climb < 0 else ground_pose
		desired = lerpf(flare, plane.pitch, smoothstep(.2, 4.3, height))
	attitude = lerpf(attitude, desired, 1.0 - exp(-delta * 9.0))
	attitude = minf(attitude, ground_limit + height * .25)
	roll = plane.bank * smoothstep(.1, 2.9, height)
	_pose_gear(height, speed)
	_surfaces(delta, plane, stick, yaw_rate, braking)
	_spin(delta, speed, yaw_rate)
	var rumble := sin(elapsed * 47) * .0017 * engine_rate / 50.0
	if plane.reduced_motion:
		rumble = 0
	load_sway = lerpf(load_sway, clampf(-.13*roll - .04*strut_speed + rumble, -.085, .085), 1.0-exp(-7*delta))
	pieces.FlightBag.rotation.z = load_sway
	pieces.Bedroll.rotation.x = load_sway*.21
	pieces.CockpitPilot.rotation.z = load_sway*.46
	pieces.CockpitPilot.rotation.x = -.08*compression + elevator*.038
	pieces.Engine.position.y = rest.Engine.y + rumble
	last_speed = speed
