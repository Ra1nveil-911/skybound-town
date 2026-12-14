extends Node3D

# Only safe milestones enter the save. A timed trip always starts at its berth.
enum Step { IDLE, CLOCK, KIT, CASE, HARBOR, SKY, LAND, SIGNAL, COMPLETE }
const CREW := ["领航员米拉", "守灯人翡恩"]
const DRIFT := [Vector3(-3,-3,292), Vector3(141,-3,337)]
const SEA_SECONDS := 104
const EXTRA_TIME := 18
const EDDIES := [Vector3(48,-3,228), Vector3(71,-3,302), Vector3(115,-3,237)]
const GATES := [Vector3(-41,31,105),Vector3(37,42,160),Vector3(115,51,98)]
const HEADINGS := [Vector3.BACK,Vector3(.986,0,.17),Vector3(.78,0,-.626)]
const SUPPLIES := ["保温面包","防潮花蜡"]
const TITLES := ["暴风眼里的灯塔","去管理处接听求救","备一份救援补给","湖心的漂流箱","南港救援","穿越三道风门","返回柳树机场","去机库点亮灯塔","海岬又亮了"]
const NOTES := [
	"两名夜航员失联。蓝顶管理处的报时钟里传出断续的敲击声。",
	"从广场北面走上石阶，进蓝顶管理处，在钟盘前接通应急发条机。",
	"只能带一份。面包房的保温面包能多争取 18 秒。花房的防潮花蜡能让船舵抵御旋流。",
	"从花房向东走上木码头，驾驶柳叶号。驶出栈桥再向左转，靠近漂流箱后刹停打捞。把箱子带回原泊位。",
	"到南港长栈桥尽头登艇。米拉在西南外海，翡恩在东南风浪带。离港开始计时，绕开红圈，循金灯减速救人，再回到原泊位。",
	"到机场驾驶云雀号。离地开始计时。第一道风门正对跑道，再向左飞过南港，最后朝灯塔爬升。留意横风。",
	"三盏信号灯已经同步。安全降落在柳树机场，把信号带到机库。返航辅助可接手进场。",
	"停稳后下机，走到停机坪西北侧的木机库，在工作台前发出最后一道灯语。",
	"灯塔的守夜簿多了你的名字。你可以重走这条航线，尝试另一种补给和灯语。"
]
const LAST_WATCH:=Vector3(120,-3,174)
const AFTER_TITLE:=["两杯热可可","到咖啡馆取外带单","把可可送到停潮酒馆","找回翡恩的手提灯","把灯带回南港","把手提灯送回酒馆","橘窗下的灯"]
const AFTER_NOTES:=[
	"退潮后，米拉订了两杯热可可。橘窗咖啡馆一直留着那张单子。",
	"沿南门外的石路走到住宅区。去橘窗咖啡馆，取走柜台上两杯热可可。",
	"沿东南方向的小路过石桥，再往南走。把热可可送到南港坡上的停潮酒馆。",
	"退休纪念灯落在海里了。驾驶海燕号从南港出发，出港后向东，寻找海岬南面的金灯。",
	"把手提灯带回原泊位。风平浪静，慢慢开，别让海水再浇到它。",
	"回到停潮酒馆，把手提灯交还给翡恩。",
	"翡恩把手提灯留在吧台上。从此，晚归的人只要推开酒馆的门，就能看见一盏小小的海岬灯塔。"
]
var watch_light:Node3D
var coda:int:
	get:return int(data.get("coda",0))
var after:bool:
	get:return step==Step.COMPLETE and coda>0 and coda<6
var game
var data := {}
var step: int:
	get: return int(data.get("step",Step.IDLE))
var kit: int:
	get: return int(data.get("kit",-1))
var tracking: bool:
	get: return ((step>Step.IDLE and step<Step.COMPLETE) or after) and data.get("follow",false)
var running := false
var remaining := 0.0
var duration := 0.0
var clock := 0.0
var carried := false
var saved := 0
var gate := 0
var blocked := 0.0
var turbulence := false
var last_point := Vector3.ZERO
var error := ""
var case_prop: Node3D
var people: Array[Node3D] = []
var swirls: Array[Node3D] = []
var arches: Array[Node3D] = []
var buoys: Array[Node3D] = []
var flares: Array[Node3D] = []
var last_warning := 0
var side := 0


func setup(host) -> void:
	game=host
	name="Gale"
	data=game.journal.gale
	side=clampi(int(data.get("side",0)),0,1)
	data.step=clampi(int(data.get("step",0)),0,Step.COMPLETE)
	data.kit=clampi(int(data.get("kit",-1)),-1,1)
	if step==Step.LAND:data.step=Step.SKY
	if step>=Step.CASE and kit<0:data.kit=0
	data.coda=clampi(int(data.get("coda",0)),0,6)
	watch_light=game.boats.art.get_node("WatchLight")
	_light(watch_light,Color("#ffbf51"),.73)
	case_prop=game.boats.art.get_node("CaseFloat")
	_light(case_prop,Color("#f9ba54"),.37)
	for i in 2:
		var person:=_prop("Drifter",DRIFT[i])
		person.rotation.y=PI
		if i==1:
			person.material_override=person.material_override.duplicate()
			person.material_override.albedo_color=Color(.82,.89,1.36)
		people.append(person)
		var flare:=_prop("Buoy",DRIFT[i]+Vector3(3,0,1))
		_light(flare,Color("#ffc75d"),.18)
		flares.append(flare)
	for i in 3:
		var arch:=_prop("WindArch",GATES[i])
		arch.rotation.y=atan2(HEADINGS[i].x,HEADINGS[i].z)
		_light(arch,Color("#ffb93f"),.63)
		arches.append(arch)
		swirls.append(_prop("Wreath",EDDIES[i]))
		var buoy:=_prop("Buoy",EDDIES[i])
		_light(buoy,Color("#ff4122"),.45)
		buoys.append(buoy)
	_refresh()


func _light(item:MeshInstance3D,color:Color,strength:float) -> void:
	var paint:StandardMaterial3D=item.material_override.duplicate()
	paint.emission_enabled=true
	paint.emission=color
	paint.emission_energy_multiplier=strength
	item.material_override=paint


func _prop(key:String,at:Vector3) -> MeshInstance3D:
	var obj:MeshInstance3D=game.boats.art.get_node(key).duplicate()
	add_child(obj)
	obj.position=at
	return obj


func _refresh() -> void:
	watch_light.visible=(tracking and after and coda==3) or coda==6
	if coda==6:
		watch_light.position=game.rooms.ORIGIN+Vector3(-1.542,1.04,-1.424)
		watch_light.scale=Vector3.ONE*.91
		watch_light.material_override.emission_energy_multiplier=.29
	else:
		watch_light.position=LAST_WATCH
		watch_light.scale=Vector3.ONE*1.64
	case_prop.visible=tracking and step==Step.CASE and not carried
	for i in 2:
		people[i].visible=tracking and step==Step.HARBOR and not (saved & (1<<i))
		flares[i].visible=people[i].visible
	for i in 3:
		arches[i].visible=tracking and step==Step.SKY and i==gate
		swirls[i].visible=tracking and step==Step.HARBOR
		buoys[i].visible=swirls[i].visible
	game.weather.rescue_light=int(data.get("ending",-1))


func _save() -> void:
	_refresh()
	game.journal.save_progress()


func _set_stage(value:int) -> void:
	data.step=value
	_save()


func afterword() -> void:
	if step!=Step.COMPLETE or coda==6:return
	game.lantern.untrack()
	game.echo.untrack()
	data.coda=maxi(coda,1)
	data.follow=true
	_save()


func start() -> void:
	if step==Step.IDLE or step==Step.COMPLETE:
		data.kit=-1
		data.step=Step.CLOCK
		data.sea=0.0
		data.air=0.0
		data.retries=0
	data.follow=true
	_save()


func untrack() -> void:
	if not tracking:return
	cancel_trip()
	data.follow=false
	_save()


func cancel_trip() -> void:
	running=false
	remaining=0
	saved=0
	gate=0
	carried=false
	turbulence=false
	blocked=0
	game.boats.shift=0
	game.plane.crosswind=0
	if step==Step.LAND:data.step=Step.SKY
	_save()


func transfer() -> void:
	if game.flying or game.boats.active or game.rooms.inside>=0:return
	if step==Step.HARBOR:
		game.player.reset_to(Vector3(65,.53,145.3),PI)
	elif step==Step.SKY:
		game.player.reset_to(game.START,game.START_HEADING)
	game.player._update_view()


func counter(index:int) -> bool:
	if game.echo.tracking or game.lantern.tracking:return false
	if step==Step.COMPLETE and index==13 and coda in [0,1]:
		data.coda=2
		data.follow=true
		_save()
		game.hud.open_gale("cups")
		return true
	if step==Step.COMPLETE and index==14 and coda in [2,5]:
		data.coda=3 if coda==2 else 6
		data.follow=coda!=6
		_save()
		game.hud.open_gale("missing" if coda==3 else "gift")
		return true
	if not tracking:return false
	match step:
		Step.CLOCK:
			if index!=1:return false
			_set_stage(Step.KIT)
			game.hud.open_gale("dispatch")
		Step.KIT,Step.CASE:
			if index not in [0,2]:return false
			data.kit=0 if index==0 else 1
			_set_stage(Step.CASE)
			game._note("带上"+SUPPLIES[kit]+"，去花房东面的木码头。")
		Step.SIGNAL:
			if index!=5:return false
			game.hud.open_gale("signal")
		_:return false
	game.sound.effect("bell1")
	return true


func objective() -> String:
	if after:return AFTER_TITLE[coda]
	if step==Step.CASE and carried:return "把漂流箱带回码头"
	if step==Step.HARBOR and running:
		return "送两人回南港" if saved==3 else "海上搜救    %d / 2"%int(saved!=0)
	if step==Step.SKY and running:return "穿越风门    %d / 3"%gate
	return TITLES[step]


func target(point:Vector3) -> Array:
	if not tracking:return []
	var door=game.rooms.ENTRY
	var b=game.boats
	if after:
		match coda:
			1:return ["橘窗咖啡馆",door[13]]
			2,5:return ["停潮酒馆",door[14]]
			3,4:
				if b.selected!=1:return ["南港海燕号",b.BOARD[1]]
				if coda==4:return ["南港泊位",b.DOCK[1]]
				if point.z<165:return ["直行出港",Vector3(70,-3,167)]
				return ["纪念灯",LAST_WATCH]
	match step:
		Step.CLOCK:return ["蓝顶管理处",door[1]]
		Step.KIT:
			var index:=0 if side==0 else 2
			return [game.rooms.LABELS[index],door[index]]
		Step.CASE:
			if b.selected!=0:return ["湖畔木码头",b.BOARD[0]]
			return ["原泊位",b.DOCK[0]] if carried else ["漂流箱",case_prop.position]
		Step.HARBOR:
			if b.selected!=1:
				if point.z<28 and point.x<31:return ["南门",Vector3(-3,.12,28)]
				if point.z<111:return ["南港石路",Vector3(65,.4,116.8)]
				if point.z<146:return ["栈桥尽头",Vector3(65,.4,146.2)]
				return ["海燕救援艇",b.BOARD[1]]
			if saved==3:
				return ["泊位外侧",Vector3(70,-3,166)] if point.z>170 else ["原泊位",b.DOCK[1]]
			if point.z<165:return ["直行出港",Vector3(70,-3,167)]
			var i:=closest_person(point)
			return [CREW[i],people[i].position]
		Step.SKY:
			if not game.flying:return ["云雀号",game.plane.position]
			return ["风门 %d"%(gate+1),GATES[gate]]
		Step.LAND:return ["柳树机场",Vector3(-41,0,41)]
		Step.SIGNAL:return ["飞行机库",door[5]]
	return []


func closest_person(p:Vector3) -> int:
	if saved==1:return 1
	if saved==2:return 0
	return 1 if p.distance_squared_to(people[1].position)<p.distance_squared_to(people[0].position) else 0


func _timer(seconds:float) -> void:
	running=true
	duration=seconds
	remaining=seconds
	last_warning=12
	game.sound.effect("bell0")


func took_off() -> void:
	if tracking and step==Step.SKY:
		last_point=game.plane.position
		gate=0
		_timer(46)
		_refresh()


func landed() -> void:
	if not tracking:return
	if step==Step.LAND:
		_set_stage(Step.SIGNAL)
	elif step==Step.SKY and running:
		fail_trip("尚有风门没有点亮，信号无法送达。")


static func crossed(a:Vector3,b:Vector3,index:int) -> bool:
	var n:Vector3=HEADINGS[index]
	var before:=n.dot(a-GATES[index])
	var after:=n.dot(b-GATES[index])
	if before*after>0 or absf(after-before)<.00001:return false
	var hit:=a.lerp(b,before/(before-after))
	return hit.distance_squared_to(GATES[index])<14.0*14.0


func _flight() -> void:
	var plane=game.plane
	if plane.last_impact>0 and (running or step==Step.LAND):
		fail_trip("飞机已由救援队拖回。再试一次，经过灯塔时保持高度。")
		return
	if not running:return
	plane.crosswind=sin(clock*1.36)*2.3 if gate>0 else sin(clock)*.82
	var now:Vector3=plane.position
	if plane.airborne and plane.guidance==plane.Guidance.MANUAL and crossed(last_point,now,gate):
		game.sound.effect("bell%d"%gate)
		gate+=1
		if gate==3:
			running=false
			plane.crosswind=0
			data.air=duration-remaining
			_set_stage(Step.LAND)
			game._note("米拉  ·  三道灯语接上了！现在可以返航。")
		else:
			game._note(["","米拉  ·  向左转，下一盏在南港上空。","翡恩  ·  看到海岬了吗？最后一道风门在塔顶！"][gate])
			_refresh()
	last_point=now


func _ocean(delta:float) -> void:
	var b=game.boats
	var p:Vector3=b.helm.position
	if not running:
		if p.distance_to(b.DOCK[1])<2.55:return
		_timer(SEA_SECONDS+(EXTRA_TIME if kit==0 else 0))
		game._note("米拉  ·  我在西南，翡恩在东南！跟着两盏金灯走。")
	blocked=maxf(0,blocked-delta)
	b.shift=0
	turbulence=false
	for i in 3:
		var d:float=p.distance_to(EDDIES[i])
		if d>=9.4:continue
		turbulence=true
		if kit==1:break
		b.shift=(-1 if i==1 else 1)*minf(1.95,9.4-d)
		b.speed=move_toward(b.speed,0,delta*minf(3.4,absf(b.speed)*.73))
		if blocked<=0:
			blocked=3.1
			remaining-=4
			game.sound.effect("bell0",.56)
			game._note("卷入旋流，损失 4 秒！转向外侧脱离。")
		break


func boat_prompt() -> String:
	if not tracking:return ""
	var b=game.boats
	if after and coda==3 and b.selected==1 and b.helm.position.distance_to(LAST_WATCH)<5.9:
		return "E  拾起手提灯" if absf(b.speed)<2.0 else "减速，靠近手提灯"
	if step==Step.CASE and b.selected==0 and not carried:
		if b.helm.position.distance_to(case_prop.position)<2.86:
			return "E  打捞漂流箱" if absf(b.speed)<.83 else "放慢船速，准备打捞"
	if step==Step.HARBOR and b.selected==1 and running:
		if b.casting_off or b.helm.position.length()>b.OFFSHORE_LIMIT-12.:return ""
		if saved!=3:
			var i:=closest_person(b.helm.position)
			if b.helm.position.distance_to(people[i].position)<5.45:
				return "E  拉起"+CREW[i] if absf(b.speed)<2.22 else "减速，接近"+CREW[i]
		if b.dockable():return "F  靠岸交接" if saved==3 else "搜救尚未完成"
		return "花蜡稳住了船舵" if turbulence and kit==1 else "避开红色旋流"
	return ""


func pickup() -> void:
	var b=game.boats
	if not boat_prompt().begins_with("E  "):return
	game.sound.effect("stamp",.85)
	if after and coda==3:
		data.coda=4
		_save()
		game._note("玻璃上刻着两道小小的月牙。把灯带回南港。")
	elif step==Step.CASE:
		carried=true
		game._note("箱里有两张夜航证，背面钉着一枚南港船票。回到木码头。")
	elif step==Step.HARBOR:
		var i:=closest_person(b.helm.position)
		saved|=1<<i
		if saved!=3:data.first=i
		game._note(["米拉  ·  翡恩还在东边！他把唯一的信号灯留给了我。","翡恩  ·  米拉在西边，循着她的金灯去！"][i] if saved!=3 else "两人都上船了！返回南港，在坡道旁停稳靠岸。")
	_refresh()


func docking(berth:int) -> void:
	if not tracking:return
	if after and berth==1 and coda==4:
		data.coda=5
		_save()
		game._note("米拉在停潮酒馆等你。")
	elif berth==0 and step==Step.CASE and carried:
		carried=false
		_set_stage(Step.HARBOR)
		game.hud.open_gale("harbor")
	elif berth==1 and step==Step.HARBOR and running and saved==3:
		data.sea=duration-remaining
		running=false
		game.boats.shift=0
		_set_stage(Step.SKY)
		game.hud.open_gale("sky")


func fail_trip(reason:String) -> void:
	error=reason
	data.retries=int(data.get("retries",0))+1
	cancel_trip()
	game.sound.effect("bell0",.53)
	game.hud.open_gale("retry")


func retry(continue_now:bool) -> void:
	if step==Step.HARBOR:
		game.boats.reset()
		if not continue_now:game.boats.leave(true)
	elif step==Step.SKY:
		game.plane.park()
		game.plane.last_impact=0
	if not continue_now:untrack()
	game.remaining=0


func choose(which:int) -> void:
	if step!=Step.SIGNAL:return
	data.ending=which
	data.follow=false
	data.total=data.sea+data.air
	if not data.has("offshore_best") and data.has("best"):
		data.coastal_best = data.best
	data.offshore_best = minf(float(data.get("offshore_best",INF)),data.total)
	data.best = data.offshore_best
	data.finishes=int(data.get("finishes",0))+1
	_set_stage(Step.COMPLETE)
	game.sound.effect("stamp")
	game.hud.open_gale("epilogue")


func advance(delta:float) -> void:
	clock+=delta
	var storm:=0.0
	if tracking and step in [Step.HARBOR,Step.SKY,Step.LAND]:
		storm=1.0 if running else .39
	if game.rooms.inside>=0:storm=0
	game.weather.storm=move_toward(game.weather.storm,storm,delta*.48)
	if coda==6:watch_light.visible=game.rooms.inside==14
	if not tracking:return
	if after and coda==3:
		watch_light.position.y=-2.86+.113*sin(clock*1.79)
		watch_light.rotation.y=sin(clock*.39)
		watch_light.material_override.emission_energy_multiplier=1.3+.68*sin(clock*2.7)
	if step==Step.CASE:
		case_prop.position=Vector3(20.72+.47*sin(clock*.84),.193+.031*cos(3*clock),4.28+.52*cos(clock*.63))
		case_prop.rotation.y=clock*.54
	if step==Step.HARBOR:
		for i in 2:
			var pos:Vector3=DRIFT[i]+Vector3(1.28*sin(.55*clock+i),0,1.13*cos(.58*clock+i))
			pos.y+=game.weather.swell(pos)
			people[i].position=pos
			flares[i].position=pos+Vector3(2.65,0,1)
			if game.boats.selected==1:
				var difference:Vector3=game.boats.helm.position-pos
				people[i].rotation.y=atan2(difference.x,difference.z)
			flares[i].material_override.emission_energy_multiplier=1.6+4.4*pow(.5+.5*sin(clock*4+i),4)
			flares[i].scale=Vector3.ONE*1.48
		for i in 3:
			swirls[i].rotation.y=clock*(.97 if i!=1 else -1.09)
			buoys[i].position.y=-3+game.weather.swell(EDDIES[i])
			swirls[i].position.y=buoys[i].position.y+.14
		if game.boats.selected==1:_ocean(delta)
	elif step in [Step.SKY,Step.LAND] and game.flying:
		_flight()
	if not running:return
	remaining=maxf(0,remaining-delta)
	if remaining<last_warning:
		last_warning=ceili(remaining)-1
		game.sound.effect("hover",.81 if last_warning>4 else 1.31)
	if remaining<=0:
		fail_trip("潮水封住了南港，救援队接手了。试着绕开红圈，提前减速。" if step==Step.HARBOR else "云层合拢了。过第一道风门后向左转，留足转弯半径。")

func lines(index:int) -> Array:
	if after:
		return [["米拉来借了两只杯子，说今晚总算有人陪她坐到打烊。","橘窗咖啡馆在南门外。沿着暖黄色的灯走过去。"],
			["以前翡恩每次出航都买两块面包。现在他要陪女儿吃一顿热饭了。","她最近总在南港的酒馆里等人。"],
			["灯塔又亮了，南路的花也开了。","出镇后顺着路往左拐，橘色的窗子就在前面。"],
			["那对父女今天一起退了房。米拉坚持替爸爸拎箱子。","他们去停潮酒馆了。掌柜特意空出最靠窗的两把椅子。"],
			["刚才海面上有点金光。不是浪花，亮了又灭，灭了又亮。","离开南港往东走。靠近后，把船停稳再捞。"]][index]
	match index:
		0:return ["塔台收不到海岬的信号了。米拉最后一次报平安，说她要去接父亲换班。","云雀号替你加满了油。过第一盏灯再向左转，别一直加速，留点转弯的余地。"]
		1:return ["米拉总把面包掰成两半，留一半给她父亲。","我把救援面包放在店里了。带上它，两人能在冷水里再坚持一阵。"]
		2:return ["近海的旋流昨晚卷走了三根缆绳。我拿防潮花蜡试了试，舵轴能稳得住。","东西就在花房柜台上。要是你已经拿了面包，想换也来得及。"]
		3:return ["米拉留了间双人房，账簿上画了两颗挨着的星星。她还说要给父亲一个惊喜。","我替他们把炉火续上了。你去吧，不管多晚，我都在这里等。"]
	return ["看见湖心的铜扣箱了吗？是米拉留在我这里的备用发信机，风把它吹走了。","先往东开出栈桥，再向左转。靠近箱子收油，回来的时候对准小桥这侧。"]
