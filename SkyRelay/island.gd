extends Node3D

const SEA_LEVEL := -3.0
const RUNWAY_X := -41.0
const RUNWAY_END := 77.0
var town: Node3D
var coast: Node3D
var harbor: Node3D
var alpine: Node3D
var harvest: Node3D
var farm_data: Dictionary
var sails: MeshInstance3D
var cathedral: MeshInstance3D
var abbey_pose: Transform3D
var ocean: MeshInstance3D
var scenery := StaticBody3D.new()
var detail := preload("res://scenery_detail.gd").new()
var grove := preload("res://grove.gd").new()
var lodge := preload("res://pine_lodge.gd").new()
var grotto := preload("res://grotto.gd").new()


func _ready() -> void:
	name = "Island"
	town = load_art("res://assets/lanes.glb")
	coast = load_art("res://assets/gale_island.glb")
	alpine = load_art("res://assets/alpine.glb")
	for chunk in ["IslandTerrain","Understory_02_01","Outcrop_02_01","Evergreen_02_01"]:
		coast.get_node(chunk).mesh = alpine.get_node(chunk).mesh
		alpine.get_node(chunk).free()
	var valley := load_art("res://assets/valley.glb")
	cathedral = valley.get_node("DawnCathedral")
	for chunk in ["TimberAndTowers","Details","IslandWindows","GardenColor"]:
		coast.get_node(chunk).mesh = valley.get_node(chunk).mesh
		valley.get_node(chunk).free()
	scenery.name = "IslandCollision"
	add_child(scenery)
	preload("res://beacon.gd").install(self)
	_harbor()
	_airfield_paving()
	preload("res://summit.gd").install(self)
	preload("res://airpark.gd").install(self)
	add_child(grove)
	grove.plant(self)
	add_child(lodge)
	lodge.setup(self)
	for item in town.get_children():
		if item.name.begins_with("Lane border flowers") and Rect2(-20.1,11.6,1.9,1.25).has_point(Vector2(item.position.x,item.position.z)):
			# Keep the apron border with the relocated letter garland.
			item.position.z += 1.6
		if item.name.begins_with("Willow | pool shade"):
			item.queue_free()
			continue
		if item.name.begins_with("Runway"):
			item.hide()
		if item is MeshInstance3D:
			_set_draw_distance(item)
	for item in coast.get_children():
		if item.name.begins_with("Maple_"):
			item.queue_free()
			continue
		if item is MeshInstance3D and str(item.name).begins_with("Understory"):
			item.visibility_range_end=145
			item.visibility_range_end_margin=16
			item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		if item is MeshInstance3D and str(item.name).begins_with("Outcrop"):
			var rock:=ShaderMaterial.new()
			rock.shader=preload("res://shaders/slate.gdshader")
			item.material_override=rock
		if not item is MeshInstance3D or item.name in ["MountainRiver", "BrightFalls", "IslandWindows", "Footpaths", "GardenColor", "Runway"]:
			continue
		var collider := CollisionShape3D.new()
		collider.name = item.name
		collider.shape = item.mesh.create_trimesh_shape()
		collider.shape.backface_collision = true
		collider.transform = item.transform
		scenery.add_child(collider)
	add_child(detail)
	detail.prepare(self)
	detail.refit_valley(valley)
	_alpine_banks()
	_valley_walls()
	_harvest()
	var sea := PlaneMesh.new()
	sea.size = Vector2(2500, 2500)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("#388f9f")
	water.roughness = 0.38
	sea.material = water
	ocean = MeshInstance3D.new()
	ocean.name = "Sea"
	ocean.mesh = sea
	ocean.position.y = SEA_LEVEL
	add_child(ocean)
	var lake_bench := town.find_child("Slatted bench*", true, false) as MeshInstance3D
	if lake_bench:
		var seat := lake_bench.duplicate() as MeshInstance3D
		add_child(seat)
		seat.position = Vector3(21.8, -0.018, 16.2)
		seat.rotation.y = PI
		seat.create_trimesh_collision()
	add_child(grotto)
	grotto.setup(self)


func _harvest() -> void:
	harvest = load_art("res://assets/harvest.glb")
	farm_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/harvest.json"))
	sails = harvest.get_node("WindSails")
	var grain := ShaderMaterial.new()
	grain.shader = preload("res://shaders/wheat.gdshader")
	for item:MeshInstance3D in harvest.get_children():
		if item.name.begins_with("WheatPlot"):
			item.material_override = grain
			item.visibility_range_end = 106
			item.visibility_range_end_margin = 8
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif item.name.begins_with("LaneGarden") or item.name=="SummerVerge":
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			item.visibility_range_end = 91
		elif item.name in ["MillHouse","MillRails","HayWagon"]:
			item.create_trimesh_collision()
	for lamp in farm_data.lights:
		var height:float = lamp[3]-lamp[1]
		_obstacle("Lamppost",Vector3(lamp[0],lamp[1]+height*.5,lamp[2]),Vector3(.24,height,.24))


func _process(delta:float) -> void:
	sails.rotate_z(delta*.29)


func _alpine_banks() -> void:
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://shaders/slate.gdshader")
	for mesh: MeshInstance3D in alpine.get_children():
		var label := str(mesh.name)
		if label.begins_with("Sedge") or label in ["LilyCove","ReadingFlowers","PorchGlass"]:
			mesh.visibility_range_end = 67
			mesh.visibility_range_end_margin = 7
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		if label.begins_with("Strata") or label == "Moraine":
			mesh.material_override = stone
		if label.begins_with("Shingle"):
			mesh.visibility_range_end = 130
			mesh.visibility_range_end_margin = 17
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hit := CollisionShape3D.new()
		hit.name = mesh.name
		hit.shape = mesh.mesh.create_trimesh_shape()
		hit.shape.backface_collision = true
		hit.transform = mesh.transform
		scenery.add_child(hit)


func _set_draw_distance(item: MeshInstance3D) -> void:
	var label := str(item.name)
	if label.begins_with("Lane border") or label.begins_with("Lane edge"):
		item.visibility_range_end = 54
		item.visibility_range_end_margin = 6
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif label.begins_with("Slatted bench") or label.begins_with("Wayfinder") or "rail" in label:
		item.visibility_range_end = 86
		item.visibility_range_end_margin = 8
	elif "lantern" in label:
		item.visibility_range_end = 108
		item.visibility_range_end_margin = 10
	elif label.begins_with("Rounded cobbles") or label.begins_with("Joined limestone"):
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static var prepared:Dictionary={}

static func prepare_art(path:String) -> bool:
	if prepared.has(path):return true
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		push_error("Cannot open " + path)
		return false
	var model:=document.generate_scene(state) as Node3D
	if not model:return false
	prepared[path]=model
	return true


static func discard_prepared() -> void:
	for node in prepared.values():node.free()
	prepared.clear()


func load_art(path: String) -> Node3D:
	if not prepare_art(path):return null
	var art:Node3D=prepared[path]
	prepared.erase(path)
	add_child(art)
	for item in art.find_children("*", "MeshInstance3D", true, false):
		if not item.mesh or not item.mesh.get_surface_count():
			continue
		for index in item.mesh.get_surface_count():
			var surface := item.mesh.surface_get_material(index) as StandardMaterial3D
			if surface and surface.albedo_texture:
				surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				surface.roughness = maxf(.78, surface.roughness)
				surface.metallic = 0.0
				surface.metallic_texture = null
				surface.roughness_texture = null
				surface.normal_enabled = false
		if item.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR:
			var paint := StandardMaterial3D.new()
			paint.vertex_color_use_as_albedo = true
			paint.vertex_color_is_srgb = false
			paint.cull_mode = BaseMaterial3D.CULL_DISABLED
			paint.roughness = 0.93
			if item.name.begins_with("Rounded cobbles"):
				paint.albedo_color = Color(1.14, 1.23, 1.36)
			elif item.name.begins_with("Resident"):
				paint.albedo_color = Color(1.25, 1.20, 1.18)
			item.material_override = paint
	return art


static func stream_x(z: float) -> float:
	var channel := 50.0 + 9.0 * sin((z + 40.0) / 19.0) + 4.0 * cos(z / 9.0)
	return lerpf(channel, 46 + 4 * cos((z - 100.0) / 16.0), smoothstep(51, 80, z))


static func water_at(point: Vector3) -> float:
	var here := Vector2(point.x, point.z)
	if ((here - Vector2(20, 5)) / Vector2(9.3, 9.7)).length_squared() < 1.0:
		return 0.17
	var z := point.z
	if z > -99 and z < 156:
		if absf(point.x - stream_x(z)) < 2.7:
			return 0.34 + clampf((-z - 23.0) * 0.039, 0, 3.75) - smoothstep(-12, 54, z) * .48 - smoothstep(60, 144, z) * 2.92
	return SEA_LEVEL

func _obstacle(label:String,at:Vector3,dims:Vector3,slope:=0.0) -> void:
	var solid:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=dims
	solid.name=label
	solid.shape=shape
	solid.position=at
	solid.rotation.z=slope
	scenery.add_child(solid)


func _valley_walls() -> void:
	# Keep the porch accessible. The spire narrows in three stages above the nave.
	_obstacle("ValleyBooks",Vector3(4.72,2.73,42.05),Vector3(5.22,3.62,3.68))
	_obstacle("BooksRoof",Vector3(4.72,5.35,41.32),Vector3(5.72,2.52,4.33))
	_obstacle("WindowDisplay",Vector3(3.32,1.84,39.48),Vector3(1.20,1.66,.86))
	_obstacle("BookPlinth",Vector3(4.45,.91,41.42),Vector3(5.87,.2,4.86))
	var plan:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/abbey.json"))
	var site:Array=plan.base
	abbey_pose=Transform3D(Basis(Vector3.UP,plan.rotation),Vector3(site[0],site[1],site[2]))
	for part in plan.solids:
		_obstacle(part[0],abbey_pose*Vector3(part[1],part[2],part[3]),Vector3(part[4],part[5],part[6]))
		scenery.get_node(part[0]).basis=abbey_pose.basis


func _airfield_paving() -> void:
	# Deck elevations come from the Blender meshes. Raised paint is purely visual.
	_obstacle("Runway", Vector3(RUNWAY_X,.004,0), Vector3(13,.074,2*RUNWAY_END))
	_obstacle("Taxiway", Vector3(-28.3,.007,8), Vector3(12.4,.052,8))
	for z in [18.0, 28.0, 38.0]:
		_obstacle("WestApron", Vector3(-50.5,.010,z), Vector3(6.9,.052,8.6))
	var apron := town.get_node("Aircraft apron") as MeshInstance3D
	var disk := CollisionShape3D.new()
	disk.name = "ParkingPad"
	var shape := CylinderShape3D.new()
	var box := apron.transform * apron.get_aabb()
	shape.radius = minf(box.size.x,box.size.z) * .5
	shape.height = box.size.y
	disk.shape = shape
	disk.position = box.get_center()
	scenery.add_child(disk)


func _harbor() -> void:
	harbor=load_art("res://assets/harbor.glb")
	# One inclined walking surface per ramp keeps feet clear of the board gaps.
	var ramps:=load_art("res://assets/dockwalk.glb")
	for label in ["FishersLanding","CustomsLanding"]:
		var boards:MeshInstance3D=ramps.get_node(label)
		var landing:=CollisionShape3D.new()
		landing.name=label
		landing.shape=boards.mesh.create_convex_shape(true,false)
		landing.transform=ramps.transform*boards.transform
		scenery.add_child(landing)
	for label in ["Cafe","Tavern"]:
		var item:MeshInstance3D=harbor.get_node(label)
		item.visibility_range_end=287
		item.visibility_range_end_margin=19
	var street=JSON.parse_string(FileAccess.get_file_as_string("res://assets/street.json"))
	for i in street.size():
		var v=street[i]
		_obstacle("Street%d"%i,Vector3(v[0],v[1],v[2]),Vector3(v[3],v[4],v[5]))
	# Keep the door recesses open and walk a graded ramp over the tavern steps.
	_obstacle("CoffeeHouse",Vector3(12.51,3.31,26.34),Vector3(7.84,6.31,6.18))
	_obstacle("CoffeeGable",Vector3(12.67,7.18,26.38),Vector3(5.55,2.09,5.07))
	_obstacle("CoffeeDeck",Vector3(11.73,.82,30.94),Vector3(4.55,1.01,2.14))
	_obstacle("Chalkboard",Vector3(16.43,1.13,31.23),Vector3(.93,1.57,1.19))
	_obstacle("OrangeTree",Vector3(7.51,2.62,28.4),Vector3(.56,4.8,.42))
	_obstacle("TavernMain",Vector3(83.51,4.09,106.62),Vector3(9.06,6.83,9.74))
	_obstacle("TavernGable",Vector3(83.12,8.56,106.74),Vector3(8.33,3.08,4.28))
	_obstacle("TavernSteeple",Vector3(82.83,11.1,107.33),Vector3(1.7,3.69,1.65))
	_obstacle("Hearth",Vector3(78.16,2.14,103.9),Vector3(1.81,2.68,3.73))
	_obstacle("MenuBoard",Vector3(78.2,1.87,110.42),Vector3(1.76,1.84,1.49))
	_obstacle("TavernStair",Vector3(77.69,1.147,107.57),Vector3(2.21,.182,2.95),.269)
