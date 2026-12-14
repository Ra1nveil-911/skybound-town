extends Node3D

enum Stage { SEALED, VOICES, CHIMES, SKY, RETURN, INN, DECISION, DELIVERY, COMPLETE }
const LOCALS := [1, 2, 4]
const NOTES := ["潮声", "炉火", "花露"]
const SCORE := [1, 2, 0]
const PLACES := ["柳树机场", "湖畔栈桥"]
const LIGHT_NAMES := ["南港风灯", "海岬风灯"]
const SIGHTLINES := [Vector3(-2,4,6),Vector3(20,3.3,5)]
const MARGINS := [
	"从前我趴在这儿数屋顶。她说蓝顶上的风向旗转过三圈，她的飞机就会出现。我每次都多数一圈。",
	"姐姐说，天黑时从上面看，湖像一只闭着的眼睛。我把小灯挂到桥上。你看，它睁开了。"
]
const WITNESS := [
	["伯特", "我放第一盘栗子面包进炉时，窗外还是黑的。那孩子总趴在玻璃上，等炉门叮一声。",
	"他管那声叫「炉火」。镇上没人比我开门早，连蔷薇也得等面包烤好才来。", "炉火响起时，全镇还在睡。"],
	["蔷薇", "是我缝的蓝花。那天伯特递给我一只热面包，纸袋一抖，露水就从花瓣上掉进了铜壶。",
	"那是「花露」的声音。你听过它，才会听到湖上第一班船的汽笛。", "花露落进铜壶时，邮船还没开。"],
	["泰德", "我认得这张票。那天有个孩子拿蓝花跟我换了它，说要去岛那边给姐姐送灯。",
	"「潮声」是离岸才敲的铃。等它响完，岸上的炉火和花香就都听不见啦。", "潮声响过，小船就离开了镇子。"]
]
const INN_LINES := [
	"这只歪歪扭扭的小翅膀……是我弟弟伊诺画的。十年前他才够得到柜台，趁我不在，把这封信塞进了旧邮筒。",
	"那年我第一次飞夜航，他怕我找不到家。信尾写着「姐姐，等我长高了，我就替你点灯。」你愿意替他挑个地方吗？"
]
var game
var data: Dictionary
var art: Node3D
var mailbox: Node3D
var instrument: Node3D
var lamps: Array[Node3D] = []
var markers: Array[Node3D] = []
var chimes: Array[Node3D] = []
var gleams: Array[OmniLight3D] = []
var camera := Camera3D.new()
var key_light := OmniLight3D.new()
var framed_page := ""
var lookout := -1
var zoomed := false
var clock := 0.0
var swinging := [0.0,0.0,0.0]
var highlighted := ""
var memory_lines := []
var performed := []
var solving := false
var last_result := ""
var stage: Stage:
	get:
		if not data.get("read",false):return Stage.SEALED
		if data.get("heard",0) != 7:return Stage.VOICES
		if not data.get("tune",false):return Stage.CHIMES
		if data.get("sky",0) != 3:return Stage.SKY
		if not data.get("returned",false):return Stage.RETURN
		if not data.get("sister",false):return Stage.INN
		if data.get("home",-1) == -1:return Stage.DECISION
		if not data.get("posted",false):return Stage.DELIVERY
		return Stage.COMPLETE


func setup(owner_game) -> void:
	game = owner_game
	name = "Letters"
	data = game.journal.letter
	data.heard = clampi(int(data.get("heard",0)),0,7)
	data.sky = clampi(int(data.get("sky",0)),0,3)
	data.home = clampi(int(data.get("home",-1)),-1,1)
	art = game.island.load_art("res://assets/letters.glb")
	mailbox = art.get_node("LetterBox")
	instrument = art.get_node("ChimeStand")
	_solid(mailbox,Vector3(.74,1.7,.62))
	_solid(instrument,Vector3(2.13,2.31,.61))
	art.get_node("SnowDeck").create_trimesh_collision()
	for i in 3:
		chimes.append(art.get_node("Chime%d" % i))
		_solid(art.get_node("Parcels%d" % i),Vector3(1.47,.85,.67))
	# Keep both meshes and the quest anchor outside the returning wing sweep.
	for part in ["Landing0","Lanterns0"]:
		art.get_node(part).position.z += 1.6
	for i in 2:
		markers.append(art.get_node("Aerostat%d" % i))
		lamps.append(art.get_node("Landing%d" % i))
		var fixture := _solid(lamps[i],Vector3(4.77 if i==0 else 4.38,1.0,.71))
		if i==0:
			for side in [-1.0,1.0]:
				_fixture_box(fixture,Vector3(side*2.36,2.04,0),Vector3(.26,2.12,.26))
			_fixture_box(fixture,Vector3(0,2.35,0),Vector3(4.72,1.1,.34))
		_solid(art.get_node("Telescope%d" % i),Vector3(.66,1.57,.61))
		for part in ["SkyLight","Lanterns"]:
			var item = art.get_node(part+str(i))
			item.material_override.emission_enabled = true
			item.material_override.emission = Color("#ffbd54" if part=="SkyLight" or i==0 else "#78eae3")
		var light := OmniLight3D.new()
		add_child(light)
		light.position = lamps[i].position + Vector3.UP * 2.06
		light.light_color = Color("#ffb45b") if i==0 else Color("#75e9f7")
		light.omni_range = 6.7
		gleams.append(light)
	camera.name = "LetterCamera"
	camera.fov = 46
	add_child(camera)
	key_light.visible = false
	key_light.light_color = Color("#ffdfb3")
	key_light.omni_range = 3.4
	key_light.omni_attenuation = .92
	add_child(key_light)
	get_viewport().size_changed.connect(_refit)
	_refresh()


func _solid(item: Node3D, dimensions: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = str(item.name)+"Solid"
	item.add_child(body)
	_fixture_box(body,Vector3.UP*dimensions.y*.5,dimensions)
	return body


func _fixture_box(body: StaticBody3D, center: Vector3, dimensions: Vector3) -> void:
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dimensions
	hit.shape = box
	hit.position = center
	body.add_child(hit)


func completed_home() -> int:
	return data.home if stage==Stage.COMPLETE else clampi(int(data.get("previous_home",-1)),-1,1)


func start() -> void:
	if stage==Stage.COMPLETE:
		data.previous_home=data.home
		for key in ["read","tune","returned","sister","posted"]:data.erase(key)
		data.heard=0
		data.sky=0
		data.home=-1
	data.follow=true
	persist()


func _refresh() -> void:
	art.get_node("Unsent").visible = stage == Stage.SEALED
	for i in 2:
		var seen := (int(data.sky) & (1<<i)) != 0
		markers[i].visible = stage >= Stage.SKY
		var flame = art.get_node("SkyLight%d" % i)
		flame.visible = markers[i].visible
		flame.material_override.emission_energy_multiplier = 3.2 if seen else .39
		var lit: bool = completed_home() == i
		art.get_node("Lanterns%d" % i).material_override.emission_energy_multiplier = 2.6 if lit else .04
		gleams[i].visible = lit


func persist() -> void:
	game.journal.save_progress()
	_refresh()


func _process(delta: float) -> void:
	if not is_instance_valid(art) or not is_instance_valid(game.hud):return
	key_light.visible = camera.current and framed_page!="scope"
	if game.paused and not camera.current:return
	clock += delta
	for i in 3:
		swinging[i] = maxf(0,swinging[i]-delta)
		var t: float = 1.16-swinging[i]
		chimes[i].rotation.z = .33*sin(t*15)*swinging[i]*swinging[i] + .023*sin(clock*1.4+i)
	for i in 2:
		var amount := sin(clock*.84+i)*.38
		markers[i].position.y = lamp_height(i) + amount
		art.get_node("SkyLight%d" % i).position.y = markers[i].position.y
		gleams[i].light_energy = (1.25 + 2.3*(1-game.weather.daylight))*(1+.044*sin(clock*3.22))
	art.get_node("Unsent").rotation.x = .115*sin(clock*2.31)


func lamp_height(i: int) -> float:
	return 36.0 if i == 0 else 45.0


func advance(point: Vector3, airborne: bool) -> void:
	if not airborne or stage != Stage.SKY:return
	for i in 2:
		if data.sky & (1<<i):continue
		if point.distance_to(markers[i].position) > 19.0:continue
		data.sky |= 1<<i
		persist()
		game.sound.effect("stamp",1.14 if i else .92)
		game._note("两盏风灯都亮了，带着回信返航吧" if data.sky==3 else LIGHT_NAMES[i]+"亮了，信纸上浮出半枚小翅膀")


func landed() -> void:
	if stage == Stage.RETURN:
		data.returned = true
		persist()


func has_voice(k: int) -> bool:
	return (data.heard & (1<<k)) != 0


func lines(npc: int) -> Array:
	memory_lines = []
	var who := LOCALS.find(npc)
	if npc==0 and stage in [Stage.VOICES,Stage.CHIMES]:
		memory_lines = ["这枚翅膀印……我小时候总把它画在课本边上。怎么会出现在这儿？", "记得喷泉西侧的三只铜铃吗？清晨要是敲对了，老邮路的风灯就会升起来。"]
	elif npc==0 and stage in [Stage.SKY,Stage.RETURN]:
		memory_lines = ["风灯下面系着旧邮袋。以前飞行员从旁边掠过，回信就会随着风落进驾驶舱。", "一盏在南港，另一盏在海岬灯塔上空。离远些先看清高度，再从旁边飞过。"]
	elif stage == Stage.VOICES and who>=0 and not has_voice(who):
		memory_lines = [WITNESS[who][1], WITNESS[who][2]]
	elif npc==3 and stage in [Stage.INN, Stage.DECISION, Stage.DELIVERY]:
		memory_lines = INN_LINES.duplicate()
	elif npc==0 and stage==Stage.COMPLETE:
		memory_lines = ["原来是你把那封信送到了。上面的翅膀太小了吧？那时候我还不敢把它画得比自己大。", "昨晚我从"+PLACES[data.home]+"经过，灯亮着。姐姐终于可以放心晚一点回家了。"]
	elif npc==3 and stage==Stage.COMPLETE:
		memory_lines = ["昨夜我又沿着海岸飞了一圈。"+("跑道旁那串暖黄的灯，让我连机库门前的行李都看清了。" if data.home==0 else "桥边的灯在湖里又亮了一遍，泰德的小船从两排星星中间穿过去了。"), "我给伊诺也写了一封信。这次我会亲自把它交到他手里。"]
	if memory_lines.is_empty():
		return game.residents.line_pair(npc)
	return memory_lines


func heard(npc: int) -> void:
	if memory_lines.is_empty():return
	var who := LOCALS.find(npc)
	if who>=0 and stage==Stage.VOICES:
		data.heard |= 1<<who
		persist()
		game.sound.effect("accept")
		game._note("三段记忆已集齐，去喷泉西侧找风铃台" if data.heard==7 else "记下了"+WITNESS[who][0]+"的回忆")
	elif npc==3 and stage in [Stage.INN,Stage.DECISION,Stage.DELIVERY]:
		data.sister = true
		persist()
		game.hud.open_letter("choose")
	memory_lines = []


func next_voice(point: Vector3) -> int:
	var closest := INF
	var target := -1
	for k in 3:
		if has_voice(k):continue
		var d := point.distance_to(game.residents.actors[LOCALS[k]].global_position)
		if d<closest:
			closest = d
			target = k
	return target


func target(point: Vector3) -> Array:
	match stage:
		Stage.SEALED: return ["旧邮筒",mailbox.position]
		Stage.VOICES:
			var k := next_voice(point)
			return [WITNESS[k][0],game.residents.actors[LOCALS[k]].global_position]
		Stage.CHIMES:return ["喷泉西侧的风铃台",instrument.position]
		Stage.SKY:
			if not game.flying:return ["云雀号",game.plane.position]
			var i := 1 if data.sky & 1 else 0
			return [LIGHT_NAMES[i],markers[i].position]
		Stage.RETURN:
			if not game.flying:return ["云雀号",game.plane.position]
			return ["柳树机场",game.plane.PARK]
		Stage.INN,Stage.DECISION:return ["蕾雅",game.residents.actors[3].global_position]
		Stage.DELIVERY:return [PLACES[data.home]+"的灯架",lamps[data.home].position]
	return []


func tracked() -> bool:
	if not data.get("follow",false) and (game.journal.lantern.has("roam") or game.journal.lantern.get("ending",-1)>=0):return false
	if game.lantern.tracking or game.gale.tracking or game.echo.tracking:return false
	if stage==Stage.COMPLETE:return false
	if stage==Stage.SEALED and game.flying:return false
	return game.journal.selected<0 or data.get("follow",stage!=Stage.SEALED)


func milestone() -> String:
	match stage:
		Stage.SEALED:return "序章"
		Stage.VOICES:return "回忆 %d / 3" % (int(has_voice(0))+int(has_voice(1))+int(has_voice(2)))
		Stage.CHIMES:return "钟声"
		Stage.SKY:return "风灯 %d / 2" % (0 if data.sky==0 else 1)
		Stage.RETURN:return "归航"
	return "回信"


func objective() -> String:
	match stage:
		Stage.SEALED:return "机场的旧邮筒"
		Stage.VOICES:return "寻访三种声音"
		Stage.CHIMES:return "奏响广场风铃"
		Stage.SKY:return "点亮两盏风灯"
		Stage.RETURN:return "在柳树机场着陆" if game.plane.airborne else "再次起飞并返航"
		Stage.INN,Stage.DECISION:return "寻找信的主人"
		Stage.DELIVERY:return "挂起回信灯"
	return "灯火已归家"


func summary() -> String:
	match stage:
		Stage.SEALED:return "柳树机场的红邮筒里卡着一角信纸，封口还粘着一朵蓝花。"
		Stage.VOICES:return "问问面包师、花店老板和湖边的泰德。三段回忆能拼出清晨的顺序。"
		Stage.CHIMES:return "喷泉西边有一排风铃。把三段回忆按一天里发生的先后排好。"
		Stage.SKY:return "驾机靠近南港和海岬上空的风灯，让风吹开信纸的折痕。"
		Stage.RETURN:
			if not game.plane.airborne:return "两只小翅膀已经出现。上次的航班还差一次降落，再飞一趟，把信带回柳树机场。"
			return "风里浮出了两只小翅膀。带信飞回机场，在跑道上降落。"
		Stage.INN,Stage.DECISION:return "信背后印着旅馆的房号。上石阶去找蕾雅，她也许认得这笔迹。"
		Stage.DELIVERY:return "去"+PLACES[data.home]+"的灯架挂起回信灯。挂灯前仍可回旅馆改选。"
	return "伊诺十年前的约定实现了。"+PLACES[data.home]+"的灯会一直亮到下一班夜航。"


func nearby(p: Vector3) -> String:
	highlighted = ""
	for i in 2:
		var scope: Node3D = art.get_node("Telescope%d" % i)
		if p.distance_to(scope.position)<2.7:
			highlighted="scope"
			lookout=i
			return "眺望镇中心" if i==0 else "眺望湖畔"
	if p.distance_to(mailbox.position)<2.42:
		highlighted = "mail"
		return "取出旧信" if stage==Stage.SEALED else "重读旧信"
	if p.distance_to(instrument.position)<2.28 and stage >= Stage.VOICES:
		highlighted = "music"
		return "聆听风铃" if stage == Stage.VOICES else "敲响风铃"
	if stage in [Stage.DELIVERY,Stage.COMPLETE] and p.distance_to(lamps[data.home].position)<3.12:
		highlighted = "finish"
		return "挂起回信灯" if stage==Stage.DELIVERY else "读灯下的回信"
	return ""


func read_margin() -> void:
	var key := "outlook%d"%lookout
	if not data.get(key,false):
		data[key]=true
		game.journal.save_progress()
		game.sound.effect("stamp",.86+lookout*.17)


func examine() -> void:
	if highlighted=="scope":
		zoomed=false
	if highlighted == "finish" and stage == Stage.DELIVERY:
		data.posted=true
		data.finishes=int(data.get("finishes",0))+1
		persist()
		game.sound.effect("stamp")
	if highlighted=="music":
		performed.clear()
		last_result=""
		solving=stage==Stage.CHIMES
	game.hud.open_letter(highlighted)


func _refit() -> void:
	if camera.current:frame(framed_page)


func frame(page: String) -> void:
	framed_page=page
	if page=="scope":
		var scope: Node3D = art.get_node("Telescope%d" % lookout)
		var direction: Vector3 = SIGHTLINES[lookout]
		var lens := scope.global_position + Vector3.UP*1.54
		camera.position = lens + lens.direction_to(direction)*.72
		camera.look_at(direction)
		var wide := 12.0 if lookout==0 else 15.5
		camera.fov = (wide*.56 if zoomed else wide) * maxf(1.0, 1.778/get_viewport().get_visible_rect().size.aspect())
		camera.make_current()
		key_light.visible=false
		return
	var item := mailbox
	var height := 1.01
	var distance := 3.21
	var span := 2.73
	var ratio := get_viewport().get_visible_rect().size.aspect()
	match page:
		"choose":
			item = game.residents.actors[3].get_parent()
			height = 1.12
			distance = 2.38
			span = 2.30
		"music":
			item = instrument
			height = 1.24
			distance = 2.93
			span = 3.86
		"finish":
			item = lamps[data.home]
			height = 1.56
			distance = 6.2
			span = 7.01
	span *= maxf(1.0,1.73/ratio)
	camera.fov = rad_to_deg(2*atan(span/(2*distance)))
	var shift := span * minf(1.78,ratio) * .207
	camera.position = item.to_global(Vector3(shift,height+.26,distance))
	camera.look_at(item.to_global(Vector3(shift,height,0)))
	camera.make_current()
	key_light.visible = true
	key_light.light_energy = 1.65 if page=="choose" else (1.07 if page=="mail" else .51)
	key_light.position = item.to_global(Vector3(-.34,height+.65,1.6))


func strike(k: int) -> void:
	swinging[k] = 1.16
	game.sound.effect("bell%d" % k)
	if not solving:
		last_result = "声响清亮，回音一直飘到了湖边。"
		return
	if performed.size()==3:performed.clear()
	performed.append(k)
	last_result=""
	if performed.size()<3:return
	if performed==SCORE:
		data.tune=true
		solving=false
		persist()
		last_result="小翅膀展开了！南港和海岬上空升起两盏风灯。"
	else:
		last_result="铃音散了。回想清晨的先后，再敲一遍。"


func send_to(index: int) -> void:
	if stage not in [Stage.DECISION,Stage.DELIVERY] or index not in [0,1]:return
	data.home = index
	persist()
