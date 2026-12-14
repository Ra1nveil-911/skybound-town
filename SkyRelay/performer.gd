extends Node3D

var player: AnimationPlayer
var present := false
var seconds := 0.0
var active_clip := &""
var rate := 1.0
var walking:=false
var working:=false


func prepare(index: int) -> void:
	name = "Figure%d" % index
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var file := "res://assets/cast_%d.glb" % index
	if document.append_from_file(file, state) != OK:
		push_error("Cannot load " + file)
		return
	var model := document.generate_scene(state) as Node3D
	add_child(model)
	player = model.find_children("*", "AnimationPlayer", true, false).front() as AnimationPlayer
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if index<5:
		for clip in [&"Walk",&"Work"]:
			player.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	for clip in [&"Idle", &"Talk", &"Greet"]:
		var anim := player.get_animation(clip)
		anim.loop_mode = Animation.LOOP_NONE if clip == &"Greet" else Animation.LOOP_LINEAR
	for piece in model.find_children("*", "MeshInstance3D", true, false):
		piece.visibility_range_end = 43.0
		piece.visibility_range_end_margin = 3.0
		for surface in piece.mesh.get_surface_count():
			var mat := piece.mesh.surface_get_material(surface) as StandardMaterial3D
			if mat.albedo_texture:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				mat.roughness = .86
				if piece.mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR:
					mat.vertex_color_use_as_albedo = true
					mat.vertex_color_is_srgb = false
	rate = [.98, 1.03, 1.01, .96, .91, .76][index]
	_play(&"Idle", 0)
	player.advance(.7 * index)


func _play(clip: StringName, blend: float) -> void:
	if clip == active_clip:
		return
	active_clip = clip
	player.play(clip, blend, rate)


func say(line: String) -> void:
	seconds = clampf(line.length() * .135 + line.count("，") * .23, 1.8, 7.6)
	present = true
	_play(&"Talk", .21)


func advance(delta: float, distance_squared: float, speaking: bool) -> void:
	if not speaking:
		seconds = 0
	if distance_squared > 18.0:
		present = false
	if distance_squared > 900:
		return
	if speaking and seconds > 0:
		seconds = maxf(0, seconds - delta)
	elif walking and not speaking:
		_play(&"Walk",.175)
	elif not present and distance_squared < 9.4:
		present = true
		_play(&"Greet", .26)
	elif active_clip != &"Greet" or not player.is_playing() or not present:
		_play(&"Work" if working and not speaking and distance_squared>4. else &"Idle", .33)
	player.advance(delta)
