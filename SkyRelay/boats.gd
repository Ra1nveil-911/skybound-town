extends Node3D

const DOCK := [Vector3(16.95,.42,9.65),Vector3(69.98,-3,160)]
const BOARD := [Vector3(15.85,1.32,7.58),Vector3(65.74,-2.26,160)]
const NAMES := ["柳叶号","海燕救援艇"]
const YAW := [-PI*.5,PI]
const DECK := [.17,.813]
const LAKE_SIZE := Vector2(6.34,6.48)
const OFFSHORE_LIMIT := 425.
const ISLET_DOCK := Vector3(-130,-3,216.6)
var waiting_at_islet:=false
var selected := -1
var active: bool:
	get:return selected>=0
var game
var art:Node3D
var hulls: Array[Node3D]=[]
var floats: Array[Node3D]=[]
var wake: Array[MeshInstance3D]=[]
var launch_solid:=StaticBody3D.new()
var casting_off:=false
var chase:=Camera3D.new()
var far_view:=false
var elapsed:=0.0
var speed:=0.0
var turn:=0.0
var shift:=0.0
var limit:=false
var mooring: int=-1
var home_art: Array[Node3D]=[]
var wet:=AudioStreamPlayer.new()
var helm: Node3D:
	get:return hulls[maxi(0,selected)]


func setup(owner_game) -> void:
	game=owner_game
	name="Watercraft"
	art=game.island.load_art("res://assets/boatyard.glb")
	for key in ["Drifter","Buoy","CaseFloat","WindArch","Wreath","Launch"]:
		art.get_node(key).hide()
	for i in 2:
		var body:=Node3D.new()
		add_child(body)
		hulls.append(body)
		body.position=DOCK[i]
		body.rotation.y=YAW[i]
		var detail:=Node3D.new()
		floats.append(detail)
		body.add_child(detail)
		var boat:Node3D=game.island.town.get_node("MooredBoat") if i==0 else game.island.harbor.get_node("Lifeboat")
		if i==1:boat.position=DOCK[i]
		boat.reparent(detail,true)
	for prop in game.island.town.find_children("*","MeshInstance3D",true,false):
		if "boarding plank" in prop.name:home_art.append(prop)
		if "footboards" in prop.name:prop.reparent(floats[0],true)
	add_child(chase)
	chase.name="Helm"
	chase.fov=62
	chase.far=650
	add_child(launch_solid)
	_box(launch_solid,Vector3(67.76,-2.289,160),Vector3(2.522,.101,1.17))
	_box(launch_solid,DOCK[1]+Vector3(0,.228,0),Vector3(2.86,1.104,6.23))
	_box(launch_solid,DOCK[1]+Vector3(0,1.54,.12),Vector3(1.97,1.65,2.37))
	var pier:=StaticBody3D.new()
	add_child(pier)
	_box(pier,Vector3(65,-2.398,160),Vector3(3.42,.255,7.2))
	var ramp:=CollisionShape3D.new()
	var ramp_shape:=ConvexPolygonShape3D.new()
	var points:=PackedVector3Array()
	for x in [63.7,66.3]:
		for yz in [Vector2(.409,147.35),Vector2(.409,148.26),Vector2(-2.27,156.42),Vector2(-2.54,156.42),Vector2(.19,147.35)]:
			points.append(Vector3(x,yz.x,yz.y))
	ramp_shape.points=points
	ramp.shape=ramp_shape
	pier.add_child(ramp)
	var slope:=atan2(2.68,8.16)
	for s in [-1,1]:
		_box(pier,Vector3(65+1.23*s,-.453,152.31),Vector3(.11,1.09,8.84),slope)
		for z in [157.43,162.57]:
			_box(pier,Vector3(65+1.576*s,-2.25,z),Vector3(.29,1.16,.29))
	var paint:=StandardMaterial3D.new()
	paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color=Color(.79,1,.98,.69)
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var foam:=SphereMesh.new()
	foam.radius=.178
	foam.height=.106
	foam.radial_segments=7
	foam.rings=3
	foam.material=paint
	for i in 36:
		var spot:=MeshInstance3D.new()
		spot.mesh=foam
		spot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(spot)
		wake.append(spot)
		spot.hide()
	add_child(wet)
	wet.stream=game.sound.loops["brook"].stream
	wet.volume_db=-80
	wet.play()


func _box(parent:StaticBody3D,at:Vector3,dims:Vector3,slope:=0.0) -> void:
	var collider:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=dims
	collider.shape=shape
	collider.position=at
	collider.rotation.x=slope
	parent.add_child(collider)


func _docked(i:int,value:bool) -> void:
	if i==0:
		for key in ["Boat","BoatLanding","Footboards","RaisedGangway"]:
			game.get_node("TownCollision/"+key).set_deferred("disabled",not value)
		for item in home_art:item.visible=value
	else:
		art.get_node("PortPlank").visible=value
		launch_solid.set_deferred("collision_layer",1 if value else 0)


func approach_islet() -> bool:
	return selected==1 and not game.gale.running and not (game.gale.tracking and (game.gale.after or game.gale.step==game.gale.Step.HARBOR)) and not (game.lantern.tracking and game.lantern.step==game.lantern.Step.BUOYS)

func island_stop() -> bool:
	return approach_islet() and helm.position.distance_to(ISLET_DOCK)<4.8 and absf(speed)<.41

func recall() -> void:
	if not waiting_at_islet:return
	waiting_at_islet=false
	hulls[1].position=DOCK[1]
	hulls[1].rotation.y=YAW[1]
	_docked(1,true)

func visit() -> void:
	if not island_stop():return
	waiting_at_islet=true
	game.weather.wake_at(Transform3D.IDENTITY,0.)
	for foam in wake:foam.hide()
	helm.position=ISLET_DOCK
	helm.rotation.y=PI
	floats[1].transform=Transform3D.IDENTITY
	speed=0.
	turn=0.
	shift=0.
	selected=-1
	wet.volume_db=-80
	game.player.body_collision.set_deferred("disabled",false)
	game.player.reset_to(game.windrose.PIER+Vector3.UP*.08,0.)
	game.player._update_view()
	game.player.active=true
	game._note("南岸已系缆  ·  回到木坡可以再登船")

func scan(p:Vector3) -> int:
	mooring=-1
	if active or game.flying or game.rooms.inside>=0 or game.player.swimming:return -1
	if waiting_at_islet and p.distance_to(game.windrose.PIER)<2.8:
		mooring=1
		return mooring
	for i in 2:
		if p.distance_to(BOARD[i]) < (2.4 if i==0 else 2.22) or p.distance_to(DOCK[i]) < 2.29:
			mooring=i
	return mooring


func board() -> void:
	if active or scan(game.player.position)<0:return
	var remote:bool=waiting_at_islet and game.player.position.distance_to(game.windrose.PIER)<2.8
	if waiting_at_islet and not remote:recall()
	selected=mooring
	mooring=-1
	_docked(selected,false)
	far_view=false
	game.story.highlighted=""
	game.nearby=-1
	game.resident_near=-1
	game.player.active=false
	game.player.first_person=false
	game.player.adventurer.visible=selected==0
	game.player.velocity=Vector3.ZERO
	game.player.body_collision.set_deferred("disabled",true)
	reset()
	if remote:
		waiting_at_islet=false
		helm.position=ISLET_DOCK
		helm.rotation.y=PI
		casting_off=false
		update_camera()
	chase.make_current()
	game._note(NAMES[selected]+"已解缆")
	game.sound.effect("accept")


func reset() -> void:
	game.weather.wake_at(Transform3D.IDENTITY,0.)
	if not active:return
	helm.position=DOCK[selected]
	helm.rotation.y=YAW[selected]
	floats[selected].rotation=Vector3.ZERO
	floats[selected].position=Vector3.ZERO
	speed=0
	shift=0
	turn=0
	limit=false
	casting_off=selected==1
	update_camera()


func dockable() -> bool:
	return active and helm.position.distance_to(DOCK[selected])< (2.07 if selected==0 else 4.53) and absf(speed)<.41


func leave(force:=false) -> void:
	if force:recall()
	if not active:return
	if not force and not dockable():
		game._note("回到原来的泊位，刹停后靠岸")
		return
	var berth:=selected
	reset()
	for s in wake:s.hide()
	_docked(berth,true)
	selected=-1
	wet.volume_db=-80
	game.player.body_collision.set_deferred("disabled",false)
	game.player.reset_to(BOARD[berth]+Vector3.UP*.056,0)
	game.player._update_view()
	game.player.active=not game.paused
	game.sound.effect("accept",.86)
	game._note("已系好缆绳")


func _clear_water(at:Vector3,yaw:float) -> bool:
	var forward:=Vector2(-sin(yaw),-cos(yaw))
	var center:=Vector2(at.x,at.z)
	if selected==0:
		for offset in [-2.03,-1.13,0,1.14,2.17]:
			var p:Vector2=center+forward*offset
			var radius:=.454 if absf(offset)>1.9 else .926
			var berth:=p.x>14.43 and p.x<21.84 and p.y>=9.10 and p.y<11.12
			if not berth and ((p-Vector2(20,5))/(LAKE_SIZE-Vector2.ONE*radius)).length_squared()>1.0:return false
			if p.x<16.63+radius and p.y<8.18+radius:return false
			if p.x>24.67-radius and p.y<7.4:return false
		return true
	if center.length_squared()>500.*500.:return true
	var space:=get_world_3d().direct_space_state
	for offset in [-3.34,-1.75,0.0,1.62,3.43]:
		var p:Vector2=center+forward*offset
		var r:=1.77 if absf(offset)<2.2 else 1.08
		if p.x<66.71+r and p.x>63.29-r and p.y<163.61+r and p.y>141-r:return false
		if p.y<149+r and p.x>61-r and p.x<77+r:return false
		for side in [-1,1]:
			var q:Vector2=p+forward.orthogonal()*side*r
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x,15,q.y),Vector3(q.x,-3.375,q.y),1))
			if hit:return false
	return true


func advance(delta:float) -> void:
	elapsed+=delta
	var sea:=selected==1
	var drive:=Input.get_axis("walk_back","walk_forward")
	var power:=Input.is_action_pressed("village_run")
	var brake:=Input.is_action_pressed("jump")
	var max_speed:= (13.3 if power else 8.1) if sea else (2.92 if power else 1.84)
	var desired:=drive*max_speed*(.48 if drive<0 else 1.0)
	speed=move_toward(speed,0 if brake else desired,delta*((13.3 if sea else 4.8) if brake else ((4.25 if sea else 1.72) if drive!=0 else (2.42 if sea else .88))))
	if casting_off and (helm.position.z>=165.6 or drive<0):casting_off=false
	turn=move_toward(turn,0.0 if casting_off else Input.get_axis("strafe_right","strafe_left"),delta*3.95)
	var yaw:=helm.rotation.y+turn*delta*(1.24 if sea else 1.63)
	if sea:
		# Outside the marked shipping lanes a current curves the vessel back to port.
		var radius:=Vector2(helm.position.x,helm.position.z).length()
		var current:=smoothstep(OFFSHORE_LIMIT-24.,OFFSHORE_LIMIT+10.,radius)
		if current>0. and absf(speed)>.1:
			var home:Vector3=DOCK[1]-helm.position
			var course:=atan2(-home.x,-home.z)+(PI if speed<0. else 0.)
			var correction:=clampf(angle_difference(helm.rotation.y,course)*1.4,-1.12,1.12)
			yaw=helm.rotation.y+delta*lerpf(turn*1.24,correction,current)
	var next:=helm.position+Vector3(-sin(yaw),0,-cos(yaw))*speed*delta
	if absf(shift)>.01:next.x+=shift*delta
	limit=false
	if _clear_water(next,yaw):
		helm.rotation.y=yaw
		helm.position=next
	elif _clear_water(next,helm.rotation.y):
		helm.position=next
	else:
		if _clear_water(helm.position,yaw):helm.rotation.y=yaw
		limit=absf(drive)>.05
		speed=0.0
	var f:=floats[selected]
	var bob:=.33 if game.plane.reduced_motion else 1.0
	f.position.y=(.089 if sea else .024)*sin(elapsed*2.67)*bob
	f.rotation.x=sin(elapsed*2.37)*.024*bob
	f.rotation.z=(turn*speed*.012+sin(elapsed*1.81)*.033)*bob
	if sea:
		var along:=helm.basis.z*2.6
		var across:=helm.basis.x*1.32
		f.position.y=game.weather.swell(helm.position)
		f.rotation.x+=(game.weather.swell(helm.position-along)-game.weather.swell(helm.position+along))*bob/5.2
		f.rotation.z+=(game.weather.swell(helm.position+across)-game.weather.swell(helm.position-across))*bob/2.64
	wet.volume_db=linear_to_db(maxf(.0001,game.sound.volume*(.11+absf(speed)*.031)))
	wet.pitch_scale=.82+absf(speed)*.042
	for i in wake.size():
		var foam:=wake[i]
		foam.visible=absf(speed)>.32
		if not foam.visible:continue
		var a:=fposmod(i*.578+elapsed*1.08,1.0)
		foam.position=helm.to_global(Vector3((1 if i%2 else -1)*((1.495 if sea else .86)+a*(1.23 if sea else .51)),.082 if sea else -.168,((3.32 if sea else 1.77)+a*(5.84 if sea else 1.93))*signf(speed)))
		if sea:foam.position.y+=game.weather.swell(foam.position)
		foam.scale=Vector3.ONE*(1.0-a*.88)*(1.64 if sea else .86)
	update_camera()
	game.prompt.text="F  靠岸" if dockable() else ("浅水或障碍    ·    倒车调整" if limit else "R  返回泊位")
	if casting_off and speed>.1:game.prompt.text="正在直行离泊"
	elif casting_off and absf(drive)<.1:game.prompt.text="W  直行出港        F  靠岸"
	elif sea and helm.position.length()>OFFSHORE_LIMIT-29.:game.prompt.text="航区边缘   ·   回流正把船带向南港"
	if approach_islet() and helm.position.distance_to(ISLET_DOCK)<22.:
		game.prompt.text="F  登上风笺岛" if island_stop() else "南岸木坡    ·    靠近后刹停"
	if sea:game.weather.wake_at(helm.global_transform,speed)


func update_camera() -> void:
	var sea:=selected==1
	var local:=Vector3(0,DECK[selected],0.0 if sea else -.23)
	game.player.position=floats[selected].to_global(local)
	game.player.rotation.y=helm.rotation.y
	game.player.adventurer.global_rotation.y=helm.rotation.y
	var focus:=helm.position+Vector3.UP*(1.72 if sea else .26)
	var eye:=focus+helm.basis.z*((11.25 if sea else 5.12) if far_view else (9.04 if sea else 3.8))+Vector3.UP*((14.36 if sea else 8.9) if far_view else (6.14 if sea else 5.4))
	var ray:=PhysicsRayQueryParameters3D.create(focus+Vector3.UP*.45,eye,1)
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	if hit and hit.position.distance_to(focus)>2.35:eye=hit.position.move_toward(focus,.23)
	chase.position=eye
	chase.look_at(focus-helm.basis.z*(4.09 if sea else .91))
