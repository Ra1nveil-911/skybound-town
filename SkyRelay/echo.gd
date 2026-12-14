extends Node3D

# Saved milestones are independent of the camera, craft and current challenge clock.
enum Step { IDLE, BOOK, SURVEY, PREPARE, MAIL, LAND, HEAR, COMPLETE }
const NAMES := ["西林", "初雪峰"]
const POSTS := ["西林收信台", "苍月瀑布"]
const TITLES := ["初雪峰的回声", "找山谷书屋的旧航图", "校准两座望远镜", "装好两封折翼信", "给山间邮台投信", "带着回声返航", "听一封迟到的信", "山风里的回信"]
const TIMELIMIT := 52.0
const SCOPE_REACH := 3.18
const FLIGHT_HEIGHT := 67.0
const LANTERNS := [Vector3(-2,4,6), Vector3(20,3.3,5)]
const HELP := [
	"米拉从灯塔的录音里，听到山上有人在敲门。",
	"从南门往住宅区走，橘窗咖啡馆西南有一间山谷书屋。进屋翻开柜台上的旧航图。",
	"机场北侧小路通往两座观景台。用黄铜镜筒寻找会呼吸的星光，先去哪一处都行。",
	"图纸已经拼齐。两间山邮亭一西一东，等待第一班回信。",
	"从柳树机场起飞，爬升到海拔 67 米。接近邮台，等飞行提示变成可投递再放飞折翼信。",
	"两座邮台都回了信。安全降落在跑道上，录音才会从机载电台转入回声筒。",
	"去回信灯旁打开铜筒。没有挂过灯的话，就去柳树机场的红邮筒。",
	"那一夜，满山的灯都亮了。"
]
var game
var data:Dictionary
var step:int:
	get:return int(data.get("step",0))
var tracking:bool:
	get:return step>Step.IDLE and step<Step.COMPLETE and data.get("follow",false)
var plates:int:
	get:return int(data.get("plates",0))
var posted:int:
	get:return int(data.get("posted",0))
var express:bool:
	get:return data.get("express",false)
var active_clock:=false
var seconds:=0.0
var which_scope:=-1
var signals:Array[MeshInstance3D]=[]
var wings:Array[Node3D]=[]
var posts:Array[Node3D]=[]
var bulbs:Array[MeshInstance3D]=[]
var times:=[-1.0,-1.0]
var from:=[Vector3.ZERO,Vector3.ZERO]
var seal:Node3D
var elapsed:=0.0
var last_rang:=-1
var finale:Array[Node3D]=[]
var celebration:=0.0
var chime:=0
var saved_hour:=-1.0
var cinema:=Camera3D.new()
var post_art:Node3D


func setup(host) -> void:
	game=host
	name="EchoPost"
	data=game.journal.echo
	data.step=clampi(int(data.get("step",0)),0,Step.COMPLETE)
	data.plates=clampi(int(data.get("plates",0)),0,3)
	data.posted=clampi(int(data.get("posted",0)),0,3)
	data.last=clampi(int(data.get("last",-1)),-1,1)
	if step==Step.SURVEY and plates==3:data.step=Step.PREPARE
	if step==Step.MAIL and posted==3:data.step=Step.LAND
	if step==Step.MAIL and posted!=0:data.express=false
	if game.gale.tracking:data.follow=false
	add_child(cinema)
	cinema.name="NightMail"
	cinema.fov=48
	post_art=game.island.load_art("res://assets/echo_post.glb")
	seal=post_art.get_node("EchoSeal")
	seal.position=game.rooms.ORIGIN+Vector3(1.39,1.05,-1.42)
	seal.scale=Vector3.ONE*.86
	for i in 2:
		var post:Node3D=post_art.get_node("Relay%d"%i)
		var bulb:MeshInstance3D=post_art.get_node("Signal%d"%i)
		posts.append(post)
		bulbs.append(bulb)
		var ray:=PhysicsRayQueryParameters3D.create(Vector3(-92,42,-51) if i==0 else Vector3(48,42,-91),Vector3(-92,-12,-51) if i==0 else Vector3(48,-12,-91),1)
		var floor_hit:=get_world_3d().direct_space_state.intersect_ray(ray)
		post.position=floor_hit.position if floor_hit else Vector3(-92,15,-51) if i==0 else Vector3(48,9,-91)
		bulb.position=post.position
		post.rotation.y=-.16 if i==0 else .34
		var light:MeshInstance3D=bulb.duplicate()
		add_child(light)
		light.material_override=bulb.material_override.duplicate()
		light.scale=Vector3.ONE*1.48
		light.position=LANTERNS[i]-Vector3.UP*2.86
		light.material_override.emission_enabled=true
		light.material_override.emission=Color("#ffdb6e") if i==0 else Color("#84ffe3")
		signals.append(light)
		bulb.material_override.emission_enabled=true
		bulb.material_override.emission=light.material_override.emission
		var wing:Node3D=post_art.get_node("WingPost") if i==0 else wings[0].duplicate()
		if i==1:add_child(wing)
		wing.hide()
		wings.append(wing)
	for i in 9:
		var letter:Node3D=wings[0].duplicate()
		add_child(letter)
		letter.scale=Vector3.ONE*(.65+.155*(i%3))
		finale.append(letter)
	refresh()


func refresh() -> void:
	for i in 2:
		signals[i].hide()
		bulbs[i].material_override.emission_energy_multiplier=2.2 if posted & (1<<i) or data.last>=0 else .05
	seal.visible=data.last>=0 and game.rooms.inside==7


func _save() -> void:
	refresh()
	game.journal.save_progress()


func start() -> void:
	if step in [Step.IDLE,Step.COMPLETE]:
		data.step=Step.BOOK
		data.plates=0
		data.posted=0
		data.express=false
		data.fast=false
		data.time=0.0
		data.first=-1
		data.route=-1
	data.follow=true
	game.journal.selected=-1
	_save()


func untrack() -> void:
	if not tracking:return
	data.follow=false
	stop_flight()
	_save()


func stop_flight() -> void:
	if step==Step.MAIL and posted!=0:data.express=false
	active_clock=false
	seconds=0
	last_rang=-1
	for i in 2:
		wings[i].hide()
		times[i]=-1.0


func counter(index:int) -> bool:
	if not tracking or step!=Step.BOOK or index!=7:return false
	data.step=Step.SURVEY
	_save()
	game.hud.open_echo("book")
	return true


func station(i:int) -> Node3D:
	return game.story.art.get_node("Telescope%d"%i)


func objective() -> String:
	if step==Step.SURVEY and plates!=0:return "校准"+NAMES[0 if plates==2 else 1]+"望远镜"
	if step==Step.LAND and not game.plane.airborne:return "短飞一圈再降落"
	return TITLES[step]


func detail() -> String:
	if step==Step.SURVEY:return "观测底片   %d / 2"%int(plates!=0)
	if step in [Step.MAIL,Step.LAND]:
		return ("限时邮班" if express else "普通邮班")+"   ·   已送达 %d / 2"%(int(bool(posted&1))+int(bool(posted&2)))
	return "初雪峰的回声    ·    山间邮路"


func receiver() -> Array:
	var first=game.story
	var home:=int(data.get("route",-1))
	if home in [0,1]:return [first.PLACES[home]+"的灯架",first.lamps[home].position]
	return ["机场红邮筒",first.mailbox.position]


func destination(i:int) -> Vector3:
	var point:Vector3=posts[i].position
	point.y=FLIGHT_HEIGHT
	return point


func nearest(origin:Vector3,air:bool) -> int:
	var mask:=posted if air else plates
	if mask!=0:return 1 if mask&1 else 0
	var a:=destination(0) if air else station(0).position
	var b:=destination(1) if air else station(1).position
	return 0 if origin.distance_squared_to(a)<origin.distance_squared_to(b) else 1


func target(p:Vector3) -> Array:
	if not tracking:return []
	if game.boats.active:return ["原泊位",game.boats.DOCK[game.boats.selected]]
	if game.flying and step!=Step.MAIL:return ["柳树机场",game.plane.PARK]
	match step:
		Step.BOOK:return ["山谷书屋",game.rooms.ENTRY[7]]
		Step.SURVEY:
			var i:=nearest(p,false)
			return [NAMES[i]+"望远镜",station(i).position]
		Step.PREPARE:return ["红邮筒",game.story.mailbox.position]
		Step.MAIL:
			if not game.flying:return ["云雀号",game.plane.position]
			var i:=nearest(p,true)
			return [POSTS[i],destination(i)]
		Step.LAND:return ["云雀号",game.plane.position]
		Step.HEAR:return receiver()
	return []


func prompt(p:Vector3) -> String:
	if not tracking:return ""
	if step==Step.SURVEY:
		for i in 2:
			if not (plates & (1<<i)) and p.distance_to(station(i).position)<SCOPE_REACH:
				which_scope=i
				return "校准"+NAMES[i]+"望远镜"
	if step==Step.PREPARE and p.distance_to(game.story.mailbox.position)<2.6:return "装载折翼信"
	if step==Step.HEAR and p.distance_to(receiver()[1])<3.12:return "打开回声筒"
	return ""


func examine() -> bool:
	if prompt(game.player.position).is_empty():return false
	game.hud.open_echo({Step.SURVEY:"scope",Step.PREPARE:"prepare",Step.HEAR:"recipient"}[step])
	return true


func expose(i:int) -> void:
	if not tracking or step!=Step.SURVEY or i!=which_scope or plates & (1<<i):return
	if game.player.position.distance_to(station(i).position)>=SCOPE_REACH:return
	data.plates=plates | (1<<i)
	if plates==3:data.step=Step.PREPARE
	game.story.lookout=i
	game.story.read_margin()
	game.sound.effect("stamp",1.15)
	_save()
	game.hud.open_echo("plate")


func pack(timed:bool) -> void:
	if not tracking or step!=Step.PREPARE:return
	data.express=timed
	data.step=Step.MAIL
	stop_flight()
	_save()


func took_off() -> void:
	if not tracking or step!=Step.MAIL:return
	if express and posted==0:
		active_clock=true
		seconds=TIMELIMIT
		last_rang=6


func landed() -> void:
	if not tracking:return
	stop_flight()
	if step==Step.LAND:
		data.step=Step.HEAR
		data.route=game.story.completed_home()
		_save()


func can_send() -> bool:
	var plane=game.plane
	if not tracking or step!=Step.MAIL or not game.flying or not plane.airborne:return false
	if plane.guidance!=plane.Guidance.MANUAL:return false
	var delta:Vector3=destination(nearest(plane.position,true))-plane.position
	var span:=Vector2(delta.x,delta.z).length()
	return span<=(31 if express else 41) and absf(delta.y)<=(14 if express else 22)


func flight_message() -> String:
	if step==Step.LAND:return "两封已送达   ·   返航降落"
	if not game.plane.airborne:return "起飞后转向北方"
	if can_send():return "折翼信已就绪"
	var height:float=FLIGHT_HEIGHT-game.plane.position.y
	var change:="爬升" if height>0 else "下降"
	if absf(height)>10:return change+" %d 米   ·   注意山脊"%roundi(absf(height))
	return "海拔合适   ·   靠近邮台"


func send() -> void:
	if not can_send():
		game._note("等翼灯亮起再投递，信件仍在邮袋里。")
		return
	var i:=nearest(game.plane.position,true)
	data.posted=posted | (1<<i)
	from[i]=game.plane.position+Vector3.UP*.75+game.plane.basis.x*1.85
	times[i]=0.0
	wings[i].position=from[i]
	wings[i].show()
	if posted==3:
		data.step=Step.LAND
		data.fast=active_clock
		if active_clock:
			data.time=TIMELIMIT-seconds
			data.best=minf(float(data.get("best",INF)),data.time)
		active_clock=false
	else:data.first=i
	game.sound.effect("stamp",1.19)
	_save()
	game._note("两封信都飞进了灯里。带着录音安全着陆吧。" if posted==3 else POSTS[i]+"已签收，下一封送到"+POSTS[1-i]+"。")


func finish(which:int) -> void:
	if not tracking or step!=Step.HEAR or which not in [0,1]:return
	data.last=which
	data.endings=int(data.get("endings",0)) | (1<<which)
	data.finishes=int(data.get("finishes",0))+1
	data.step=Step.COMPLETE
	data.follow=false
	_save()
	game.sound.effect("stamp",.92)
	game.hud.open_echo("finish")


func stage_finale() -> void:
	celebration=0
	chime=0
	saved_hour=game.weather.hour
	game.weather.hour=18.47
	game.weather.advance(0)
	cinema.make_current()
	for i in finale.size():finale[i].visible=data.last==1 or i<2
	animate_finale(0)


func close_finale() -> void:
	if saved_hour<0:return
	game.weather.hour=saved_hour
	game.weather.advance(0)
	saved_hour=-1.0
	for wing in finale:wing.hide()


func animate_finale(delta:float) -> void:
	if not cinema.current:return
	celebration+=delta
	if chime<3 and celebration>=.32+.64*chime:
		game.sound.effect("bell%d"%[1,2,0][chime],1.06 if data.last==1 else .88)
		chime+=1
	var t:=0.0 if game.plane.reduced_motion else celebration
	var broadcast:bool=data.last==1
	var focus:Vector3=Vector3(-2,4,.5) if broadcast else receiver()[1]+Vector3.UP*3
	var offset:=Vector3(-4,10.5,18.4) if broadcast else Vector3(2,8.8,13.4)
	cinema.position=focus+offset.rotated(Vector3.UP,.17*sin(t*.23))
	cinema.look_at(focus+Vector3(8.4 if broadcast else 6.4,1.1,0))
	var count:=9 if broadcast else 2
	for i in count:
		var angle:=TAU*i/count+t*.37
		var item:=finale[i]
		item.position=focus+Vector3((5.3 if broadcast else 2.8)*sin(angle),3.1+sin(angle*2+i*.44),3.3*cos(angle))
		item.rotation=Vector3(.18*sin(angle),angle-PI/2,.25*cos(angle))


func reaction(index:int) -> Array:
	if step!=Step.COMPLETE or game.story.stage not in [game.story.Stage.SEALED,game.story.Stage.COMPLETE]:return []
	if index==0:
		return ["我第一次握住操纵杆的时候，把第三下敲得好轻。","姐姐马上也敲了三下。原来不用喊得很响，她也能听见。"] if data.last==0 else ["从天上看，小镇的灯一盏接一盏，像有人在地上缝了一条金线。","我把那条线画进了明天的航图。现在，该我给别人带路了。"]
	if index==3:
		return ["今晚换我坐在后排，伊诺居然还记得给我留一条围巾。","你送来的两封信，我把它们夹在同一本书里了。"] if data.last==0 else ["他飞过来那会儿，我把旅馆所有空房的灯都打开了。","有人以为我忘了关灯，其实是在给我弟弟写回信。"]
	if index==4 and data.last==1:return ["那晚湖里挤满了星星，船头的铃也响了三回。","我跟伊诺约好了，下回他飞夜航，我就在水面上给他画个圈。"]
	return []


func advance(delta:float) -> void:
	elapsed+=delta
	seal.visible=data.last>=0 and game.rooms.inside==7
	for i in 2:
		if signals[i].visible:
			signals[i].material_override.emission_energy_multiplier=2.4+sin(elapsed*3.1)
		if times[i]<0:continue
		times[i]+=delta
		var t:=clampf(times[i]/2.7,0,1)
		var dest:=posts[i].position+Vector3.UP*2.65
		var pos:Vector3=from[i].lerp(dest,t)+Vector3(3.2*sin(t*TAU),sin(t*PI)*4,0)
		if wings[i].position.distance_to(pos)>.01:wings[i].look_at(pos)
		wings[i].position=pos
		if t>=1:
			wings[i].hide()
			times[i]=-1.0
	if not active_clock:return
	if not game.flying or not game.plane.airborne:
		stop_flight()
		return
	seconds=maxf(0.0,seconds-delta)
	if ceili(seconds)<last_rang:
		last_rang=ceili(seconds)
		game.sound.effect("hover",1.22)
	if seconds<=0:
		active_clock=false
		game.hud.open_echo("retry")


func retry(restart:bool) -> void:
	if step!=Step.MAIL or not tracking:return
	if restart:
		data.posted=0
		data.first=-1
		game.plane.park()
	else:data.express=false
	stop_flight()
	_save()


func lines(index:int) -> Array:
	return [
		["我姐第一次飞夜航，我躲在邮筒后面数了整整两百下。","她说过会回我三声。我只听到两声，后来就再没响过。"],
		["山谷书屋收着一张飞行员的旧航图，四角各沾了一粒面包屑。","要是碰见伊诺，别告诉他。我把他等到睡着的样子画在图背面了。"],
		["我给黄铜镜筒缠过两条缎带，一条在西林，另一条在初雪峰。","一个镜头对着广场，一个对着湖。把光留在正中间，你就知道它们在看什么了。"],
		["十年前，机舱里那只录音筒坏了。我只来得及喊一声伊诺。","要是山里还藏着下半句，能替我把它带回来吗？"],
		["邮船带回的两封信迟了十年。纸晾干后竟然长出了翅膀。","西林和苍月瀑布各有一座旧邮台。你从高处经过，信就能自己飞回去。"]
	][index]
