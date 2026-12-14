extends Node3D

# A pair of shots per chapter, timed against two bars of the score.
const BEAT := 6.75
const LENGTH := BEAT * 8.
const CHAPTERS := ["第一章    寄给明天的信","第二章    暴风眼里的灯塔","第三章    初雪峰的回声","第四章    把灯留给明天"]
const HOURS := [8.61,18.86,16.86,19.13,15.53,19.36,17.08,20.48]
var game
var host
var camera:Camera3D
var choices: Array
var boat: Node3D
var biplane: Node3D
var propeller: Node3D
var paper: Node3D
var gliders: Array[Node3D] = []
var bells: Array[MeshInstance3D] = []
var key_light:=OmniLight3D.new()
var wake
var thrust
var reduced:=false
var shot:=-1
var chapter:=-1
var notes:=PackedStringArray()
var fade:=0.
var clock:=0.
var prior_stamps:=true

static func route(game_state) -> Array:
	var result:=[]
	for value in [game_state.story.completed_home(),game_state.gale.data.get("ending",-1),game_state.echo.data.get("last",-1),game_state.lantern.data.get("choice",-1)]:
		result.append(value if value is int and value in [0,1] else -1)
	return result

# Keep the last completed journey intact if an earlier chapter is later replayed.
static func recalled(game_state) -> Array:
	var saved=game_state.lantern.data.get("memories",null)
	if saved is Array and saved.size()==4 and saved.all(func(v):return v is int and v in [-1,0,1]):
		return saved.duplicate()
	return route(game_state)

func setup(theatre) -> void:
	host=theatre
	game=host.game
	camera=host.camera
	name="FourLetters"
	hide()
	add_child(key_light)
	key_light.omni_range=4.7
	key_light.omni_attenuation=1.1

func _borrow(node:Node3D) -> Node3D:
	# Only the visual children are needed. No scripts, controllers or input.
	var copy:=node.duplicate(0) as Node3D
	add_child(copy)
	copy.hide()
	return copy

func _cast() -> void:
	if boat:return
	boat=_borrow(game.boats.floats[1].get_node("Lifeboat"))
	biplane=_borrow(game.plane.frame.mount)
	propeller=biplane.find_child("Propeller",true,false)
	for piece in game.plane.frame.PARTS:
		var item:Node3D=biplane.find_child(piece,true,false)
		item.rotation=Vector3.ZERO
		item.position=game.plane.frame.rest[piece]
		item.scale=Vector3.ONE
	biplane.find_child("CockpitPilot",true,false).show()
	paper=_borrow(host.markers[0])
	paper.material_override=paper.material_override.duplicate()
	paper.material_override.emission_energy_multiplier=.14
	for i in 8:
		gliders.append(_borrow(game.echo.wings[0]))
	for i in 2:
		bells.append(_borrow(game.gale.flares[i]) as MeshInstance3D)

func begin() -> void:
	_cast()
	show()
	reduced=game.plane.reduced_motion
	choices=recalled(game)
	prior_stamps=game.journal.visible
	game.journal.hide()
	var water:ShaderMaterial=game.weather.water_materials[0]
	wake=water.get_shader_parameter("wake")
	thrust=water.get_shader_parameter("thrust")
	clock=game.weather.elapsed
	shot=-1
	chapter=-1
	notes=lines(choices,game.lantern.ledger.previous)
	key_light.show()

static func lines(memory:Array,ending:int) -> PackedStringArray:
	var home:int=memory[0]
	var lamp:int=memory[1]
	var radio:int=memory[2]
	var promise:int=memory[3]
	return PackedStringArray([
		"十年前，伊诺踮起脚，把一只画歪的小翅膀塞进了邮筒。",
		["那封信还在等人拆开。信封里有面包屑、花瓣和一张旧船票。","你把灯挂在柳树机场。姐姐落地时，弟弟正站在灯下等她。","你把灯挂在湖畔栈桥。先看见它的，是一条晚归的小船。"][home+1],
		"后来，海上起了风。米拉的呼叫里，夹着三下很轻的敲门声。" if lamp>=0 else "海燕号记得另一场风暴。有人在电台里，喊了一整夜的爸爸。",
		["海岬上，父女俩还留着一份没填完的交班簿。","你留下长明的金灯。翡恩终于能坐在窗边，看看自己守了半辈子的光。","你把青灯交给米拉。她让它闪两下，像小时候叫爸爸回家吃饭。"][lamp+1],
		"你带着两封折翼信越过雪线，听见十年前，蕾雅在敲机窗。" if radio>=0 else "初雪峰上藏着半段录音。另一半，留在了瀑布的水声里。",
		["山风吹过铜筒。一声是出发，两声是平安。第三声呢？","你把录音留给姐弟俩。耳机一人一边，第三声是「陪陪我」。","你接通全镇广播。伊诺敲了第三下，家家户户都替姐姐答了一声。"][radio+1],
		["瀑顶电台传来伊诺的声音。「别挂断。这一趟，换我等你落地。」","你对伊诺说「我也怕过」。隔着整座山，你听见他松了一口气。","你陪伊诺数完五盏灯。他轻声说，「还有第六盏。那是你。」"][promise+1],
		"今夜，跑道旁又亮了一盏灯。下一个人第一次起飞时，你也会在这里。" if ending==0 else "你把笔递给了伊诺。明天，又会有一封信，写给第一次起飞的人。"
	])

func _frame(eye:Vector3,focus:Vector3,degrees:float) -> void:
	var aspect:=get_viewport().get_visible_rect().size.aspect()
	camera.fov=rad_to_deg(2.*atan(tan(deg_to_rad(degrees*.5))*maxf(1.,1.67/aspect)))
	camera.position=eye
	camera.look_at(focus)
	game.island.detail.update_view(eye)

func _glow(point:Vector3,amount:float,tint:=Color("#ffd68d")) -> void:
	key_light.position=point
	key_light.light_color=tint
	key_light.light_energy=amount

func _clear_stage() -> void:
	for item in [paper,boat,biplane]:item.hide()
	for item in gliders:item.hide()
	for item in bells:item.hide()
	for item in host.parade:item.hide()
	key_light.light_energy=0.
	game.weather.wake_at(Transform3D.IDENTITY,0.)

func _cut(index:int) -> void:
	_clear_stage()
	shot=index
	chapter=floori(shot*.5)
	game.weather.hour=HOURS[index]
	game.weather.storm=.39 if index==2 else 0.
	game.weather.advance(0.)

func seek(seconds:float) -> void:
	var index:=clampi(floori(seconds/BEAT),0,7)
	if index!=shot:_cut(index)
	var t:=clampf((seconds-index*BEAT)/BEAT,0.,1.)
	var move:=.5 if reduced else smoothstep(0.,1.,t)
	fade=1.-smoothstep(.0,.055,minf(t,1.-t))
	var time:=BEAT*t
	game.weather.elapsed=clock+seconds
	match index:
		0:_envelope(move,t)
		1:_home_light(move,t)
		2:_crossing(move,t,time)
		3:_beacon(move,time)
		4:_airmail(move,t,time)
		5:_voices(move,t)
		6:_summit(move,t,time)
		7:_homecoming(move,t)
	# Refresh the rolling sea, sky and rain with the cinematic camera in place.
	game.weather.advance(0.)
	if shot==3:
		var beam:SpotLight3D=game.weather.beacon
		beam.show()
		if choices[1]==1:
			var phase:=fposmod(time,3.375)
			var glow:=1.-smoothstep(.12,.34,minf(absf(phase-.66),absf(phase-1.38)))
			beam.light_energy=11.+glow*48. if not reduced else 27.
			beam.light_color=Color("#74ffed")
		else:
			beam.light_energy=24.
			beam.light_color=Color("#ffd477") if choices[1]==0 else Color("#fff1bf")

func _envelope(move:float,t:float) -> void:
	var box:Node3D=game.story.mailbox
	var pos:=clampf((t-.17)*1.24,0.,1.) if not reduced else .32
	var a:=smoothstep(.0,1.,pos)
	var at:=Vector3(.13+1.1*a,1.25+.72*a+.12*sin(PI*pos*2),.47+.68*sin(PI*pos*.74))
	paper.show()
	paper.position=box.to_global(at)
	paper.basis=box.basis*Basis(Vector3.UP,-.09-.48*a)*Basis(Vector3.FORWARD,.18*sin(PI*pos*2.4))
	paper.scale=Vector3.ONE*(.56+.46*a)
	_frame(box.to_global(Vector3(-1.6,1.63,3.6).lerp(Vector3(1.6,1.53,3.1),move)),box.to_global(Vector3(.08+.59*a,1.17+.30*a,0)),44.)
	_glow(box.to_global(Vector3(-.7,2.15,1.3)),1.64)

func _home_light(move:float,t:float) -> void:
	var i:int=choices[0]
	if i<0:
		var music:Node3D=game.story.instrument
		_frame(music.to_global(Vector3(-1.53,1.6,4.95).lerp(Vector3(1.27,1.83,3.8),move)),music.to_global(Vector3(0,1.25,0)),46.)
		_glow(music.to_global(Vector3(0,2.1,1.15)),1.6)
		return
	var lamp:Node3D=game.story.lamps[i]
	var tint:=Color("#ffb554") if i==0 else Color("#73f5fa")
	var at:=lamp.to_global(Vector3(0,2.32,.31))
	_frame(lamp.to_global(Vector3(.95,2.9,5.55).lerp(Vector3(2.25,1.95,4.85),move)),at-Vector3.UP*.49,47.)
	_glow(at+Vector3.UP*.31,2.7+1.9*smoothstep(.05,.7,t),tint)
	var wax:Node3D=host.parade[0]
	wax.show()
	wax.material_override.emission=tint
	wax.material_override.emission_energy_multiplier=2.4
	wax.position=at+Vector3(-1.12,.45+.89*smoothstep(0.,1.,t),.38)
	wax.rotation.z=.083*sin(t*9)

func _crossing(move:float,t:float,time:float) -> void:
	var end:=Vector3(117,-3,203)
	var start:=Vector3(103,-3,237)
	var p:=start.lerp(end,t)
	var d:=start.direction_to(end)
	p.y+=game.weather.swell(p)
	boat.show()
	boat.position=p
	boat.look_at(p+d)
	boat.rotate_object_local(Vector3.RIGHT,.023+.041*sin(time*2.83))
	boat.rotate_object_local(Vector3.FORWARD,.051*sin(time*1.93))
	game.weather.wake_at(boat.global_transform,start.distance_to(end)/BEAT)
	var offset:=Vector3(-7.64,4.64,12.65).lerp(Vector3(-9.42,3.57,7.73),move)
	_frame(p+offset,p+Vector3(1.08,1.25,-1.45),40.)
	for i in 2:
		var f:=bells[i]
		f.show()
		f.position=end+Vector3(6.*i-2.,0.,-4.+5.1*i)
		f.position.y+=game.weather.swell(f.position)
		f.rotation.z=.11*sin(time*2.61+1.82*i)
	_glow(p+Vector3(-2.2,2.98,.31),2.3)

func _beacon(move:float,_time:float) -> void:
	var aim:=Vector3(115.,20.3,88.)
	var eye:=Vector3(139.,17.6,114.).lerp(Vector3(117.,22.,121.),move)
	_frame(eye,aim,48.)

func _fly(from:Vector3,to:Vector3,t:float,time:float,turn:float) -> void:
	var p:=from.lerp(to,t)
	p.y+=.65*sin(PI*t)
	biplane.show()
	biplane.position=p
	biplane.look_at(p+from.direction_to(to))
	biplane.rotate_object_local(Vector3.FORWARD,turn*sin(PI*t))
	propeller.rotation.z=time*37.3

func _airmail(move:float,t:float,time:float) -> void:
	_fly(Vector3(1,63,2),Vector3(39,68,-101),t,time,.195)
	var p:=biplane.position
	var offset:=Vector3(10.1,4.14,11.).lerp(Vector3(4.77,3.88,13.7),move)
	_frame(p+offset,p+Vector3(1.,.72,-2.),43.)
	for i in 2:
		var item:=gliders[i]
		var lag:=maxf(0.,time-1.78-1.58*i)
		item.visible=lag>0.
		if not item.visible:continue
		var inner:=-1. if i==0 else 1.
		item.position=biplane.to_global(Vector3(inner*(1.35+1.2*lag),.95+.41*sin(lag*3.)-.12*lag*lag,1.48+2.36*lag))
		item.rotation=Vector3(.08*sin(lag*3.2),-.3,.17*sin(lag*2.7))
		item.scale=Vector3.ONE*maxf(.025,.51*smoothstep(0.,.32,lag)*(1.-smoothstep(2.86,4.3,lag)))

func _voices(move:float,t:float) -> void:
	var ending:int=choices[2]
	var p:=Vector3(-2,4,.5)
	if ending<0:
		p=game.echo.posts[1].position+Vector3.UP*2.56
		_glow(p+Vector3(0,.4,1.6),2.7,Color("#ffe0af"))
		_frame(p+Vector3(-7.5,4.3,10.4).lerp(Vector3(2.,2.5,7.5),move),p,45.)
		return
	if ending==0:
		p=game.story.lamps[choices[0]].position+Vector3.UP*3 if choices[0]>=0 else game.story.mailbox.position+Vector3.UP*3.
	var width:=5.6 if ending==1 else 2.65
	var camera_start:=Vector3(-5.,9.67,15.5) if ending==1 else Vector3(-3.,5.1,10.7)
	_frame(p+camera_start.rotated(Vector3.UP,.56*move),p+Vector3.UP*1.28,43.)
	var count:=8 if ending==1 else 2
	for i in count:
		var angle:=TAU*i/count+(.8 if reduced else t*3.65)
		var item:=gliders[i]
		item.show()
		item.position=p+Vector3(width*sin(angle),2.26+.77*sin(angle*2.+i*.42),width*.68*cos(angle))
		item.rotation=Vector3(.18*sin(angle),angle-PI/2,.25*cos(angle))
		item.scale=Vector3.ONE*(.7+.09*(i%4))

func _summit(move:float,t:float,time:float) -> void:
	_fly(Vector3(68.,39.,-139.),Vector3(52.,52.,-61.),t,time,-.25)
	var p:=biplane.position
	var offset:=Vector3(-12.,5.7,18.).lerp(Vector3(-6.85,3.7,13.2),move)
	_frame(p+offset,p+Vector3(1.,.79,-2.),43.)

func _homecoming(move:float,t:float) -> void:
	var solitary:bool=host.quest.ledger.previous==0
	var aim:=Vector3(-20,2.5,8.) if solitary else Vector3(0.,2.1,-1.1)
	var eye:=Vector3(-35.,5.,20.).lerp(Vector3(-33.,6.,17.),move) if solitary else Vector3(-3.1,8.8,12.3).lerp(Vector3(-1.3,6.1,8.4),move)
	_frame(eye,aim,49.)
	for i in host.parade.size():
		var item:MeshInstance3D=host.parade[i]
		var a:float=i*2.39996
		var dist:float=3.2+2.7*(i%4)
		var phase:=fposmod((.5 if reduced else t)+.119*i,1.)
		var extent:=(.74+.42*sin(phase*PI))*(.1+.9*smoothstep(0.,.09,phase)*(1.-smoothstep(.88,1.,phase)))
		item.show()
		item.position=aim+Vector3(cos(a)*dist,1.45+phase*6.2,sin(a)*dist)
		item.rotation.z=sin(phase*TAU+i)*.18
		item.scale=Vector3.ONE*extent
		item.material_override.emission_energy_multiplier=1.9

func finish() -> void:
	if not visible:return
	hide()
	game.journal.visible=prior_stamps
	_clear_stage()
	var water:ShaderMaterial=game.weather.water_materials[0]
	water.set_shader_parameter("wake",wake)
	water.set_shader_parameter("thrust",thrust)
	for item in host.parade:item.material_override.emission_energy_multiplier=1.84
	host.parade[0].material_override.emission=Color("#5ce5e0")
