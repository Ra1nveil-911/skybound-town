extends Node3D

const ENTRY := Vector3(92,.85,149)
const EXIT := Vector3(139,.85,151)
const POINTS := [Vector3(100,.85,151), Vector3(115,.85,162), Vector3(131,.85,153)]
const STANDS := [Vector3(100,.85,153.4), Vector3(115,.85,159.6), Vector3(131,.85,155.4)]
const WEST := [
	Vector3(65,.41,136.45), Vector3(75,.41,136.45), Vector3(80,.49,136.45),
	Vector3(84,.61,139.3), Vector3(87.5,.73,144.7), ENTRY
]
const PASSAGE := [
	ENTRY, STANDS[0], Vector3(107,.85,157), STANDS[1],
	Vector3(123,.85,158.5), STANDS[2], EXIT
]
const EAST := [
	EXIT, Vector3(144,.85,148.5), Vector3(145,.85,144), Vector3(142,.85,141),
	Vector3(138,.85,140), Vector3(134,1.2,140)
]
const TRAIL := [
	Vector3(134,1.17,140), Vector3(132,1.03,134), Vector3(131.5,.84,126),
	Vector3(130.5,1.35,119), Vector3(125,2.91,112), Vector3(122,7.06,105),
	Vector3(121,9.31,100), Vector3(119.7,9.4,97.3), Vector3(115,9.4,96.4),
	Vector3(111.6,9.14,94.2), Vector3(111,9.14,92.7)
]
const LOOKOUT := Vector3(112,15.16,157)
const RIDGE := [
	Vector3(134,1.17,140), Vector3(131.5,2.19,141.4), Vector3(127.4,3.86,142.9),
	Vector3(120,6.85,144.3), Vector3(113.6,9.46,145.85), Vector3(108.2,11.69,147),
	Vector3(105.6,12.83,149.2), Vector3(106.,13.96,152.8), Vector3(109.4,15.16,155.8), LOOKOUT
]
const LENSES := ["NacreLight", "PitchLight", "PhonoLight"]
const COLORS := [Color("#ff9a77"), Color("#51ffe7"), Color("#ffc454")]
const RESPONSES := [Vector3(100,2.45,152.1), Vector3(115,2.65,160.9), Vector3(131,2.53,154.1)]

var art: Node3D
var _lenses: Array[StandardMaterial3D] = []
var _signals: Array[OmniLight3D] = []
var _pulses := Vector3.ZERO
var _mask := 0
var _glass: StandardMaterial3D
var _lamps: Array[OmniLight3D] = []
var _arch := StaticBody3D.new()


func setup(island: Node3D) -> void:
	name = "TidalPost"
	art = island.load_art("res://assets/grotto.glb")
	art.name = "SeaCaves"
	_arch.name = "LittoralArch"
	add_child(_arch)
	for item: MeshInstance3D in art.get_children():
		match item.name:
			"SeaArch", "Basalt", "TidalWalk", "Trestles", "Jetty", "Lightkeepers", "Lookout", "OldKeel", "CopperCases", "CrystalBeds", "Promontory":
				var shape := CollisionShape3D.new()
				shape.name = item.name
				shape.shape = item.mesh.create_trimesh_shape()
				shape.shape.backface_collision = true
				shape.transform = item.transform
				_arch.add_child(shape)
			"SeaThrift", "Patina", "Letters", "PinLamps", "TideStars":
				item.visibility_range_end = 78.
				item.visibility_range_end_margin = 10.
				item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			"HeadlandTrack":
				item.visibility_range_end = 132.
				item.visibility_range_end_margin = 14.
				item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in POINTS.size():
		_lenses.append(_emissive(LENSES[i],.35))
		_signals.append(_light(RESPONSES[i],COLORS[i],5.5,1.15))
	_glass = _emissive("PinLamps",1.85)
	_emissive("CrystalBeds",.92)
	_emissive("TideStars",2.25)
	for point in [Vector3(83,2.6,140),Vector3(91,3.05,149),Vector3(139,3.05,151),Vector3(144,2.7,142)]:
		_lamps.append(_light(point,Color("#ffb657"),7.,.35))
	_lamps.append(_light(Vector3(114.25,17.73,158),Color("#ffd998"),6.5,.35))
	_light(Vector3(104,3.4,157.25),Color("#58d8ff"),8.,2.85)
	_light(Vector3(111,3.2,156),Color("#ffbb73"),8.2,3.18)
	_light(Vector3(122,2.2,161.4),Color("#68edd8"),8.5,3.1)
	_light(Vector3(128,3.4,155),Color("#ffc474"),7.8,2.28)
	_refresh()
	set_process(false)


func _emissive(part: String, strength: float) -> StandardMaterial3D:
	var paint: StandardMaterial3D = art.get_node(part).material_override
	paint.emission_enabled = true
	paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	paint.emission = Color.WHITE
	paint.emission_energy_multiplier = strength
	return paint


func _light(at: Vector3, tint: Color, radius: float, energy: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.omni_range = radius
	lamp.light_energy = energy
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 41.
	lamp.distance_fade_length = 19.
	add_child(lamp)
	return lamp


func sheltered(eye: Vector3) -> bool:
	if eye.x < 88. or eye.x > 142. or eye.y > 12. or eye.z < 139. or eye.z > 169.:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye,eye+Vector3.UP*25.,1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.get("collider") == _arch


func illuminate(night: float) -> void:
	_glass.emission_energy_multiplier = 1.68 + 1.77 * night
	for lamp in _lamps:
		lamp.light_energy = .35 + 2.9 * night


func set_resonance(mask: int) -> void:
	var state := mask & 7
	if state == _mask:
		return
	_mask = state
	_refresh()


func pulse(index: int) -> void:
	if index < 0 or index >= POINTS.size():
		return
	_pulses[index] = 1.
	_refresh()
	set_process(true)


func _refresh() -> void:
	for i in _lenses.size():
		var active := bool(_mask & (1 << i))
		_lenses[i].emission_energy_multiplier = (3.7 if active else .32) + 5.2 * _pulses[i]
		_signals[i].light_energy = (3.4 if active else 1.2) + 6.4 * _pulses[i]


func _process(delta: float) -> void:
	_pulses = (_pulses - Vector3.ONE * delta * 1.2).max(Vector3.ZERO)
	_refresh()
	if _pulses == Vector3.ZERO:
		set_process(false)
