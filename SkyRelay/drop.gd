extends Node3D

const Glide=preload("res://glide.gd")
const Windrose=preload("res://windrose.gd")
const SECRET:=14
# Feet on the surveyed verge, away from roofs, masts and the moored basket.
const PADS:=[
	Vector3(-16.38,.032,10.95),Vector3(-5.04,-.018,-1.44),Vector3(14.9,1.34,5.2),
	Vector3(4.85,.516,34.95),Vector3(-97.67,12.54,-46.80),Vector3(-13.81,62.88,-146.83),
	Vector3(65.,.405,138.02),Vector3(113.32,9.28,95.91),Vector3(-47.12,30.8,-137.46),
	Vector3(-63.9,32.22,-148.27),Vector3(37.68,.246,16.22),Vector3(-95.3,12.31,-58.59),
	Vector3(89.2,.781,146.76),Vector3(13.56,2.357,63.94),Windrose.CENTER]
const HEADINGS:=[1.9,-1.85,-1.57,PI,2.1,-.86,PI,-.19,.7,1.34,.2,1.85,-2.45,PI,.15]
const NAMES:=["旧信筒","潮音雾钟","雪峰星盘","守夜风亭"]
const NOTES:=[
	"「这封信没有地址。朝着亮灯的窗户投吧。」",
	"「海上的人敲了一声，岸上的人又敲了一声。」",
	"「每一架穿过雪雾的邮机，都替夜空添了一颗星。」",
	"「值班表背后，留着一行空白。写下你想念的人吧。」"]
var game
var player
var motion:=Glide.new()
var wing:=preload("res://canopy.gd").new()
var camera:=Camera3D.new()
var active:=false
var far_view:=false
var pad_index:=-1
var name_tag:=""
var orbit:=0.
var pitch:=.33
var travel:Dictionary
var opened:=false
var focus:=-1
var on_islet:=false
var last_height:=0.
var arm_time:=0.
var idle_time:=0.
var landed_at:=Vector3.INF
var holding_keys:=false
var holding_run:=false
var target_marker:=MeshInstance3D.new()

func setup(host) -> void:
	game=host
	player=game.player
	travel=game.journal.travel
	game.windrose.set_lit(travel.cards)
	player.add_child(wing)
	wing.setup(player)
	camera.name="SilkView"
	camera.far=1050.
	camera.fov=62.
	add_child(camera)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("#ffe7a0")
	var circle:=TorusMesh.new()
	circle.inner_radius=1.15
	circle.outer_radius=1.23
	circle.rings=48
	circle.ring_segments=6
	target_marker.mesh=circle
	target_marker.material_override=mat
	target_marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(target_marker)
	target_marker.hide()

func restricted() -> bool:
	return game.gale.running or (game.gale.tracking and game.gale.step==game.gale.Step.LAND) or game.echo.active_clock or game.hud.air_log.tracking

func ticket_available() -> bool:
	return not active and not restricted() and not game.flying and not game.balloon.active and not game.boats.active and not player.swimming and game.rooms.inside<0 and game.speaker<0 and player.is_on_floor() and not game.recorder.playing

func exit_reason() -> String:
	if restricted():return "本航段需要驾驶员全程在机上"
	if game.flying:
		if not game.plane.airborne:return "飞机尚未起飞"
		if game.plane.altitude<Glide.MINIMUM_EXIT:return "离地至少 28 米才能跳伞"
		if (game.story.tracked() and game.story.stage in [game.story.Stage.SKY,game.story.Stage.RETURN]) or (game.echo.tracking and game.echo.step in [game.echo.Step.MAIL,game.echo.Step.LAND]) or (game.lantern.tracking and game.lantern.step in [game.lantern.Step.ASCENT,game.lantern.Step.POST,game.lantern.Step.RETURN]):
			return "邮机正在执飞，请先完成本段降落"
		return ""
	if game.balloon.active:
		return "" if game.balloon.height>=Glide.MINIMUM_EXIT else "升至 28 米以上才能跳伞"
	return "请从环岛图选择落点"

func exit_vehicle() -> void:
	var reason:=exit_reason()
	if not reason.is_empty():
		game._note(reason)
		return
	if arm_time<=0.:
		arm_time=3.
		game._note("再按一次 X 跳伞  ·  载具将自动返回")
		return
	var at:Vector3
	var yaw:float
	var speed:Vector3
	if game.flying:
		var plane=game.plane
		yaw=plane.rotation.y
		at=plane.to_global(Vector3(2.45,1.18,1.73))
		speed=plane.velocity*.59+plane.basis.x*2.75
		speed.y=clampf(speed.y,-3.,2.)
		plane.send_home()
		game.flying=false
		game.recorder.active=false
		game.lantern.launched_from=-1
	else:
		yaw=game.balloon.azimuth
		speed=Vector3(-sin(yaw),0,-cos(yaw))*4.
		at=player.position+speed*.51+Vector3.UP*.24
		game.balloon.unattended()
	_begin(at,speed,yaw,-1)

func depart(index:int) -> void:
	if not ticket_available() or index<0 or index>=PADS.size():return
	if index==SECRET and not travel.found:return
	var heading:float=HEADINGS[index]
	var dir:=Vector3(-sin(heading),0.,-cos(heading))
	var origin:Vector3=PADS[index]+Vector3.UP*47.-dir*24.
	_begin(origin,dir*5.5-Vector3.UP,heading,index)
	game.hud._begin()

func _begin(at:Vector3,velocity:Vector3,yaw:float,index:int) -> void:
	arm_time=0.
	pad_index=index
	active=true
	landed_at=Vector3.INF
	far_view=false
	orbit=0.
	pitch=.42 if index>=0 else .27
	opened=false
	idle_time=0.
	on_islet=false
	focus=-1
	game.remaining=0.
	game.entry.modulate.a=0.
	game.story.highlighted=""
	game.nearby=-1
	game.resident_near=-1
	player.show()
	player.body_collision.set_deferred("disabled",false)
	player.first_person=false
	player.active=false
	player.reset_to(at,yaw)
	player.adventurer.show()
	holding_keys=Input.get_vector("strafe_left","strafe_right","walk_forward","walk_back").length()>.01
	holding_run=index>=0 and Input.is_action_pressed("village_run")
	motion.release(at,velocity,yaw,PADS[index] if index>=0 else Vector3.INF)
	if index>=0:
		name_tag="风笺岛" if index==SECRET else game.hud.atlas.NAMES[index]
		target_marker.position=PADS[index]+Vector3.UP*.14
		target_marker.show()
	else:name_tag="自由跳伞"
	wing.pose(.0,0.,0.,0.)
	camera.make_current()
	_follow()
	game.sound.effect("accept",.76)
	_hint()

func control(event:InputEvent) -> void:
	if event.is_action_pressed("jump") or event.is_action_pressed("parachute"):
		motion.deploy()
	elif event.is_action_pressed("flight_camera"):
		far_view=not far_view
		orbit=0.
	elif event is InputEventMouseMotion:
		orbit=wrapf(orbit-event.relative.x*.003*player.sensitivity,-PI,PI)
		pitch=clampf(pitch+event.relative.y*.002,-.11,1.07)

func _follow() -> void:
	var focal:Vector3=player.position+Vector3.UP*lerpf(1.,2.7,motion.fill)
	var range_m:=14.8 if far_view else 9.65
	var angle:=motion.yaw+orbit
	var wish:=focal+range_m*Vector3(sin(angle)*cos(pitch),sin(pitch),cos(angle)*cos(pitch))
	var hit:=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(focal,wish,1))
	camera.position=wish if hit.is_empty() else hit.position.move_toward(focal,.26)
	if camera.position.distance_squared_to(focal)>.001:camera.look_at(focal)

func _hint() -> void:
	if motion.opening<0.:game.prompt.text="空格  开伞     ·     低空自动开伞"
	elif motion.guided:game.prompt.text="引导降落中      WASD  接管      C  镜头"
	else:game.prompt.text="A D  转弯      W  前倾      S  减速      Shift  快降"

func _height(at:Vector3) -> float:
	var end:=Vector3(at.x,-16.,at.z)
	var hit:=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.17,end,1))
	return at.y-maxf(game.island.water_at(at),-16. if hit.is_empty() else hit.position.y)

func advance(dt:float) -> void:
	var pos:Vector3=player.position
	var keys:=Input.get_vector("strafe_left","strafe_right","walk_forward","walk_back")
	if holding_keys and keys.length()<.01:holding_keys=false
	if holding_keys:keys=Vector2.ZERO
	last_height=_height(pos)
	var run:=Input.is_action_pressed("village_run")
	if not run:holding_run=false
	motion.advance(dt,pos,last_height,keys,run and not holding_run,Vector3(game.weather.breeze,0.,.17))
	if not opened and motion.opening>=0.:
		opened=true
		game.sound.effect("stamp",.68)
	player.rotation.y=motion.yaw
	player.velocity=motion.velocity
	var hit=player.move_and_collide(motion.velocity*dt,false,.004)
	if hit:
		var normal:Vector3=hit.get_normal()
		if normal.y>.64:
			_land(false)
			return
		motion.velocity=motion.velocity.slide(normal)
		player.move_and_collide(hit.get_remainder().slide(normal))
		motion.guided=false
		idle_time+=dt
		if idle_time>1.:
			motion.yaw=atan2(-normal.x,-normal.z)
			idle_time=0.
	else:idle_time=0.
	if player.position.y<=game.island.water_at(player.position)+.012:
		_land(true)
		return
	if motion.elapsed>75.:
		game.hud._rescue()
		game._note("已由接应邮车送回柳树机场")
		return
	var visible_fill:=motion.fill
	if motion.guided:visible_fill*=.66+.34*smoothstep(.0,1.65,last_height)
	wing.pose(dt,visible_fill,motion.steer,motion.brake)
	_follow()
	_hint()

func cancel() -> void:
	arm_time=0.
	if not active:return
	active=false
	wing.stow()
	target_marker.hide()
	player.body_collision.set_deferred("disabled",false)
	player.velocity=Vector3.ZERO
	player.show()

func _land(wet:bool) -> void:
	landed_at=player.position
	cancel()
	player.reset_to(landed_at+Vector3.UP*.022,motion.yaw)
	player._update_view()
	player.active=true
	player.swimming=wet
	player.airborne=true
	if wet:
		player.velocity.y=-2.4
		player.position.y-=.55
		travel.splashes+=1
		game._note("落水  ·  已收伞，可以游向岸边")
	else:
		travel.landings+=1
		var at_pad:bool=pad_index>=0 and landed_at.distance_to(PADS[pad_index])<2.
		game._note(("抵达   ·   "+name_tag) if at_pad else "平安着陆   ·   第 %d 次"%travel.landings)
		game.sound.effect("bell1",1.09)
	game.journal.save_progress()
	game.prompt.text=""

func scan() -> void:
	focus=-1
	var point:Vector3=player.position
	on_islet=not player.swimming and player.is_on_floor() and point.distance_to(Windrose.CENTER)<26.
	if not on_islet:return
	if not travel.found:
		travel.found=true
		game.journal.save_progress()
		game._note("海图上多了一座风笺岛   ·   拾取四处风笺")
		game.sound.effect("stamp",1.16)
	for i in 4:
		if point.distance_to(Windrose.LANDMARKS[i])<2.75:
			focus=i
			game.prompt.text="E  "+("重读" if travel.cards&(1<<i) else "拾取")+"风笺   ·   "+NAMES[i]
			return

func examine() -> bool:
	if focus<0 or player.position.distance_to(Windrose.LANDMARKS[focus])>=2.75:return false
	var first:bool=not (travel.cards&(1<<focus))
	travel.cards|=1<<focus
	if first:
		game.windrose.set_lit(travel.cards)
		game.journal.save_progress()
	game.sound.effect("bell%d"%(focus%3),1.13 if focus==3 else 1.)
	game._note(NOTES[focus]+("   ·   集齐四笺，花环已点亮" if travel.cards==15 else ""))
	return true

func count() -> int:
	var n:=0
	for k in 4:n+=int(bool(travel.cards&(1<<k)))
	return n

func local_goal() -> Array:
	if active:
		return [name_tag,PADS[pad_index]] if pad_index>=0 else []
	if on_islet and not game.flying and not game.boats.active and not player.swimming and player.position.distance_to(Windrose.CENTER)<26.:
		var best:=INF
		var mark:=-1
		for i in 4:
			if travel.cards & (1<<i):continue
			var d:float=player.position.distance_squared_to(Windrose.LANDMARKS[i])
			if d<best:
				best=d
				mark=i
		if mark>=0:return [NAMES[mark],Windrose.LANDMARKS[mark]]
		return ["南岸木坡",Windrose.PIER]
	return []

func display(ui) -> void:
	ui.headline.text=name_tag
	ui.detail.text="离地 %.1f m     ↓ %.1f m/s"%[maxf(last_height,0.),absf(motion.velocity.y)]
	ui.report.text="自由落体" if motion.opening<0. else ("伞翼展开中" if motion.fill<.99 else ("定点滑翔" if motion.guided else "手动滑翔"))
	if pad_index>=0:
		var goal:Vector3=motion.goal-player.position
		goal.y=0.
		var turn:=wrapf(rad_to_deg(atan2(goal.x,-goal.z)+motion.yaw),-180.,180.)
		ui.target.text="落点正下方" if goal.length()<1.5 else "落点  %d m    ·    "%roundi(goal.length())+("前方" if absf(turn)<9. else ("左" if turn<0 else "右")+" %d°"%roundi(absf(turn)))
