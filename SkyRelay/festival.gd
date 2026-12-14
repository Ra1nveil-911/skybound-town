extends Node3D

const LENGTH := 60.
const SHOTS := [
	[0.,Vector3(-18,6,43),Vector3(-11,9,39),Vector3(-1,20,-6),58.],
	[9.,Vector3(164,15,146),Vector3(152,12,148),Vector3(107,30,87),57.],
	[17.,Vector3(-44,41,-84),Vector3(-27,40,-79),Vector3(-46,55,-143),61.],
	[25.,Vector3(91,38,-72),Vector3(109,41,-80),Vector3(69,55,-139),61.],
	[33.,Vector3(47,9,63),Vector3(54,7,54),Vector3(15,22,0),60.],
	[41.,Vector3(-148,9,237),Vector3(-131,11,242),Vector3(-130,19,177),56.],
	[48.,Vector3(-165,122,266),Vector3(-146,107,238),Vector3(2,21,0),52.],
	[55.,Vector3(-30,8,47),Vector3(-23,7,39),Vector3(-19,18,3),65.]
]
var game
var camera:Camera3D
var active:=false
var time:=0.
var shot:=-1
var prior_fov:=0.
var music:=AudioStreamPlayer.new()
const COLORS:=[["ff8716","ff1554"],["0ee8db","f89f21"],["168bff","ff44f7"],["ffc234","ff4506"],["ff1653","465fff"],["7e35ff","00fad4"]]
const DISTRICTS:=[
	Vector3(0,27,-7),Vector3(112,41,83),Vector3(-47,65,-146),Vector3(68,61,-143),
	Vector3(29,29,4),Vector3(-130,26,184),Vector3(-22,27,2),Vector3(67,24,145),
	Vector3(-103,41,-53),Vector3(11,28,69)]
var sparks:MultiMesh
var surfaces:Array[MultiMeshInstance3D]=[]
var score:Array=[]
var lights:Array[OmniLight3D]=[]
var previous_clock:=0.
var previous_fog:=0.
var prior_stamps:=true
var previous_energy:=0.

func _build() -> void:
	if sparks:return
	var random:=RandomNumberGenerator.new()
	random.seed=120724
	# A single shared batch per active bloom, no particle nodes or physics.
	sparks=MultiMesh.new()
	sparks.transform_format=MultiMesh.TRANSFORM_3D
	sparks.use_custom_data=true
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	sparks.mesh=quad
	sparks.instance_count=127*9+9
	sparks.custom_aabb=AABB(Vector3(-31,-56,-31),Vector3(62,96,62))
	for i in 128:
		var u:=random.randf()
		var v:=random.randf()
		for j in 9:
			var n:float=(i+.5)/127. if i<127 else (-2. if j==8 else -1.)
			sparks.set_instance_transform(i*9+j,Transform3D.IDENTITY)
			sparks.set_instance_custom_data(i*9+j,Color(n,u,v,j/8.))
	var shader:=Shader.new()
	shader.code=FileAccess.get_file_as_string("res://shaders/festival.gdshader")
	for i in 44:
		var node:=MultiMeshInstance3D.new()
		node.multimesh=sparks
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat:=ShaderMaterial.new()
		mat.shader=shader
		node.material_override=mat
		node.hide()
		add_child(node)
		surfaces.append(node)
	for i in 2:
		var light:=OmniLight3D.new()
		light.omni_range=57.
		light.omni_attenuation=.73
		light.light_energy=0.
		lights.append(light)
		add_child(light)
	# Smaller, distant replies continue on the far side of the island.
	for k in DISTRICTS.size():
		var base:Vector3=DISTRICTS[k]
		for n in 15:
			var t:=n*4.+k*.43-.32
			if t>57.5:continue
			score.append([t,base+Vector3(random.randf_range(-13,13),random.randf_range(-1,6),random.randf_range(-9,9)),random.randf_range(6.7,10.4),(n+k)%6,(n+k)%4,2.25,1.])
	for i in SHOTS.size():
		var row:Array=SHOTS[i]
		var span:float=(SHOTS[i+1][0] if i+1<SHOTS.size() else LENGTH)-row[0]
		var base:Vector3=DISTRICTS[[0,1,2,3,4,5,0,6][i]]
		var side:Vector3=(row[3]-row[1]).cross(Vector3.UP).normalized()
		for k in ceili(span/.78):
			var t:float=row[0]-.25+k*.78
			if t>58.36:continue
			var count:=2 if (k%4==1 or i>=6) else 1
			for j in count:
				var ratio:=float(k%3)-1.
				if count==2:ratio=1. if j==0 else -1.
				var offset:=side*(ratio*(12.+random.randf_range(0.,8.)))+Vector3.UP*(2.+random.randf_range(-3.,5.))
				var p:=base+offset
				if i==6:p=DISTRICTS[(k*2+j)%10]+Vector3.UP*random.randf_range(8.,18.)
				var rad:=random.randf_range(9.,14.2) if i!=6 else 21.
				if i==7:rad*=.77
				score.append([t+.15*j,p,rad,(i+j+k)%6,[0,1,0,2,3,0,2][(k+i)%7],minf(3.2,60.-t-.15*j),1.32 if i==6 else 1.])
	score.sort_custom(func(a,b):return a[0]<b[0])
	for event in score:event.append(-1)
	music.stream=AudioStreamWAV.load_from_file("res://assets/audio/firelight.wav")

func _paint(t:float) -> void:
	var bright:=0.
	var lamp:=0
	for event in score:
		var age:float=t-event[0]
		if age< -1.2 or age>=event[5] or t>=LENGTH:
			if event[7]>=0:
				surfaces[event[7]].hide()
				event[7]=-1
			continue
		var center:Vector3=event[1]
		if event[0]>54.65 and game.lantern.ledger.previous==1 and center.distance_to(DISTRICTS[6])<28.:center+=Vector3(19,0,-8)
		if event[7]<0:
			for j in surfaces.size():
				if surfaces[j].visible:continue
				var node:=surfaces[j]
				node.position=center
				var mat:ShaderMaterial=node.material_override
				mat.set_shader_parameter("radius",float(event[2]))
				mat.set_shader_parameter("warm",Color(COLORS[event[3]][0]))
				mat.set_shader_parameter("cool",Color(COLORS[event[3]][1]))
				mat.set_shader_parameter("motif",int(event[4]))
				mat.set_shader_parameter("calm",.18 if game.plane.reduced_motion else 1.)
				mat.set_shader_parameter("life",float(event[5]))
				mat.set_shader_parameter("size_bias",float(event[6]))
				event[7]=j
				node.show()
				break
		if event[7]>=0:surfaces[event[7]].material_override.set_shader_parameter("moment",age)
		if age>=0 and age<1.2 and camera.position.distance_to(center)<118 and lamp<lights.size():
			var strength:=exp(-age*3.4)
			bright=maxf(bright,strength)
			var light:=lights[lamp]
			light.position=center-Vector3.UP*11.
			light.light_color=Color(COLORS[event[3]][0])
			light.light_energy=strength*(.45 if game.plane.reduced_motion else 3.55)
			lamp+=1
	for i in range(lamp,lights.size()):lights[i].light_energy=0.
	game.weather.sun.light_energy=previous_energy+bright*(.014 if game.plane.reduced_motion else .068)


func setup(owner_game, lens:Camera3D) -> void:
	game=owner_game
	camera=lens
	add_child(music)
	hide()

func start() -> void:
	if active:return
	_build()
	prior_stamps=game.journal.visible
	game.journal.hide()
	prior_fov=camera.fov
	previous_clock=game.weather.elapsed
	previous_fog=game.weather.weather.fog_density
	previous_energy=game.weather.sun.light_energy
	game.weather.weather.fog_density=.00138
	music.volume_db=linear_to_db(maxf(.00001,game.sound.volume*.85))
	if music.stream:music.play()
	active=true
	show()
	seek(0.)

func seek(t:float) -> void:
	if not active:return
	time=clampf(t,0.,LENGTH)
	var idx:=SHOTS.size()-1
	while idx>0 and time<SHOTS[idx][0]:idx-=1
	var row:Array=SHOTS[idx]
	var until:float=SHOTS[idx+1][0] if idx+1<SHOTS.size() else LENGTH
	var slide:=.5 if game.plane.reduced_motion else smoothstep(float(row[0]),until,time)
	var target:Vector3=row[3]
	var eye:Vector3=row[1].lerp(row[2],slide)
	if idx==7 and game.lantern.ledger.previous==1:
		target+=Vector3(19,0,-8)
		eye+=Vector3(18,0,-8)
	camera.fov=row[4]
	camera.position=eye
	camera.look_at(target)
	if idx!=shot:
		shot=idx
		game.island.detail.update_view(eye)
	game.weather.weather.fog_density=.00138
	_paint(time)
	for sea in game.weather.water_materials:sea.set_shader_parameter("clock_seconds",previous_clock+time)
	game.weather.sky_mat.set_shader_parameter("clock_seconds",previous_clock+time)
	if is_instance_valid(game.get_node_or_null("Windrose")):game.get_node("Windrose").advance(0.)

func stop() -> void:
	if not active:return
	active=false
	game.journal.visible=prior_stamps
	music.stop()
	game.weather.weather.fog_density=previous_fog
	game.weather.sun.light_energy=previous_energy
	for event in score:event[7]=-1
	for surface in surfaces:surface.hide()
	for light in lights:light.light_energy=0.
	camera.fov=prior_fov
	shot=-1
	hide()
