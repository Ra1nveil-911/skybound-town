extends Node

# Rendering meshes only. Physics uses the original geometry throughout.
var entries := []
var previous := Vector3.INF


func prepare(island: Node3D) -> void:
	name = "SceneryDetail"
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file("res://assets/distance.glb", state) != OK:
		push_warning("Distant meshes unavailable")
		return
	var group := document.generate_scene(state)
	for reduced in group.get_children():
		if not reduced is MeshInstance3D:
			continue
		var item: MeshInstance3D
		for source in [island.coast, island.town, island.harbor]:
			item = source.get_node_or_null(NodePath(reduced.name)) as MeshInstance3D
			if item:break
		if not item:
			push_warning("Unmatched distant mesh " + str(reduced.name))
			continue
		var label := str(item.name)
		# Validate against the repaired treeline, including at a distance.
		var proxy := island.alpine.get_node_or_null(label+"Far") as MeshInstance3D
		if proxy:
			reduced.mesh = proxy.mesh
			proxy.free()
		var original := item.mesh
		var extent := original.get_aabb()
		var error: float = extent.get_center().distance_to(reduced.mesh.get_aabb().get_center())
		if error > extent.size.length() * .12:
			push_warning("Distant mesh origin mismatch " + label)
			continue
		if original.surface_get_material(0):
			reduced.mesh.surface_set_material(0, original.surface_get_material(0))
		var threshold := 23.0
		if label.begins_with("Evergreen_") or label.begins_with("Outcrop_"):
			threshold = 26.0
		elif label.begins_with("Understory_"):
			threshold = 12.0
			item.visibility_range_end = 85.0
			item.visibility_range_end_margin = 10.0
		elif label == "GardenColor":
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			threshold = 12.0
		elif label == "Lifeboat":
			threshold = 18.0
		var textured: bool = (original.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV) != 0
		if textured and not (reduced.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV):
			push_warning("Missing distant UVs " + label)
			continue
		entries.append([item, original, reduced.mesh, extent, threshold, item.cast_shadow])
	group.free()
	update_view(Vector3(-21,2,8))


func refit_valley(valley: Node3D) -> void:
	for entry in entries:
		if entry[0].name=="GardenColor":
			entry[2]=valley.get_node("GardenColorFar").mesh
			entry[0].mesh=entry[1]
			valley.get_node("GardenColorFar").free()
	for key in ["ValleyBooks","DawnCathedral"]:
		var item:=valley.get_node(key) as MeshInstance3D
		var proxy:=valley.get_node(key+"Far") as MeshInstance3D
		entries.append([item,item.mesh,proxy.mesh,item.get_aabb(),34.0 if key=="ValleyBooks" else 47.0,item.cast_shadow])
		proxy.free()
	update_view(previous)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(previous) > 2.25:
		update_view(camera.global_position)


func update_view(eye: Vector3) -> void:
	previous = eye
	for entry in entries:
		var item: MeshInstance3D = entry[0]
		var box: AABB = item.global_transform * entry[3]
		var offset := eye - eye.clamp(box.position, box.end)
		var far: bool = item.mesh == entry[2]
		var threshold: float = entry[4] + (-2.5 if far else 2.5)
		if (offset.length_squared() > threshold * threshold) != far:
			item.mesh = entry[1] if far else entry[2]
			item.cast_shadow = entry[5] if far else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
