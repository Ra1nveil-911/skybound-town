extends Node3D

const HEIGHT := 56.0
const BASE := Vector3(36,.108,8.8)
const STEP := BASE+Vector3(0,.06,2.25)
var game
var active:=false
var returning:=false
var height:=0.
var speed:=0.
var azimuth:=1.06
var pitch:=.3
var onboard:=false
var unmanned:=false
var elapsed:=0.
var balloon:MeshInstance3D
var camera:=Camera3D.new()
var cords:Array[MeshInstance3D]=[]
var flame:=OmniLight3D.new()
var glass:StandardMaterial3D

func setup(host) -> void:
	game=host
	name="CloudPort"
	var island=game.island
	var art:Node3D=island.load_art("res://assets/beacon_port.glb")
	balloon=art.get_node("CloudLark")
	var proxy:MeshInstance3D=art.get_node("CloudLarkFar")
	island.detail.entries.append([balloon,balloon.mesh,proxy.mesh,balloon.get_aabb(),44.,balloon.cast_shadow])
	proxy.free()
	glass=art.get_node("PortLamps").material_override
	glass.emission_enabled=true
	glass.emission=Color("#ffb765")
	for x in [-2.43,2.43]:
		game.weather._light(BASE+Vector3(x,2.05,2.34),5.4)
		for z in [-2.34,2.34]:
			island._obstacle("Ballast",BASE+Vector3(x,.48,z),Vector3(.33,1.04,.33))
		var rope:=MeshInstance3D.new()
		var cord:=CylinderMesh.new()
		cord.top_radius=.018
		cord.bottom_radius=.018
		cord.height=1.
		cord.radial_segments=6
		rope.mesh=cord
		var material:=StandardMaterial3D.new()
		material.albedo_color=Color("#b9915b")
		rope.material_override=material
		cords.append(rope)
		add_child(rope)
	var pad:=CollisionShape3D.new()
	var disk:=ConvexPolygonShape3D.new()
	var corners:=PackedVector3Array()
	for i in 40:
		var d:=Vector3(cos(TAU*i/40.),0,sin(TAU*i/40.))
		corners.append(d*3.59)
		corners.append(d*4.12-Vector3.UP*.17)
	disk.points=corners


	pad.shape=disk
	pad.position=BASE
	island.scenery.add_child(pad)
	island._obstacle("MooredBasket",BASE+Vector3.UP*.69,Vector3(2.42,1.38,1.97))
	var envelope:=CollisionShape3D.new()
	var shell:=SphereShape3D.new()
	shell.radius=3.7
	envelope.shape=shell
	envelope.position=BASE+Vector3.UP*7.32
	island.scenery.add_child(envelope)
	balloon.add_child(flame)
	flame.position=Vector3(0,2.21,0)
	flame.light_color=Color("#ff9e46")
	flame.omni_range=4.1
	flame.light_energy=.15
	camera.far=780
	camera.fov=61
	camera.name="CloudView"
	add_child(camera)
	_pose()

func available() -> bool:
	var p=game.player
	return not active and not unmanned and not game.flying and not game.boats.active and not game.paused and p.active and p.is_on_floor() and not p.swimming and p.position.distance_to(STEP)<1.62

func board() -> void:
	if not available():return
	active=true
	azimuth=1.06
	pitch=.3
	onboard=false
	game.player.active=false
	game.player.velocity=Vector3.ZERO
	game.player.body_collision.set_deferred("disabled",true)
	game.player.adventurer.visible=true
	game.player.rotation.y=PI
	game.sound.effect("accept")
	_pose()
	camera.make_current()

func unattended() -> void:
	active=false
	unmanned=true
	returning=true
	onboard=false

func reset_ride() -> void:
	if unmanned:
		unmanned=false
		returning=false
		height=0.
		speed=0.
		_pose()
	if not active:return
	active=false
	height=0.
	speed=0.
	returning=false
	_pose()
	game.player.body_collision.set_deferred("disabled",false)
	game.player.first_person=false
	game.player.reset_to(STEP,0.)
	game.player._update_view()
	game.player.active=not game.paused

func control(event:InputEvent) -> void:
	if event.is_action_pressed("board"):
		if height<.001 and absf(speed)<.01:
			reset_ride()
			game.sound.effect("accept")
		else:game._note("吊篮尚未停稳，落地后才能离开。")
	elif event.is_action_pressed("flight_camera"):
		onboard=not onboard
		game.player.adventurer.visible=not onboard
		_pose()
	elif event.is_action_pressed("return_home"):
		returning=height>.001
	elif event is InputEventMouseMotion:
		azimuth-=event.relative.x*.003*game.player.sensitivity
		pitch=clampf(pitch+event.relative.y*.0025,-.04,.92)

func advance(dt:float) -> void:
	glass.emission_energy_multiplier=.1+2.7*(1.-game.weather.daylight)
	if unmanned:
		elapsed+=dt
		speed=move_toward(speed,-minf(4.4,sqrt(3.8*height)),dt*2.6)
		height=clampf(height+speed*dt,0.,HEIGHT)
		if height<=.001:
			height=0.
			speed=0.
			returning=false
			unmanned=false
		_pose()
		return
	if not active:return
	elapsed+=dt
	azimuth+=Input.get_axis("strafe_right","strafe_left")*dt*1.2
	var drive:=Input.get_axis("walk_back","walk_forward")
	if drive>0:returning=false
	var target:=drive*4.4
	if returning:target=-4.4
	target=clampf(target,-sqrt(3.8*height),sqrt(3.8*(HEIGHT-height)))
	speed=move_toward(speed,target,dt*2.6)
	height=clampf(height+speed*dt,0,HEIGHT)
	if (height<=.001 and speed<=0.) or (height>=HEIGHT-.001 and speed>=0.):
		height=0. if height<1 else HEIGHT
		speed=0.
		returning=false
	_pose()
	if height==0.:
		game.prompt.text="F  离开吊篮"
	elif returning:
		game.prompt.text="正在回到湖畔"
	else:
		game.prompt.text="星帆号  ·  "+("上升" if speed>.1 else ("下降" if speed<-.1 else "悬停"))

func _pose() -> void:
	var sway:=smoothstep(.1,6.,height)*(.14 if game.plane.reduced_motion else 1.)
	balloon.position=BASE+Vector3(sway*.54*sin(elapsed*.44),height,sway*.39*sin(elapsed*.61))
	balloon.rotation.z=sway*.024*sin(elapsed*.83)
	flame.light_energy=.15+maxf(speed,0.)*.97
	for i in 2:
		var side:=1. if i else -1.
		var start:=BASE+Vector3(side*2.43,.96,-2.34)
		var finish:=balloon.to_global(Vector3(side*1.,1.24,-.64))
		var axis:=finish-start
		cords[i].transform=Transform3D(Basis(Quaternion(Vector3.UP,axis.normalized())).scaled_local(Vector3(1,axis.length(),1)),(start+finish)*.5)
	if not active:return
	game.player.position=balloon.to_global(Vector3(0,.22,.14))
	var radial:=Vector3(sin(azimuth),0,cos(azimuth))
	if onboard:
		camera.position=game.player.position+Vector3.UP*1.61-radial*1.53
		camera.look_at(camera.position-radial*cos(pitch)-Vector3.UP*sin(pitch))
	else:
		var focus:=balloon.position+Vector3.UP*4.85
		camera.position=focus+(radial*cos(pitch)+Vector3.UP*sin(pitch))*15.3
		camera.look_at(focus)
