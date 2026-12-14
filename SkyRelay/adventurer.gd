extends Node3D

const ASSET := "res://assets/courier.glb"
const LOOPS := [&"Idle", &"Walk", &"Run", &"Fall"]
const ACTIONS := [&"Idle", &"Walk", &"Run", &"Jump", &"Fall", &"Land"]
var animator: AnimationPlayer
var action: StringName
var facing := 0.0


func _ready() -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(ASSET, state) != OK:
		push_error("Could not load the adventurer model.")
		return
	var model := document.generate_scene(state) as Node3D
	if not is_instance_valid(model):
		push_error("Could not instantiate the adventurer model.")
		return
	model.rotation.y = PI
	add_child(model)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		push_error("The adventurer model has no AnimationPlayer.")
		return
	animator = players[0]
	for clip in ACTIONS:
		if not animator.has_animation(clip):
			push_error("The adventurer model is missing animation %s." % clip)
			animator = null
			return
	for clip in LOOPS:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_play(&"Idle", 0.0)


func update_motion(delta: float, velocity: Vector3, grounded: bool, just_jumped: bool, just_landed: bool, walking: bool) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed > 0.25:
		facing = lerp_angle(facing, atan2(-velocity.x, -velocity.z), minf(delta * 15.0, 1.0))
	global_rotation.y = facing
	if not is_instance_valid(animator):
		return
	animator.speed_scale = 1.0
	if just_jumped:
		_play(&"Jump", 0.08)
	elif not grounded:
		if velocity.y <= 0.0:
			_play(&"Fall", 0.14)
	elif just_landed:
		_play(&"Land", 0.06)
	elif action != &"Land" or not animator.is_playing():
		if speed < 0.25:
			_play(&"Idle", 0.16)
		elif walking:
			_play(&"Walk", 0.14)
			animator.speed_scale = clampf(speed / 1.5, 0.3, 1.3)
		else:
			_play(&"Run", 0.14)
			animator.speed_scale = clampf(speed / 8.6, 0.4, 1.15)


func reset_pose(heading: float) -> void:
	facing = heading
	global_rotation.y = heading
	action = &""
	_play(&"Idle", 0.0)
	if is_instance_valid(animator):
		animator.advance(0)


func set_motion_enabled(enabled: bool) -> void:
	if is_instance_valid(animator):
		animator.speed_scale = 1.0 if enabled else 0.0


func _play(clip: StringName, blend: float) -> void:
	if action == clip or not is_instance_valid(animator):
		return
	action = clip
	animator.play(clip, blend)
