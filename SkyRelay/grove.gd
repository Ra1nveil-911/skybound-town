extends Node3D

const SPECIES := ["Linden", "Moonvine", "Amber"]
var instances: Array[MeshInstance3D] = []
var levels := []
var choices := PackedByteArray()
var patches: Array
var last_view := Vector3.INF


func plant(island: Node3D) -> void:
	name = "Orchard"
	var art: Node3D = island.load_art("res://assets/orchard.glb")
	for tag in SPECIES:
		var family := []
		for lod in 3:
			var tree := art.get_node(tag + str(lod)) as MeshInstance3D
			family.append(tree.mesh)
		levels.append(family)
	art.free()
	patches = JSON.parse_string(FileAccess.get_file_as_string("res://assets/grove.json"))
	for row in patches:
		if is_equal_approx(float(row[1]),-5.0) and is_equal_approx(float(row[3]),44.0):
			row[1]=-2.52
			row[2]=1.26
			row[3]=45.1
		var kind := int(row[0])
		var scale_factor := float(row[4])
		var tree := MeshInstance3D.new()
		tree.name = SPECIES[kind] + str(instances.size())
		tree.mesh = levels[kind][2]
		tree.position = Vector3(row[1], row[2], row[3])
		tree.rotation.y = row[5]
		tree.scale = Vector3.ONE * scale_factor
		tree.visibility_range_end = 400
		tree.visibility_range_end_margin = 15
		tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tree)
		instances.append(tree)
		choices.append(2)
		if not row[6]:
			var solid := CollisionShape3D.new()
			solid.name = "Trunk" + str(instances.size())
			var trunk := CylinderShape3D.new()
			trunk.radius = .39 * scale_factor
			trunk.height = 3.88 * scale_factor
			solid.position = tree.position + Vector3.UP * trunk.height * .5
			solid.shape = trunk
			island.scenery.add_child(solid)
	_refresh(Vector3(-21, 2, 8))


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(last_view) > 2.25:
		_refresh(camera.global_position)


func _refresh(eye: Vector3) -> void:
	last_view = eye
	for i in instances.size():
		var tree := instances[i]
		var row: Array = patches[i]
		var distance := eye.distance_to(tree.position) / clampf(row[4], .85, 1.4)
		# Keep the same mesh when hovering near a transition.
		var near_limit := 19 if choices[i] == 0 else 16
		var far_limit := 46 if choices[i] == 2 else 52
		var lod := 0 if distance < near_limit else (1 if distance < far_limit else 2)
		if lod == choices[i]:continue
		choices[i] = lod
		tree.mesh = levels[int(row[0])][lod]
		tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lod < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
