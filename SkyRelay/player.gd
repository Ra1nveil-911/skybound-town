extends CharacterBody3D

const Adventurer = preload("res://adventurer.gd")
const SPEED := 8.6
const WALK_SPEED := 1.5
const LIFT := 8.3
const GRAVITY := 20.0
const MOUSE_SENSITIVITY := 0.0024

var active := true:
	set(value):
		active = value
		if is_instance_valid(adventurer):
			adventurer.set_motion_enabled(value)
var camera: Camera3D
var orbit_camera: Camera3D
var orbit_arm: SpringArm3D
var adventurer: Node3D
var first_person := false
var exploring := false
var airborne := false
var pitch := -0.14
var swimming := false
var sensitivity := 1.0
var body_collision: CollisionShape3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 5
	floor_snap_length = 0.23
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.7
	capsule.radius = 0.34
	var collision := CollisionShape3D.new()
	body_collision = collision
	collision.shape = capsule
	collision.position.y = 0.85
	add_child(collision)
	camera = Camera3D.new()
	camera.position.y = 1.56
	camera.fov = 79.0
	add_child(camera)
	orbit_arm = SpringArm3D.new()
	orbit_arm.position = Vector3(0.42, 1.33, 0)
	orbit_arm.spring_length = 3.8
	orbit_arm.collision_mask = 1
	orbit_arm.margin = 0.12
	var probe := SphereShape3D.new()
	probe.radius = 0.19
	orbit_arm.shape = probe
	add_child(orbit_arm)
	orbit_camera = Camera3D.new()
	orbit_camera.fov = 77.0
	orbit_arm.add_child(orbit_camera)
	adventurer = Adventurer.new()
	add_child(adventurer)
	_update_view()


func _unhandled_input(event: InputEvent) -> void:
	if active and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY * sensitivity)
		pitch = clampf(pitch - event.relative.y * MOUSE_SENSITIVITY * sensitivity, -1.38, 1.38)
		_update_pitch()
	elif active and event.is_action_pressed("switch_view"):
		first_person = not first_person
		_update_view()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not active:
		return
	var axis := Input.get_vector("strafe_left", "strafe_right", "walk_forward", "walk_back")
	var direction := basis * Vector3(axis.x, 0, axis.y)
	var grounded := is_on_floor()
	var walking := Input.is_action_pressed("walk_slow")
	if exploring:
		walking = not Input.is_action_pressed("village_run")
	var speed := WALK_SPEED if walking else SPEED
	if exploring and not walking:
		speed = 5.2
	var water_level := _water_level() if exploring else -INF
	var immersion := water_level - position.y
	swimming = immersion > 0.45
	if swimming:
		speed = 2.1
	var acceleration := 40.0 if grounded else 15.0
	var target:=Vector2(direction.x,direction.z)*speed
	if swimming:
		var radial:=Vector2(position.x,position.z)
		target-=radial.normalized()*smoothstep(247.,293.,radial.length())*2.65
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.y, acceleration * delta)
	var jumped := grounded and Input.is_action_just_pressed("jump")
	if swimming:
		velocity.y += (18.0 * (immersion - 0.95) - 5.0 * velocity.y) * delta
	elif not grounded:
		velocity.y -= GRAVITY * delta
	elif jumped:
		velocity.y = LIFT
	move_and_slide()
	var landed := airborne and is_on_floor()
	airborne = not is_on_floor()
	var motion := get_real_velocity() if exploring else velocity
	adventurer.update_motion(delta, motion, not airborne, jumped, landed, walking)


func _water_level() -> float:
	return preload("res://island.gd").water_at(position)


func reset_to(point: Vector3, heading: float) -> void:
	global_position = point
	rotation.y = heading
	pitch = -0.14
	_update_pitch()
	velocity = Vector3.ZERO
	swimming = false
	airborne = false
	adventurer.reset_pose(heading)
	reset_physics_interpolation()


func _update_view() -> void:
	_update_pitch()
	camera.current = first_person
	orbit_camera.current = not first_person
	adventurer.visible = not first_person


func _update_pitch() -> void:
	camera.rotation.x = pitch
	orbit_arm.rotation.x = clampf(pitch, -0.96, 0.38)
