extends Node

const CENTRE := Vector3(68, 31, -132)
const HALF_LENGTH := 28.0
const MAILBOX := Vector3(87, 31, -144)

var weather: Node3D
var glass: StandardMaterial3D
var pennant: MeshInstance3D
var phase := 0.0


static func on_runway(point: Vector3) -> bool:
	return absf(point.x - CENTRE.x) <= 5.9 and absf(point.z - CENTRE.z) < HALF_LENGTH


static func install(island: Node3D) -> void:
	var art: Node3D = island.load_art("res://assets/summit.glb")
	art.name = "SummitStation"
	var site: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/summit.json"))
	_grade(island.coast.get_node("IslandTerrain"), site.terrain)
	for chunk: String in site.chunks:
		var source := art.get_node(chunk) as MeshInstance3D
		var region: Node3D = island.alpine if chunk.begins_with("Strata") else island.coast
		region.get_node(chunk).mesh = source.mesh
		source.free()
		# SceneryDetail consumes the replacement lod when it builds the distance table.
		var proxy := art.get_node_or_null(chunk + "Far")
		if proxy:
			proxy.reparent(island.alpine)
	for slab in site.paving:
		island._obstacle("SummitPaving", Vector3(slab[0], CENTRE.y-.18, slab[1]), Vector3(slab[2], .36, slab[3]))
	for item: MeshInstance3D in art.get_children():
		match item.name:
			"SummitPostOffice", "SummitAirmail", "SummitSignal", "SummitParcels", "SummitLookout", "SummitVerge":
				item.create_trimesh_collision()
			"SummitFlowers":
				item.visibility_range_end = 98
				item.visibility_range_end_margin = 12
				item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_:
				item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var controller = new()
	controller.name = "SummitSignals"
	controller.weather = island.get_parent().weather
	controller.weather._light(Vector3(85.7, 33.41, -143.73), 6.8)
	controller.weather._light(Vector3(89.87, 32.56, -155.78), 5.8)
	controller.glass = art.get_node("SummitGlass").material_override
	controller.glass.emission_enabled = true
	controller.glass.emission = Color("#ffb65b")
	controller.pennant = art.get_node("SummitSwallowtail")
	island.add_child(controller)


func _process(delta: float) -> void:
	glass.emission_energy_multiplier = .13 + 2.75 * (1.0 - weather.daylight)
	phase += delta * (2.65 + absf(weather.breeze))
	pennant.rotation.y = .125*sin(phase) + .075*sin(phase*1.77)


# Godot compresses positions by up to 8 mm. Index the 1.5 m source grid in XZ,
# then check its original elevation to keep unrelated terrain edits intact.
static func _grade(terrain: MeshInstance3D, patch: Array) -> void:
	var data := {}
	for row in patch:
		data[Vector2i(roundi(row[0]*.01), roundi(row[2]*.01))] = row
	var arrays := terrain.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		var p := points[i]
		if p.x <= 53 or p.x >= 100 or p.z >= -95 or p.z <= -169:
			continue
		var row = data.get(Vector2i(roundi(p.x*10), roundi(p.z*10)))
		if row != null and absf(p.y - row[1]*.001) < .01:
			points[i].y = row[3]
			normals[i] = Vector3(row[4], row[5], row[6])
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var updated := ArrayMesh.new()
	updated.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	updated.surface_set_material(0, terrain.mesh.surface_get_material(0))
	terrain.mesh = updated
