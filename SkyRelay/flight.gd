extends CharacterBody3D

signal took_off
signal landed
signal message(text: String)

const Island = preload("res://island.gd")
const Summit = preload("res://summit.gd")
const PARK := Vector3(-21.0, 0.045, 8.0)
const ALIGNMENT := Vector3(-41, 0.057, 13)
const SUMMIT_PARK := Vector3(88, 31.016, -151)
const SUMMIT_ALIGNMENT := Vector3(68, 31.016, -146)
const TURN_RADIUS := 5.0
const STRAIGHT := 15.0
const PAD_TURN_SPEED := 1.36
const ROTATE_SPEED := 13.0
const MAX_SPEED := 35.0
const MAX_CEILING := 154.0
const RETURN_ROUTE := [
	Vector3(49, 78, 219), Vector3(-41, 58, 200),
	Vector3(-41, 30, 139), Vector3(-41, 0.06, 41)
]
const SUMMIT_ROUTE := [
	Vector3(-4, 84, 102), Vector3(68, 78, 35),
	Vector3(68, 58, -31), Vector3(68, 31, -131)
]
enum Guidance { MANUAL, TAXI, RETURNING, ROLLOUT, PARKING }

var piloted := false
var ferrying := false
var remote_seconds := 0.
var airborne := false
var crosswind := 0.0
var breeze := 0.0
var touchdown_rate := 0.0
var speed := 0.0
var climb := 0.0
var steering := 0.0
var pitch := 0.0
var bank := 0.0
var altitude := 0.0
var guidance := Guidance.TAXI
var to_summit := false
var _release_power := false
var waypoint := 0
var taxi_distance := 0.0
var touched_down := false
var orbit_view := 0
var inspection := false
var rotor: Node3D
var frame := preload("res://airframe.gd").new()
var chase := Camera3D.new()
var nose := Camera3D.new()
var seat := Camera3D.new()
var deck := preload("res://instruments.gd").new()
var terrain_y := 0.0
var flying_time := 0.0
var last_impact := 0.0
var reduced_motion := false
var paused := false
var propeller_speed := 0.0
var shapes: Array[CollisionShape3D] = []
var centres: Array[Vector3] = []

# A short clothoid at each end lets the castor follow without a steering jump.
# Precompute once. Each sample holds forward distance, heading and lateral offset.
class TaxiArc:
	const N := 256
	const RAMP := .17
	var table := PackedVector3Array()
	var length: float

	func _init(angle: float, radius: float, match_extent: bool):
		length = angle * radius / (1.0 - RAMP)
		table.append(Vector3.ZERO)
		for i in range(1, N + 1):
			var t := i / float(N)
			var u := minf(t, 1.0 - t)
			var area := u*u/(2*RAMP) if u < RAMP else u - RAMP * .5
			var heading := angle * area / (1.0 - RAMP)
			if t > .5: heading = angle - heading
			var previous := table[i-1]
			var mid := (previous.y + heading) * .5
			var offset := previous + Vector3(cos(mid), 0, sin(mid)) * (length / N)
			offset.y = heading
			table.append(offset)
		if match_extent:
			var correction := radius / table[N].z
			length *= correction
			for i in table.size():
				table[i] *= Vector3(correction, 1, correction)

	func at(distance: float) -> Vector3:
		var t := clampf(distance / length, 0, 1) * N
		var i := mini(floori(t), N-1)
		return table[i].lerp(table[i+1], t-i)

var junction := TaxiArc.new(PI * .5, TURN_RADIUS, true)
var turnaround: TaxiArc
var _backtrack: TaxiArc
var _backtrack_heading := 0.0
var _backtrack_direction := 0.0


func _ready() -> void:
	name = "Skylark"
	collision_layer = 4
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	frame.name = "Airframe"
	add_child(frame)
	if not frame.fit():
		return
	rotor = frame.pieces.Propeller
	turnaround = TaxiArc.new(PI, frame.rest.WheelR.x + .07, false)
	_box(Vector3(0, 1.61, -.03), Vector3(1.27, 1.62, 4.48))
	_box(Vector3(0, 1.42, -.35), Vector3(6.47, .39, 1.22))
	_box(Vector3(0, .47, -.93), Vector3(2.11, .52, .61))
	_box(Vector3(0, 1.62, 1.94), Vector3(2.44, .37, .71))
	_box(Vector3(0, 1.87, -2.28), Vector3(1.87, 1.97, .41))
	chase.name = "Follow"
	chase.top_level = true
	chase.fov = 64
	chase.far = 1150
	add_child(chase)
	nose.name = "Forward"
	nose.position = Vector3(0, 2.17, -3.11)
	nose.fov = 78
	nose.far = 1150
	frame.add_child(nose)
	seat.name="Seat"
	seat.position=Vector3(0,2.57,.135)
	seat.rotation.x=-.237
	seat.near=.44
	seat.far=1150.
	seat.fov=77.
	frame.add_child(seat)
	frame.add_child(deck)
	deck.fit(frame)
	park()


func _box(center: Vector3, dimensions: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.position = center
	collision.shape = shape
	add_child(collision)
	shapes.append(collision)
	centres.append(center)


func _pose_collision() -> void:
	for i in shapes.size():
		shapes[i].transform = Transform3D(frame.basis, frame.transform * centres[i])


func park(summit := false) -> void:
	if ferrying:
		ferrying=false
		piloted=false
	position = SUMMIT_PARK if summit else PARK
	to_summit = false
	_release_power = false
	_backtrack = null
	rotation = Vector3(0, PI / 2, 0)
	frame.reset_rig()
	_pose_collision()
	propeller_speed = 0.0
	guidance = Guidance.TAXI
	taxi_distance = 0
	touched_down = false
	terrain_y = position.y-frame.CONTACT_OFFSET
	speed = 0
	pitch = 0
	climb = 0
	steering = 0
	bank = 0
	airborne = false
	altitude = 0
	flying_time = 0
	velocity = Vector3.ZERO
	_update_camera(0, true)
	reset_physics_interpolation()


func send_home() -> void:
	if not piloted or not airborne:return
	ferrying=true
	remote_seconds=0.
	deck.set_seated(false)
	frame.pieces.CockpitPilot.hide()
	inspection=false
	orbit_view=0
	to_summit=false
	guidance=Guidance.RETURNING
	waypoint=0

func set_piloted(value: bool) -> void:
	ferrying=false
	piloted = value
	deck.set_seated(false)
	frame.pieces.CockpitPilot.visible = value
	if value:
		inspection = false
		orbit_view = 0
		chase.current = true
		_update_camera(0, true)
	else:
		speed = 0.0
		velocity = Vector3.ZERO
		seat.current = false
		_release_power = false
		chase.current = false
		nose.current = false


func in_cockpit() -> bool:
	return piloted and orbit_view==3 and not inspection


func restore_view() -> void:
	deck.set_seated(in_cockpit())
	frame.pieces.CockpitPilot.visible=piloted and not in_cockpit()
	if in_cockpit():
		seat.make_current()
		deck.update_panel(self,0,0)
	elif not inspection and orbit_view==2:
		nose.make_current()
	else:chase.make_current()
	_update_camera(0, true)


func toggle_inspection() -> void:
	inspection = not inspection
	restore_view()


func toggle_seat() -> void:
	orbit_view=0 if in_cockpit() else 3
	inspection=false
	restore_view()


func switch_camera() -> void:
	inspection = false
	orbit_view = 0 if orbit_view==3 else (orbit_view + 1) % 3
	restore_view()


func toggle_return() -> void:
	_assist(false)


func toggle_summit() -> void:
	_assist(true)


func at_summit() -> bool:
	return not airborne and position.x > 55.0 and position.z < -96.0 and absf(position.y - Summit.CENTRE.y) < .6


func _assist(summit: bool) -> void:
	if not airborne:
		return
	if guidance == Guidance.RETURNING and to_summit == summit:
		guidance = Guidance.MANUAL
		to_summit = false
		message.emit("已接手驾驶")
	else:
		guidance = Guidance.RETURNING
		to_summit = summit
		waypoint = 0
		message.emit("正在飞往山顶机场，从瀑布上方进场" if summit else "返航辅助已开启，正在对准柳树机场南侧进场航线")


func _physics_process(delta: float) -> void:
	if paused:
		return
	last_impact = maxf(0.0, last_impact - delta)
	if not piloted:
		frame.advance(delta, self, 0, 0, 0, false, 0)
		propeller_speed = frame.engine_rate
		return
	var turn := Input.get_axis("strafe_right", "strafe_left")
	var tilt := Input.get_axis("walk_back", "walk_forward")
	var power := Input.get_axis("walk_slow", "village_run")
	var brake := Input.is_action_pressed("jump")
	if ferrying:
		remote_seconds+=delta
		turn=0.
		tilt=0.
		power=0.
		brake=false
		if remote_seconds>95. or (not airborne and guidance in [Guidance.TAXI,Guidance.MANUAL]):
			park()
			return
	if guidance == Guidance.RETURNING and (absf(turn) + absf(tilt) > 0.1 or brake):
		guidance = Guidance.MANUAL
		to_summit = false
		message.emit("已接手驾驶")
	var heading := rotation.y
	var descent := maxf(-climb, 0)
	if airborne:
		_fly(delta, turn, tilt, power, brake)
	else:
		_roll(delta, turn, tilt, power, brake)
	var yaw_rate := clampf(angle_difference(heading, rotation.y) / delta, -2, 2)
	frame.advance(delta, self, tilt, yaw_rate, power, brake, descent)
	_pose_collision()
	propeller_speed = frame.engine_rate
	if ferrying:return
	deck.update_panel(self,delta,tilt)
	_update_camera(delta)


# All lengths are measured along the main axle. The tail swings outside each arc.
func _taxi_pose(distance: float, outbound: bool, lead: float) -> Vector3:
	var summit := at_summit()
	var stand := SUMMIT_PARK if summit else PARK
	var line := SUMMIT_ALIGNMENT if summit else ALIGNMENT
	var straight := STRAIGHT - lead
	var quarter := junction.length
	var axle := Vector3(stand.x - lead, stand.y, stand.z)
	if outbound:
		var arc := junction.at(distance - straight)
		axle.x -= minf(straight, distance) + arc.x
		axle.z += arc.z + maxf(0, distance - straight - quarter)
		axle.y = lerpf(stand.y, line.y, smoothstep(12, 16, distance))
		rotation.y = PI * .5 + arc.y
	else:
		# Return along the other side of the taxiway, then brake the inside wheel.
		var exit_arc := junction.at(distance)
		var final_arc := turnaround.at(distance - quarter - straight)
		axle.x = line.x + exit_arc.z + clampf(distance-quarter, 0, straight) + final_arc.x
		axle.z = line.z - exit_arc.x + turnaround.table[-1].z - final_arc.z
		axle.y = lerpf(line.y, stand.y, smoothstep(5, 11, distance))
		rotation.y = final_arc.y - exit_arc.y
	return axle + basis.z * lead


func _taxi(delta: float, power: float) -> void:
	var outbound := guidance == Guidance.TAXI
	if _release_power:
		_release_power = power > 0
		return
	var lead: float = -frame.rest.WheelL.z
	var length := STRAIGHT + junction.length + (0.0 if outbound else turnaround.length - lead)
	var remaining := maxf(0.0, length - taxi_distance)
	var target := 5.5
	if not outbound:
		var run_in := maxf(0, remaining - turnaround.length)
		target = minf(target, sqrt(PAD_TURN_SPEED * PAD_TURN_SPEED + 7.8 * run_in))
		target = minf(target, sqrt(5.4 * remaining))
	if power < 0 or (outbound and power == 0 and speed < .1):
		target = 0
	speed = move_toward(speed, target, 4.8 * delta)
	if speed <= 0:
		velocity = Vector3.ZERO
		return
	var next := minf(length, taxi_distance + speed * delta)
	var wanted := _taxi_pose(next, outbound, lead)
	velocity = (wanted - position) / delta
	if _sweep(wanted - position):
		speed = 0
		guidance = Guidance.MANUAL
		return
	taxi_distance = next
	if next >= length:
		if outbound:
			guidance = Guidance.MANUAL
		else:
			taxi_distance = 0
			velocity = Vector3.ZERO
			speed = 0
			guidance = Guidance.TAXI
			_release_power = power > 0
			if not ferrying:message.emit("已停稳，可以下机")


func _on_runway(p: Vector3) -> bool:
	return Summit.on_runway(p) or (absf(p.x - Island.RUNWAY_X) <= 5.9 and absf(p.z) < Island.RUNWAY_END)


# A late manual touchdown can leave less than the takeoff roll ahead. Use the
# differential braking turn from the apron and aim down the long side instead.
func _check_backtrack() -> void:
	var left := Summit.HALF_LENGTH + (position.z - Summit.CENTRE.z) * signf(basis.z.z)
	if left >= ROTATE_SPEED * ROTATE_SPEED / (2.0 * 4.8) + 1.0:
		return
	var target_yaw := PI if position.z < Summit.CENTRE.z else 0.0
	_backtrack_heading = rotation.y
	_backtrack_direction = 1.0 if (position.x - Summit.CENTRE.x) * basis.z.z > 0.0 else -1.0
	var sweep := wrapf((target_yaw - rotation.y) * _backtrack_direction, 0.0, TAU)
	_backtrack = TaxiArc.new(sweep, frame.rest.WheelR.x + .12, false)
	taxi_distance = 0.0
	message.emit("前方跑道较短，正在掉头起飞")


func _roll(delta: float, turn: float, tilt: float, power: float, brake: bool) -> void:
	var on_strip := _on_runway(position)
	var previous_axis := basis.z
	if absf(turn) > 0.1 or brake:
		guidance = Guidance.MANUAL
		_backtrack = null
	elif guidance == Guidance.MANUAL and not _backtrack and power > 0 and speed < .1 and Summit.on_runway(position):
		_check_backtrack()
	var target := speed
	var rate := 4.8
	if guidance == Guidance.TAXI or guidance == Guidance.PARKING:
		_taxi(delta, power)
		return
	elif _backtrack:
		target = PAD_TURN_SPEED if power > 0 else 0.0
	elif guidance == Guidance.ROLLOUT:
		var line := SUMMIT_ALIGNMENT if at_summit() else ALIGNMENT
		var exit_z: float = line.z + turnaround.table[-1].z - frame.rest.WheelL.z
		var left := position.z - exit_z
		var yaw := atan2(position.x - line.x, maxf(left, 2.0))
		rotation.y = rotate_toward(rotation.y, yaw, delta * 1.2)
		target = minf(10.0, maxf(.8, sqrt(12 * maxf(0, left))))
		rate = 9.0
		if left < .04:
			position = Vector3(line.x, line.y, exit_z)
			rotation.y = 0
			taxi_distance = 0
			guidance = Guidance.PARKING
			speed = 0
			velocity = Vector3.ZERO
			return
	else:
		steering = move_toward(steering, turn, delta * 4.5)
		rotation.y += steering * delta * smoothstep(0, 1.8, speed) * lerpf(1.52, .49, clampf(speed / 14, 0, 1))
		if power > 0:
			target = 21.0 if on_strip else 6.1
		elif power < 0:
			target = 0.0
			rate = 8
		else:
			target = maxf(0, speed - delta * 0.65)
	if brake:
		target = 0
		rate = 15
	speed = move_toward(speed, target, rate * delta)
	if _backtrack:
		taxi_distance = minf(_backtrack.length, taxi_distance + speed * delta)
		rotation.y = _backtrack_heading + _backtrack_direction * _backtrack.at(taxi_distance).y
		if taxi_distance >= _backtrack.length:
			_backtrack = null
			taxi_distance = 0.0
	var axle_correction: Vector3 = (previous_axis - basis.z) * frame.rest.WheelL.z
	velocity = -(previous_axis + basis.z).normalized() * speed + axle_correction / delta
	if speed > 0.01 and _sweep(velocity * delta):
		speed = 0.0
		_backtrack = null
		guidance = Guidance.MANUAL
		return
	var floor_y := _ground_at(position, 0.38)
	if floor_y < position.y - 0.45 or floor_y > position.y + 0.32:
		position -= velocity * delta
		_backtrack = null
		speed = 0
		guidance = Guidance.MANUAL
		return
	position.y = floor_y + frame.CONTACT_OFFSET
	altitude = 0
	if touched_down and (speed < ROTATE_SPEED - 1.5 or power <= 0):
		touched_down = false
	if on_strip and speed >= ROTATE_SPEED and (power > 0 or tilt > 0) and tilt >= 0 and not touched_down and not brake and guidance == Guidance.MANUAL:
		airborne = true
		to_summit = false
		pitch = 0.20
		climb = 3.8
		flying_time = 0
		took_off.emit()


func _yaw_rate(airspeed: float) -> float:
	return lerpf(1.03, .65, airspeed / MAX_SPEED)


func _fly(delta: float, turn: float, tilt: float, power: float, brake: bool) -> void:
	flying_time += delta
	var target_speed := clampf(speed + power * 7.5 * delta, 10, MAX_SPEED)
	if brake:
		target_speed = 9.0
	var target_climb := tilt * minf(15, speed * .58)
	var horizontal := Vector2(position.x, position.z)
	if guidance == Guidance.RETURNING:
		# An aircraft cannot reach a fix inside its turn circle by constant pursuit.
		# Lead the turn at cruising speed, then reduce the capture radius on final.
		var turn_radius := speed / _yaw_rate(speed)
		var lead := clampf(turn_radius + 3.0, 15.5, 51.0)
		var route := SUMMIT_ROUTE if to_summit else RETURN_ROUTE
		var destination: Vector3 = route[waypoint]
		var aim: Vector3 = route[-1]
		var offset := destination - position
		var distance := Vector2(offset.x, offset.z).length()
		# Track the runway centreline through the flare instead of turning back to a passed fix.
		if waypoint == 3:
			offset.z = minf(-16.0, offset.z)
		var desired_heading := atan2(-offset.x, -offset.z)
		turn = clampf(angle_difference(rotation.y, desired_heading) * 2.9, -1, 1)
		target_speed = 23 if waypoint == 0 else 17
		if waypoint >= 2:
			target_speed = 13.0
			var glide := (Summit.CENTRE.y if to_summit else 0.0) + maxf(0, (position.z - aim.z - 13.0) * 0.302)
			target_climb = clampf((glide - position.y) * 1.5 - 4, -10, 8)
		else:
			target_climb = clampf((destination.y - position.y) * .85, -8, 14)
		if waypoint < 3 and distance <= lead:
			waypoint += 1
		elif waypoint == 3 and (position.z < aim.z - 7.0 or (position.z < aim.z + 46.0 and (position.y > aim.y + 32.0 or absf(position.x - aim.x) > 12.0))):
			waypoint = 0
			target_climb = 12.0
			if not ferrying:message.emit("正在复飞，重新对准山顶机场" if to_summit else "正在复飞，重新对准柳树机场")
	elif horizontal.length() > 320:
		var home := atan2(position.x, position.z)
		turn = clampf(angle_difference(rotation.y, home) * 2.0, -1, 1)
		target_climb = clampf((46.0 - position.y) * .6, -7, 10)
		target_speed = 20
	else:
		if flying_time < 4.0 and tilt >= 0:
			target_climb = maxf(target_climb, 7.4)
		if speed < 12 or brake:
			target_climb = minf(target_climb, -2.9)
		if position.y > MAX_CEILING - 5:
			target_climb = minf(target_climb, (MAX_CEILING - position.y) * .65)
	# Round out the glide above the runway, including a steep manual approach.
	var deck_y := Summit.CENTRE.y if Summit.on_runway(position) else 0.0
	if _on_runway(position) and position.y - deck_y < 7.0 and target_climb < 0:
		target_climb = maxf(target_climb, -maxf(1.05, (position.y - deck_y) * 1.2))
	speed = move_toward(speed, target_speed, delta * (12 if brake else 8.5))
	steering = move_toward(steering, turn, delta * 3.0)
	rotation.y += steering * delta * _yaw_rate(speed)
	bank = lerpf(bank, steering * .53, 1.0 - exp(-delta * 4.5))
	climb = move_toward(climb, target_climb, delta * 10.5)
	pitch = lerpf(pitch, atan2(climb, speed), 1.0 - exp(-delta * 5.0))
	velocity = -basis.z * speed + Vector3.UP * climb
	if guidance==Guidance.MANUAL:
		velocity.x+=crosswind+breeze*smoothstep(3.,14.,altitude)
	var next := position + velocity * delta
	terrain_y = _ground_at(next, 1.6)
	altitude = maxf(0.0, next.y - terrain_y)
	var on_strip := _on_runway(next)
	if next.y <= terrain_y + 0.045 and climb <= 0:
		if on_strip:
			touchdown_rate = maxf(.001,-climb)
			position = Vector3(next.x, terrain_y + frame.CONTACT_OFFSET, next.z)
			airborne = false
			touched_down = true
			steering = 0
			climb = 0
			bank = 0
			pitch = 0
			altitude = 0
			var assisted := guidance == Guidance.RETURNING and to_summit == Summit.on_runway(next)
			guidance = Guidance.ROLLOUT if assisted else Guidance.MANUAL
			to_summit = false
			if not ferrying:landed.emit()
			return
		_recover()
		return
	if _sweep(velocity * delta):
		_recover()


func _sweep(motion: Vector3) -> bool:
	return move_and_collide(motion, false, .004) != null


func _recover() -> void:
	var remote:=ferrying
	park()
	if remote:return
	last_impact = 2.0
	message.emit("已由机场救援队送回停机坪")


func _ground_at(p: Vector3, above: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(p + Vector3.UP * above, Vector3(p.x, -15, p.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var floor_y: float = hit.position.y if not hit.is_empty() else -15.0
	return maxf(floor_y, Island.water_at(p))


func _update_camera(delta: float, snap := false) -> void:
	var focus := position + Vector3.UP * 1.8
	var distance := 10.25 if orbit_view == 0 else 23.0
	var height := 3.66 if orbit_view == 0 else 12.5
	var clearance := smoothstep(0, 11, altitude)
	distance = lerpf(7.6 if orbit_view == 0 else 9.1, distance, clearance)
	height = lerpf(4.15 if orbit_view == 0 else 8.3, height, clearance)
	var wanted := focus + basis.z * distance + Vector3.UP * (height - pitch * 4)
	if inspection:
		focus = position + Vector3.UP * 1.38
		wanted = focus + basis.x * 6.46 + basis.z * 4.28 + Vector3.UP * lerpf(.46, 3.74, clearance)
	var obstacle := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(focus, wanted, 1))
	if inspection and obstacle and obstacle.position.distance_to(focus) < 4.6:
		wanted = focus - basis.x * 6.46 + basis.z * 4.28 + Vector3.UP * lerpf(1.2, 3.74, clearance)
		obstacle = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(focus, wanted, 1))
		if obstacle and obstacle.position.distance_to(focus) < 4.6:
			wanted = focus + basis.z * 6.0 + Vector3.UP * 5.2
			obstacle = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(focus, wanted, 1))
	if obstacle:
		wanted = obstacle.position + obstacle.normal * .38
	var blend := 1.0 if snap or (inspection and chase.global_position.distance_to(wanted) > 6) else 1.0 - exp(-9.0 * delta)
	chase.global_position = chase.global_position.lerp(wanted, blend)
	var target := focus - basis.z * lerpf(1.6,4.3,clearance) + Vector3.UP * (pitch * 5.5)
	if inspection:target = focus - basis.z * .32
	if chase.global_position.distance_to(target) > .1:
		chase.look_at(target, Vector3.UP)
		if not reduced_motion:
			chase.rotate_object_local(Vector3.BACK, bank * .15)
	chase.fov = 44.0 if inspection else (64.0 + speed * .24 if not reduced_motion else 64.0)
