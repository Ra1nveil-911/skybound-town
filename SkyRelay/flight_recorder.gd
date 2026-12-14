extends Node3D

# Record the last three minutes at 30 Hz. Mesh data stays shared with the real plane.
const RATE := 30
const CAPACITY := RATE*180
var game
var active := false
var playing := false
var held := false
var cursor := 0.0
var touchdown := -1.
var sink := 0.
var angle := 0
var camera:=Camera3D.new()
var model:=Node3D.new()
var mount:Node3D
var original:Array[Node3D]=[]
var clone:Array[Node3D]=[]
var tape:Array[Transform3D]=[]
var speeds:=PackedFloat32Array()
var first:=0
var count:=0
var elapsed:=0.
var remaining:=0.
var label:Label
var overlay:Control


func setup(owner_game) -> void:
	game=owner_game
	name="FlightRecorder"
	var p=game.plane
	mount=p.frame.mount.duplicate(0) as Node3D
	model.add_child(mount)
	add_child(model)
	add_child(camera)
	camera.fov=55.
	camera.far=1150.
	original.assign([p,p.frame])
	clone.assign([model,mount])
	for key in p.frame.PARTS:
		original.append(p.frame.pieces[key])
		clone.append(mount.find_child(key,true,false))
	# The replay model contains no input, audio, or collision nodes.
	mount.find_child("CockpitPilot",true,false).show()
	model.hide()
	tape.resize(CAPACITY*original.size())
	speeds.resize(CAPACITY)
	p.took_off.connect(start)
	p.landed.connect(touch)
	overlay=Control.new()
	game.hud._place(game.hud.walking.get_parent(),overlay,Rect2(0,0,1280,720))
	label=game.hud._text(overlay,"",Rect2(167,628,946,46),20,game.hud.CREAM,true)
	label.add_theme_constant_override("outline_size",7)
	label.add_theme_color_override("font_outline_color",game.hud.INK)
	get_viewport().size_changed.connect(_fit_overlay)
	_fit_overlay()
	overlay.hide()
	# Record after the flight controller has advanced and before the next render.
	process_physics_priority=4


func _fit_overlay() -> void:
	overlay.scale=game.hud.walking.scale
	overlay.position=game.hud.walking.position


func length() -> float:
	return maxf(0.,float(count-1)/RATE)


func available() -> bool:
	return not active and touchdown>=0 and count>=2 and (not game.flying or game.can_leave())


func start() -> void:
	active=true
	touchdown=-1
	elapsed=0
	first=0
	count=0
	remaining=0


func touch() -> void:
	if not active:return
	sink=game.plane.touchdown_rate
	touchdown=length()
	remaining=2.35


func _sample() -> void:
	var pos: int=(first+count)%CAPACITY
	if count==CAPACITY:
		first=(first+1)%CAPACITY
		if touchdown>=0:touchdown=maxf(0.,touchdown-1./RATE)
	else:count+=1
	var stride:=original.size()
	for i in stride:tape[pos*stride+i]=original[i].transform
	speeds[pos]=game.plane.speed


func _physics_process(delta:float) -> void:
	if playing:
		if not held:cursor+=delta
		if cursor>=length():
			stop()
			return
		_show_frame()
		return
	if game.paused or not active:return
	if game.plane.last_impact>0 or not game.flying or (not game.plane.airborne and touchdown<0):
		active=false
		return
	if touchdown>=0:
		remaining-=delta
		if remaining<=0 or game.can_leave():
			_sample()
			active=false
			return
	elapsed-=delta
	if elapsed<=0.:
		_sample()
		elapsed+=1./RATE


func play() -> void:
	if not available() or game.paused or game.boats.active or game.rooms.inside>=0 or game.speaker>=0 or game.gale.running or game.echo.active_clock:return
	playing=true
	angle=0
	held=false
	cursor=0
	game.paused=true
	game.player.active=false
	game.plane.paused=true
	game.plane.hide()
	game.player.hide()
	game.hud.walking.hide()
	overlay.show()
	model.show()
	camera.make_current()
	_show_frame()


func _show_frame() -> void:
	var t:=clampf(cursor*RATE,0.,float(count-1))
	var a: int=(first+floori(t))%CAPACITY
	var b: int=(first+mini(floori(t)+1,count-1))%CAPACITY
	var frac:=t-floorf(t)
	var stride:=clone.size()
	for i in stride:
		var pose:=tape[a*stride+i].interpolate_with(tape[b*stride+i],frac)
		if i==1:pose*=game.plane.frame.mount.transform
		clone[i].transform=pose
	var focus:=model.position+Vector3.UP*1.46
	var eye:=focus+model.basis.z*10.+Vector3.UP*3.6
	if angle==1:eye=focus+model.basis.x*9.4-model.basis.z*5.4+Vector3.UP*2.22
	if angle==2:eye=focus+model.basis.z*8.7+Vector3.UP*17.2
	var ray:=PhysicsRayQueryParameters3D.create(focus,eye,1)
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	camera.position=eye if hit.is_empty() else hit.position.move_toward(focus,.25)
	camera.look_at(focus)
	label.text="%s     %.1f / %.1f s     %d km/h     %s"%["暂停" if held else "飞行回放",cursor,length(),roundi(speeds[a]*3.6),"接地 %.2f m/s"%sink if cursor>=touchdown else ["跟飞","侧前方","俯视"][angle]]


func key_input(event:InputEvent) -> void:
	if event.is_action_pressed("pause_village") or event.is_action_pressed("watch_flight"):stop()
	elif event.is_action_pressed("jump"):held=not held
	elif event.is_action_pressed("flight_camera"):angle=(angle+1)%3
	elif event.is_action_pressed("strafe_right"):cursor=minf(length(),cursor+5.)
	elif event.is_action_pressed("strafe_left"):cursor=maxf(0.,cursor-5.)


func stop() -> void:
	if not playing:return
	playing=false
	held=false
	model.hide()
	overlay.hide()
	game.plane.show()
	game.player.visible=not game.flying
	game.hud._begin()
