extends Node

var beam: SpotLight3D
var glass: StandardMaterial3D


static func install(island: Node3D) -> void:
	var art: Node3D = island.load_art("res://assets/beacon.glb")
	art.name = "Cape"
	# Replace the shared surfaces before Island builds their collision shapes.
	for label in ["TimberAndTowers", "Details", "IslandWindows"]:
		var cleaned := art.get_node(label) as MeshInstance3D
		island.coast.get_node(label).mesh = cleaned.mesh
		cleaned.free()
	var tower := art.get_node("CapeLight") as MeshInstance3D
	var proxy := art.get_node("CapeLightFar") as MeshInstance3D
	island.detail.entries.append([tower, tower.mesh, proxy.mesh, tower.get_aabb(), 57., tower.cast_shadow])
	_solid(island.scenery, proxy)
	var lamp := new()
	lamp.name = "Signal"
	lamp.glass = tower.mesh.surface_get_material(1)
	proxy.mesh.surface_set_material(1, lamp.glass)
	lamp.glass.emission_enabled = true
	lamp.glass.albedo_color = Color("#a47945")
	lamp.beam = island.get_parent().weather.beacon
	art.add_child(lamp)
	proxy.free()


func _process(_delta: float) -> void:
	# Match the chapter-two blackout, steady amber and blinking green signals.
	glass.emission = beam.light_color
	glass.emission_energy_multiplier = sqrt(beam.light_energy) * 1.45


static func _solid(body: StaticBody3D, proxy: MeshInstance3D) -> void:
	var surface := ConcavePolygonShape3D.new()
	var faces := proxy.mesh.get_faces()
	var keep := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		var center := (faces[i] + faces[i + 1] + faces[i + 2]) / 3.
		if absf(center.x) < 1.04 and center.z > 3.01 and center.y < .86:
			continue
		keep.append(faces[i])
		keep.append(faces[i + 1])
		keep.append(faces[i + 2])
	surface.set_faces(keep)
	surface.backface_collision = true
	var wall := CollisionShape3D.new()
	wall.name = "CapeLight"
	wall.shape = surface
	wall.transform = proxy.transform
	body.add_child(wall)

	# Continuous ramp over the five stone treads, then a flat doorstep.
	var points := PackedVector3Array()
	for x in [-1.05, 1.05]:
		points.append(Vector3(x, .72, 2.94))
		points.append(Vector3(x, .72, 3.72))
		points.append(Vector3(x, -.16, 5.45))
		points.append(Vector3(x, -.28, 5.45))
		points.append(Vector3(x, -.28, 2.94))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var porch := CollisionShape3D.new()
	porch.name = "CapeSteps"
	porch.shape = hull
	porch.transform = proxy.transform
	body.add_child(porch)
