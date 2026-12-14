extends Node3D

const DAY_SECONDS := 900.0
var hour := 9.65
var storm := 0.0
var dynamic := true
var rain := 0.0
var fog := 0.0
var breeze := 0.0
var sunbreak := 0.0
var showers := MultiMeshInstance3D.new()
var drops := ShaderMaterial.new()
var rescue_light := -1
var elapsed := 0.0
var cycle := true
var daylight := 1.0
var sky_mat := ShaderMaterial.new()
var water_materials: Array[ShaderMaterial] = []
var soundings: ImageTexture
var lanterns: Array[OmniLight3D] = []
var fog_cards: Array[ShaderMaterial] = []
var weather := Environment.new()
var sun: DirectionalLight3D
var windows: StandardMaterial3D
var street_light: StandardMaterial3D
var lane_glass:StandardMaterial3D
var lodge:Node3D
var grotto:Node3D
var porch_light: StandardMaterial3D
var stonework:=ShaderMaterial.new()
var beacon := SpotLight3D.new()
var occlusion: MultiMeshInstance3D


func setup(island: Node3D, sunlight: DirectionalLight3D) -> void:
	name = "TimeOfDay"
	sun = sunlight
	lodge=island.lodge
	grotto=island.grotto
	lodge.lighting(self)
	_rain_field()
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = .045
	sun.shadow_normal_bias = 1.6
	sun.light_angular_distance = .68
	var sky := Sky.new()
	sky_mat.shader = preload("res://shaders/sky.gdshader")
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	weather.sky = sky
	weather.background_mode = Environment.BG_SKY
	weather.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	weather.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	weather.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	weather.tonemap_exposure = .60
	weather.tonemap_white = 3.0
	weather.fog_enabled = true
	weather.fog_density = .00265
	weather.fog_sky_affect = .05
	var world := WorldEnvironment.new()
	world.environment = weather
	add_child(world)
	var sea := island.ocean.mesh as PlaneMesh
	sea.size = Vector2(2400, 2400)
	sea.subdivide_width = 244
	sea.subdivide_depth = 244
	soundings = _texture("soundings")
	_water(island.ocean, 0)
	_water(island.coast.get_node("MountainRiver"), 1)
	_water(island.coast.get_node("BrightFalls"), 2)
	var lake := MeshInstance3D.new()
	lake.mesh = CylinderMesh.new()
	lake.mesh.top_radius = 1
	lake.mesh.bottom_radius = 1
	lake.mesh.height = .014
	lake.position = Vector3(20, .195, 5)
	lake.scale = Vector3(6.62, 1, 6.74)
	add_child(lake)
	_water(lake, 3)
	_water(island.alpine.get_node("Moonmirror"), 4)
	water_materials.back().set_shader_parameter("abbey_inverse",island.abbey_pose.affine_inverse())
	water_materials.back().set_shader_parameter("abbey_glint",_texture("abbey_glint"))
	stonework.shader=preload("res://shaders/abbey.gdshader")
	stonework.set_shader_parameter("door",island.abbey_pose.origin)
	island.cathedral.material_override=stonework
	porch_light=island.alpine.get_node("PorchGlass").material_override
	porch_light.emission_enabled=true
	porch_light.emission=Color("#ffbd61")
	for side in [-2.94,2.94]:
		_light(island.abbey_pose*Vector3(side,2.05,1.36),6.4)
	_light(Vector3(-53.2,32.9,-134.78),4.1)
	_light(Vector3(-60.73,33.35,-138.25),4.1)
	island.coast.get_node("Footpaths").hide()
	var trails := _texture("alpine_trails")
	var farm := _texture("harvest_paths")
	var limestone := _texture("limestone")
	for meadow in [island.town.find_child("Meadow*", true, false), island.coast.get_node("IslandTerrain")]:
		var ground := ShaderMaterial.new()
		ground.shader = preload("res://shaders/meadow.gdshader")
		ground.set_shader_parameter("trails", trails)
		ground.set_shader_parameter("farm",farm)
		ground.set_shader_parameter("limestone", limestone)
		ground.set_shader_parameter("village", meadow.get_parent() == island.town)
		meadow.material_override = ground
	lane_glass=island.harvest.get_node("LaneGlass").material_override
	lane_glass.emission_enabled=true
	lane_glass.emission=Color("#ffcf76")
	island.harvest.get_node("MillGlass").material_override=lane_glass
	for lamp in island.farm_data.lights:
		var style:=int(lamp[4])
		_light(Vector3(lamp[0]+(.68 if style==1 else 0.),lamp[3],lamp[2]),[8.6,7.7,5.7][style])
		lanterns.back().light_color=[Color("#ffc179"),Color("#ffab54"),Color("#ffdda0")][style]
	_light(Vector3(13,3.5,66.9),6.8)
	_light(Vector3(4.9,3.04,39.4),4.9)
	_light(Vector3(0,3,0),7.5)
	street_light=island.harbor.get_node("StreetGlow").material_override
	street_light.emission_enabled=true
	street_light.emission=Color("#ffcf82")
	for p in [Vector3(11.85,3,33.76),Vector3(17.35,3,33.48),Vector3(76.91,3.72,105.28),Vector3(76.06,3.72,109.47)]:
		_light(p,6.5)
	windows = island.coast.get_node("IslandWindows").material_override
	windows.emission_enabled = true
	windows.emission = Color("#ffc676")
	for prop in island.town.get_children():
		if prop.name.begins_with("Market lantern") or prop.name.begins_with("Wayside lantern"):
			_light(prop.position + Vector3.UP * 2.07, 6.45)
	for point in [Vector3(-3,2,-6.1), Vector3(-9,2,10), Vector3(9,2,2.7), Vector3(11.6,3.6,-9.5), Vector3(15,3,5), Vector3(-24,3,2), Vector3(65,3,117)]:
		_light(point, 7.0)
	add_child(beacon)
	beacon.position = Vector3(115, 28.78, 88)
	beacon.spot_range = 110
	beacon.spot_angle = 13
	beacon.light_color = Color("#fff1bf")
	_contact_shadows(island)
	for p in [Vector3(-87,28,-125),Vector3(47,36,-138),Vector3(-23,41,-135),Vector3(113,28,-85),Vector3(8,34,-126)]:
		_mist(p, Vector2(68,10), false)
	for p in [Vector3(49,4,-98),Vector3(50.4,4.6,-98.9),Vector3(52,5.2,-100)]:
		_mist(p, Vector2(7.2,4.6), true)
	for x in [-47.12,-34.88]:
		for z in [-72,-24,24,72]:
			_light(Vector3(x,.52,z),4.3)
	advance(0)


func _mist(point: Vector3, dimensions: Vector2, spray: bool) -> void:
	var panel := QuadMesh.new()
	panel.size = dimensions
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://shaders/mist.gdshader")
	mist.set_shader_parameter("spray", spray)
	mist.set_shader_parameter("seed", fog_cards.size() * 21.327)
	fog_cards.append(mist)
	panel.material = mist
	var instance := MeshInstance3D.new()
	instance.mesh = panel
	instance.position = point
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.extra_cull_margin = dimensions.x * .5
	add_child(instance)


func _texture(asset: String) -> ImageTexture:
	var pixels := Image.load_from_file("res://assets/" + asset + ".png")
	pixels.generate_mipmaps()
	return ImageTexture.create_from_image(pixels)


func _water(surface: MeshInstance3D, kind: int) -> void:
	var paint := ShaderMaterial.new()
	if kind==4:
		paint.shader = preload("res://shaders/frost.gdshader")
	else:
		paint.shader = preload("res://shaders/water.gdshader")
		paint.set_shader_parameter("kind", kind)
		paint.set_shader_parameter("soundings", soundings)
	surface.material_override = paint
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water_materials.append(paint)


func _light(point: Vector3, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = point
	light.light_color = Color("#ffae5b")
	light.omni_range = radius
	light.omni_attenuation = 1.16
	light.distance_fade_enabled = true
	light.distance_fade_begin = 40
	light.distance_fade_length = 28
	add_child(light)
	lanterns.append(light)


func _contact_shadows(island: Node3D) -> void:
	var points := []
	for tree in island.grove.patches:
		if tree[6]:
			points.append(Vector4(tree[1], -.012, tree[3], 2.15*tree[4]))
	for obj in island.town.get_children():
		var radius := 0.0
		if obj.name.begins_with("Lane border"):
			radius = .62 * obj.scale.x
		elif obj.name.begins_with("Wayside lantern"):
			radius = .55
		if radius > 0:
			points.append(Vector4(obj.position.x, maxf(-.012, obj.position.y + .012), obj.position.z, radius))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/contact.gdshader")
	var quad := PlaneMesh.new()
	quad.size = Vector2(2, 2)
	quad.material = mat
	occlusion = MultiMeshInstance3D.new()
	occlusion.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = quad
	multi.instance_count = points.size()
	for i in points.size():
		var p: Vector4 = points[i]
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(p.w, 1, p.w)), Vector3(p.x,p.y,p.z)))
	occlusion.multimesh = multi
	add_child(occlusion)


func _rain_field() -> void:
	drops.shader=preload("res://shaders/showers.gdshader")
	var field:=MultiMesh.new()
	field.transform_format=MultiMesh.TRANSFORM_3D
	field.use_custom_data=true
	field.mesh=QuadMesh.new()
	field.mesh.material=drops
	field.instance_count=740
	var rng:=RandomNumberGenerator.new()
	rng.seed=8845
	for j in field.instance_count:
		field.set_instance_transform(j,Transform3D(Basis.IDENTITY,Vector3(rng.randf_range(-10,10),0,rng.randf_range(-10,10))))
		field.set_instance_custom_data(j,Color(rng.randf(),0,0,0))
	showers.multimesh=field
	showers.custom_aabb=AABB(Vector3(-13,-9,-12),Vector3(26,18,24))
	showers.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(showers)
	showers.hide()


# Match the long waves in water.gdshader.
func swell(point:Vector3) -> float:
	var p:=Vector2(point.x,point.z)
	var k:=smoothstep(170.,250.,p.length())
	return (.048+k*(.216+.157*storm))*(.62*sin(.119*p.x+.166*p.y-elapsed*1.31)+.27*sin(.234*p.x-.093*p.y+elapsed*1.62)+.11*sin(.316*p.y+.044*p.x-elapsed*1.87))


func wake_at(pose:Transform3D,speed:float) -> void:
	var back:=pose.basis.z*signf(speed)
	water_materials[0].set_shader_parameter("wake",Vector4(pose.origin.x,pose.origin.z,back.x,back.z))
	water_materials[0].set_shader_parameter("thrust",clampf(absf(speed)/9.,0.,1.))


func forecast() -> String:
	if storm>.35:return "风暴"
	if rain>.15:return "阵雨"
	if fog>.25:return "晨雾"
	if sunbreak>.24:return "雨后"
	return "晴" if daylight>.36 else "晴夜"


func _conditions() -> void:
	fog=(1.-smoothstep(.31,1.52,absf(hour-6.23))) if dynamic else 0.
	var shower:=smoothstep(12.68,13.19,hour)*(1.-smoothstep(13.78,14.33,hour))
	rain=maxf(storm,shower if dynamic else 0.)
	sunbreak=(smoothstep(14.,14.38,hour)*(1.-smoothstep(14.63,15.34,hour))*(1.-storm)) if dynamic else 0.
	breeze=(.39+.72*rain)*(.71+.22*sin(elapsed*.7)+.16*cos(elapsed*.17))*(1.-storm) if dynamic else 0.
	var eye:=get_viewport().get_camera_3d()
	showers.visible=rain>.015 and eye!=null and eye.global_position.y<260 and not grotto.sheltered(eye.global_position)
	if showers.visible:
		showers.global_position=eye.global_position
		drops.set_shader_parameter("seconds",elapsed)
		drops.set_shader_parameter("strength",rain)
		drops.set_shader_parameter("daylight",daylight)


func advance(delta: float) -> void:
	elapsed += delta
	if cycle:
		hour = fposmod(hour + delta * 24.0 / DAY_SECONDS, 24.0)
	var a := (hour - 6) * TAU / 24
	var altitude := sin(a)
	daylight = smoothstep(-.17, .28, altitude)
	_conditions()
	var cloud_cover:=maxf(storm,rain*.67)
	var dusk := 1.0 - smoothstep(.015, .48, absf(altitude))
	var vector := Vector3(cos(a), altitude, -.42).normalized()
	sun.look_at(sun.global_position - (vector if altitude >= 0 else -vector), Vector3.UP)
	sun.light_energy = lerpf(.195, .63, daylight) * (1.0 - dusk * .38)
	sun.light_color = Color("#a6cafa").lerp(Color("#fff0d3"), daylight).lerp(Color("#ffac6b"), dusk)
	var horizon := Color("#273c5e").lerp(Color("#c7e5ee"), daylight).lerp(Color("#ffb389"), dusk)
	horizon=horizon.lerp(Color("#6c849a"),cloud_cover*.83).lerp(Color("#f7dca5"),.42*sunbreak)
	sun.light_energy*=1.0-cloud_cover*.48+sunbreak*.16
	weather.fog_density=.00265+.0034*cloud_cover+.0067*fog
	sky_mat.set_shader_parameter("storm",cloud_cover)
	sky_mat.set_shader_parameter("sun_vector", vector)
	sky_mat.set_shader_parameter("zenith", Color("#0e193c").lerp(Color("#347fc5"), daylight))
	sky_mat.set_shader_parameter("horizon", horizon)
	sky_mat.set_shader_parameter("clouds", Color("#405579").lerp(Color("#fff9ea"), daylight).lerp(Color("#ffd4a1"), dusk))
	sky_mat.set_shader_parameter("daylight", daylight)
	sky_mat.set_shader_parameter("clock_seconds", elapsed)
	weather.ambient_light_color = Color("#92b3e3").lerp(Color("#fff3df"), daylight)
	weather.ambient_light_energy = lerpf(.46, .39, daylight)
	weather.fog_light_color = horizon
	weather.fog_light_energy = lerpf(.46, .87, daylight)
	for mist in fog_cards:
		mist.set_shader_parameter("clock_seconds", elapsed)
		mist.set_shader_parameter("daylight", daylight)
	for paint in water_materials:
		paint.set_shader_parameter("rain",rain)
		paint.set_shader_parameter("horizon", horizon)
		paint.set_shader_parameter("sun_vector", vector)
		paint.set_shader_parameter("clock_seconds", elapsed)
		paint.set_shader_parameter("daylight", daylight)
		paint.set_shader_parameter("storm", cloud_cover)
	street_light.emission_energy_multiplier=.24+(1-daylight)*2.9
	porch_light.emission_energy_multiplier=.42+(1-daylight)*3.1
	stonework.set_shader_parameter("daylight",daylight)
	windows.emission_energy_multiplier = .1 + (1-daylight) * 2.38
	var night:=smoothstep(18.72,19.38,hour) if hour>=12 else 1.-smoothstep(5.8,6.66,hour)
	lane_glass.emission_energy_multiplier=.08+night*3.45
	lodge.illuminate(night)
	grotto.illuminate(night)
	for light in lanterns:
		light.visible = night>.006
		light.light_energy = night*3.15
	beacon.rotation = Vector3(-.125, elapsed*.46, 0)
	var watch:=smoothstep(21.87,22.13,hour) if hour>=12 else 1.-smoothstep(5.45,6.22,hour)
	beacon.light_energy = (2.5*night+9.5*watch) * (1.0-storm)
	if rescue_light>=0:
		beacon.light_color=Color("#ffbf68") if rescue_light==0 else Color("#5bffe5")
		beacon.light_energy+=19.0 if rescue_light==0 else (27.0 if fposmod(elapsed,2.5)<1.38 else 3.0)
	# A zero-energy spot still selects lit shader variants on the compatibility renderer.
	beacon.visible=beacon.light_energy>0.


func time_label() -> String:
	return "%02d:%02d" % [int(hour), int(hour*60) % 60]
