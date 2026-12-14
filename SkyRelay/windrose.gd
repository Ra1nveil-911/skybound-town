extends Node3D

# World-space foot positions. The four stations are in chapter order.
const CENTER := Vector3(-130, 1.6, 185)
const PIER := Vector3(-130, -2.2, 209)
const LANDMARKS := [
	Vector3(-140, 1.6, 177), Vector3(-120, 1.6, 177),
	Vector3(-118, 1.6, 191), Vector3(-141, 1.6, 193)
]
const COLORS := [Color("#ff9d5e"), Color("#62ddd9"), Color("#b4baff"), Color("#ffe1a0")]
const LENSES := ["WaxLight", "BellLight", "StarLight", "VigilLight"]
const SOLIDS := ["WindroseBank", "WaveRock", "CliffPines", "PineBranches", "Postbox", "FogBell", "Orrery", "Pavilion", "Woodwork", "Mooring"]
const DECOR := ["Petals", "MarshGrass", "Trimmings", "IsletPebbles"]
var art: Node3D
var lit_mask := 0
var _solid := StaticBody3D.new()
var _lenses: Array[StandardMaterial3D] = []
var _lamps: Array[OmniLight3D] = []
var _lantern: StandardMaterial3D
var _rim: StandardMaterial3D
var _sails: Node3D
var _orbit: Node3D
var _chimes: Node3D
var _weather: Node
var _time := 0.
var _plane: Node


func setup(game) -> void:
	if art:
		return
	name = "Windrose"
	_weather = game.weather
	_plane = game.plane
	art = game.island.load_art("res://assets/windrose.glb")
	art.name = "WestIslet"
	art.reparent(self, true)
	_solid.name = "WindroseGround"
	add_child(_solid)
	for mesh: MeshInstance3D in art.get_children():
		if mesh.name in SOLIDS:
			var surface := CollisionShape3D.new()
			surface.name = mesh.name
			surface.shape = mesh.mesh.create_trimesh_shape()
			surface.shape.backface_collision = true
			surface.transform = mesh.transform
			_solid.add_child(surface)
		if mesh.name in DECOR:
			mesh.visibility_range_end = 87.
			mesh.visibility_range_end_margin = 12.
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif mesh.name in ["Mosaic", "Paths", "Windlights", "Signatures"]:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sails = art.get_node("Breeze")
	_orbit = art.get_node("SkyRing")
	_chimes = art.get_node("BronzeChime")
	_lantern = _emissive("Windlights")
	_rim = _emissive("Signatures")
	for i in LANDMARKS.size():
		_lenses.append(_emissive(LENSES[i]))
		var lamp := OmniLight3D.new()
		lamp.position = LANDMARKS[i] + Vector3.UP * 1.96 + (LANDMARKS[i] - CENTER).normalized() * .83
		lamp.light_color = COLORS[i]
		lamp.omni_range = 6.2
		lamp.omni_attenuation = 1.4
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 38.
		lamp.distance_fade_length = 12.
		add_child(lamp)
		_lamps.append(lamp)
	_illuminate()
	_bake_tide(art.get_node("WindroseBank"))


func _emissive(part: String) -> StandardMaterial3D:
	var paint: StandardMaterial3D = art.get_node(part).material_override
	paint.emission_enabled = true
	paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	paint.emission = Color.WHITE
	return paint


func set_lit(mask: int) -> void:
	lit_mask = mask & 15
	if art:
		_illuminate()


func _illuminate() -> void:
	var night: float = 1. - _weather.daylight
	_lantern.emission_energy_multiplier = .58 + 4.2 * night
	_rim.emission_energy_multiplier = (.36 if lit_mask == 15 else .025) + (1.87 if lit_mask == 15 else .37) * night
	for i in _lenses.size():
		var active := bool(lit_mask & (1 << i))
		_lenses[i].emission_energy_multiplier = 4.9 if active else .2 + .75 * night
		_lamps[i].light_energy = (.37 + 4.8 * night) if active else (.14 + 1.6 * night)


func advance(dt: float) -> void:
	if not art:
		return
	_time = fposmod(_time + dt, TAU * 100.)
	_illuminate()
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(CENTER) > 240. * 240.:
		return
	var motion := .25 if _plane.reduced_motion else 1.
	_sails.rotate_object_local(Vector3.BACK, dt * motion * (.59 + .16 * sin(_time * .7)))
	_orbit.rotate_object_local(Vector3.UP, dt * motion * (.69 if lit_mask & 4 else .21))
	_chimes.rotation.z = sin(_time * 1.83) * motion * (.18 if lit_mask & 2 else .055)


# Blend the new beach into the island's existing sea shader. Only sample the
# shoreline triangles; never alter the source depth map or any river channel.
func _bake_tide(bank: MeshInstance3D) -> void:
	if DisplayServer.get_name() == "headless" or not _weather.soundings:
		return
	var depth: Image = _weather.soundings.get_image()
	if not depth or depth.is_empty():
		return
	var scale_px := Vector2(depth.get_size()) / 552.
	var data := bank.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for i in range(0, faces.size(), 3):
		var a: Vector3 = bank.transform * verts[faces[i]]
		var b: Vector3 = bank.transform * verts[faces[i + 1]]
		var c: Vector3 = bank.transform * verts[faces[i + 2]]
		if minf(a.y, minf(b.y, c.y)) > -1.35 or maxf(a.y, maxf(b.y, c.y)) < -7.:
			continue
		var u := (Vector2(a.x, a.z) + Vector2.ONE * 276.) * scale_px - Vector2.ONE * .5
		var v := (Vector2(b.x, b.z) + Vector2.ONE * 276.) * scale_px - Vector2.ONE * .5
		var w := (Vector2(c.x, c.z) + Vector2.ONE * 276.) * scale_px - Vector2.ONE * .5
		var lo := u.min(v.min(w)).ceil()
		var hi := u.max(v.max(w)).floor()
		var determinant := (v - u).cross(w - u)
		if absf(determinant) < .0001:
			continue
		for y in range(int(lo.y), int(hi.y) + 1):
			for x in range(int(lo.x), int(hi.x) + 1):
				var p := Vector2(x, y) - u
				var t := p.cross(w - u) / determinant
				var s := (v - u).cross(p) / determinant
				if t < 0. or s < 0. or s + t > 1.:
					continue
				var bed := a.y + t * (b.y - a.y) + s * (c.y - a.y)
				var color := depth.get_pixel(x, y)
				color.r = minf(color.r, clampf((-2. - bed) / 5., 0., 1.))
				depth.set_pixel(x, y, color)
	if depth.has_mipmaps():
		depth.generate_mipmaps()
	_weather.soundings.update(depth)
