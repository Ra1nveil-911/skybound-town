extends Node3D

var game
var table
var bakery:=OmniLight3D.new()
var tavern:=OmniLight3D.new()
var tools:Array[Node3D]=[]
var smoke:Array[MeshInstance3D]=[]
var props:Node3D
var water:MultiMeshInstance3D
var tavern_open:=false
var oven_on:=false
var timer:=0.


func setup(owner_game) -> void:
	game=owner_game
	name="TownHours"
	table=game.residents.schedule
	props=game.island.load_art("res://assets/errands.glb")
	props.reparent(self,false)
	for obj in props.get_children():obj.hide()
	for item in [["WateringCan",2,Vector3(.212,.886,.322)],["FishPole",4,Vector3(-.19,.976,.246)],["Parcel",0,Vector3(0,.713,.43)]]:
		var part:=props.get_node(item[0]) as Node3D
		part.reparent(game.residents.actors[item[1]],false)
		part.position=item[2]
		tools.append(part)
	tools[1].scale.z=1.94
	for i in 5:
		var plate:=props.get_node("Picnic").duplicate() as Node3D
		game.residents.actors[i].add_child(plate)
		plate.position=Vector3(.05,1.02,.278)
		tools.append(plate)
	for lamp in [bakery,tavern]:
		add_child(lamp)
		lamp.light_color=Color("#ffad4f")
		lamp.omni_range=6.3
		lamp.omni_attenuation=1.29
		lamp.distance_fade_enabled=true
		lamp.distance_fade_begin=45.
		lamp.distance_fade_length=20.
	bakery.position=Vector3(-8.88,2.04,10.21)
	tavern.position=Vector3(77.35,2.78,107.67)
	var puff:=SphereMesh.new()
	puff.radial_segments=9
	puff.rings=5
	var ash:=StandardMaterial3D.new()
	ash.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ash.albedo_color=Color(.9,.85,.76,.22)
	ash.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material=ash
	for i in 9:
		var piece:=MeshInstance3D.new()
		piece.mesh=puff
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
		smoke.append(piece)
	var bead:=SphereMesh.new()
	bead.radius=.012
	bead.height=.038
	bead.radial_segments=6
	bead.rings=3
	var pearl:=StandardMaterial3D.new()
	pearl.albedo_color=Color("#a6e7ed")
	bead.material=pearl
	water=MultiMeshInstance3D.new()
	water.multimesh=MultiMesh.new()
	water.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	water.multimesh.mesh=bead
	water.multimesh.instance_count=24
	game.residents.actors[2].add_child(water)
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	step(0.)


func working(i:int) -> bool:
	return table.routes[i].is_empty() and game.speaker!=i


func step(delta:float) -> void:
	timer+=delta
	var h:float=game.weather.hour
	oven_on=h>=6. and h<10.65
	tavern_open=h>=19. or h<1.
	bakery.visible=oven_on
	bakery.light_energy=3.+.17*sin(timer*3.17)
	tavern.visible=tavern_open
	tavern.light_energy=3.86+.082*sin(timer*1.48)
	for i in smoke.size():
		var puff:=smoke[i]
		puff.visible=oven_on
		if oven_on:
			var t:=fposmod(timer*.226+i/9.,1.)
			puff.position=Vector3(-6.15+t*t*1.77+sin(9.*t+timer)*.111,7.34+3.07*t,8.08+.16*sin(13.*t))
			puff.scale=Vector3.ONE*(.24+.87*t)*(1.-smoothstep(.77,.999,t))
	tools[0].visible=working(2) and table.duty[2]=="浇花"
	tools[0].rotation.x=.91+sin(timer*1.87)*.13
	water.visible=tools[0].visible
	if water.visible:
		var spout:=tools[0].transform*Vector3(0,.122,.443)
		for i in 24:
			var t:=fposmod(timer*1.76+i/24.,1.)
			var loc:=spout+Vector3(.044*sin(i*3.27)*t,-.78*t*t,.245*t+.068*cos(i*3.41)*t)
			water.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,loc))
	tools[1].visible=working(4) and table.duty[4]=="钓鱼"
	tools[1].rotation.x=-.023+.006*sin(timer*1.244)
	tools[2].visible=working(0) and table.duty[0]=="码头卸货"
	tools[2].position.y=.647+.102*sin(timer*1.96)
	for i in 5:
		tools[3+i].visible=working(i) and table.duty[i].ends_with("午餐")
