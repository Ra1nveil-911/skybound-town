extends Node3D

const LABELS := ["红瓦面包房","蓝顶管理处","湖畔花房","旅行家旅馆","湖畔小屋","飞行机库","晨钟教堂","山谷书屋","金穗蜂房","南港海关","渔人铺","海岬灯塔","机场塔台","橘窗咖啡馆","停潮酒馆"]
const ENTRY := [
	Vector3(-9,.22,9.35),Vector3(-3,.61,-8.13),Vector3(9,.22,1.22),Vector3(12,1.87,-11.06),
	Vector3(27.25,1.03,8.1),Vector3(-23.6,.06,-.25),
	Vector3(-63.89638,32.29,-148.27473),Vector3(4.85,1.07,39.43),Vector3(24.16,2.43,46.79),
	Vector3(71.14,.42,114.18),Vector3(60.05,.42,116.51),Vector3(115,9.44,92.14),Vector3(-54,.05,11),
	Vector3(14.96,.5,30.27),Vector3(78.12,1.57,107.78)
]
const ITEMS := ["保温面包","应急发条机","防潮花蜡","夜航登记簿","泰德的潮汐图","备用高度表","归航钟谱","海岬旧航图","蜂蜜罐","港口航线图","网结样本","值班员手记","塔台气压表","双杯外带单","守夜人的旧罗盘"]
const NOTES := [
	"炉边压着一张便条。救援用的面包要用三层纸包好，淋了雨也能吃。",
	"钟盘上有一行小字。潮位一高，先让南港的船离开浅滩。",
	"蓝蜡能把水挡在瓶口外。蔷薇总说，蜡封要等到完全放凉才算牢靠。",
	"今晚有两位住客没回来。最后一行是个颤抖的签名，领航员米拉。",
	"图边的红线拐向湖心。一行字写着，船头迎着水流，才能稳稳捞住东西。",
	"检修牌上写着，云雀号装了新高度表。靠近山脊时，盯紧离地高度。",
	"钟谱的最后一行写着，敲两下短音，再等一声长音。海上有人在等这个回信。",
	"摊开的书页描着两片帆。灯塔失明的时候，邮船会朝着成对的灯光走。",
	"蜜罐底下有一张账单。每次停航，蜂房都要往港口多送两箱热茶。",
	"昨晚的进港名单只剩半页。海岬外的红色水域标着急旋流。",
	"绳结上还沾着盐花。松开油门，在平稳的水面上才能把人接上来。",
	"这里每晚都有人给船队报平安。最新一页的字被海水冲淡了。",
	"指针在下降。山谷里的风会让飞机偏航，过风门前先把机翼放平。",
	"单子上是两杯热可可。一杯加肉桂，一杯不要糖。等风暴过去，把杯套捎到南港的停潮酒馆。",
	"罗盘下面夹着旧航图。一个小女孩沿着纸边画满了金灯，最后一盏停在海岬。"
]
const ORIGIN := Vector3(0,340,0)
var game
var inside := -1
var entry := -1
var visited := {}
var returned_to := Vector3.ZERO
var heading := 0.0
var previous_pitch := 0.0
var land := StaticBody3D.new()
var light_rig := Node3D.new()
var art: Node3D
var furnishings: Array
var counter_light := OmniLight3D.new()
var near_table := false
var near_note := false
const LETTERS := [
	"乔说救援面包只剩最后一份。见到米拉，就说我这次没放她讨厌的葡萄干。",
	"值班规程写在便笺背后。长短相间是求救，双短是报平安。",
	"《蔷薇的配方》里，花蜡要抹在缆绳和舵轴上。这样遇到旋流也不会卡住。",
	"米拉寄存了两把钥匙，说等守灯人下班，她要带他去第一次住过的房间。",
	"泰德画了个小箭头。驶离栈桥后，再向左转进湖心。",
	"维修员的铅笔字很浅。指针进了金色的那一段，再把发条卡紧。",
	"守钟人留下的字条。今晚十点，等海岬灯塔亮起，再把这扇窗留给夜航的人。",
	"旧航图背面画着三颗星。机场、南港、灯塔，照这个顺序连成一线。",
	"蜂场的欠条上有个小手印。等天气放晴，拿第一罐新蜜来还。",
	"海关的名单上有两个相同的姓。守灯人是领航员的父亲。",
	"渔人把小刀留在家里，随身只带两圈绳。他说这样能多拉一个人上来。",
	"守灯人留下的草稿。米拉，等你回来，我们把窗台的灯换成你喜欢的颜色。",
	"塔台今晚还留着一张空椅子。飞完最后一程，来这里听一遍自己的呼号。",
	"米拉把她和父亲第一次约定的灯号画在了杯套后面。短短两下，天黑前要回来。",
	"吧台上方那只舵轮来自第一艘夜航船。翡恩卸任那天，要把它传给女儿。"
]
var timer := 0.0
var display: Node3D

func setup(owner_game) -> void:
	game=owner_game
	name="Interiors"
	position=ORIGIN
	visited=game.journal.rooms
	add_child(land)
	add_child(light_rig)
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://assets/rooms.json"))
	furnishings=plan
	art=game.island.load_art("res://assets/rooms.glb")
	var chapel=game.island.load_art("res://assets/chapel.glb")
	for section in ["Room6","Glass6"]:
		art.get_node(section).mesh=chapel.get_node(section).mesh
	chapel.free()
	furnishings[6]=[[0,.49,-1.68,2.55,.98,1.05],[-2.891,.487,3.265,.79,.95,.59]]
	for s in [-1,1]:
		for row in [-.18,1.35,2.73]:
			furnishings[6].append([2.47*s,.49,row,2.36,.98,.58])
	art.reparent(self,false)
	art.visible=false
	for i in LABELS.size():
		var glass=art.get_node("Glass%d"%i)
		glass.material_override.emission_enabled=true
		glass.material_override.emission=Color("#ffda9a")
		glass.material_override.emission_energy_multiplier=.96
	for side in [-1,1]:
		var lamp:=OmniLight3D.new()
		lamp.position=Vector3(2.34*side,3.13,0)
		lamp.light_color=Color("#ffd6a2")
		lamp.omni_range=6.1
		lamp.light_energy=2.16
		lamp.omni_attenuation=.86
		light_rig.add_child(lamp)
	light_rig.add_child(counter_light)
	counter_light.position=Vector3(0,2.44,-1.08)
	counter_light.light_color=Color("#ffe0b6")
	counter_light.omni_range=4.35
	light_rig.hide()


func _shape(at:Vector3, size:Vector3) -> void:
	var hit:=CollisionShape3D.new()
	var block:=BoxShape3D.new()
	block.size=size
	hit.shape=block
	hit.position=at
	land.add_child(hit)


func _clear() -> void:
	for hit in land.get_children():
		land.remove_child(hit)
		hit.queue_free()


func scan(p:Vector3) -> int:
	entry=-1
	if game.flying or game.player.swimming or inside>=0:return -1
	var best:=1.64
	for i in ENTRY.size():
		var dist:=p.distance_to(ENTRY[i])
		if dist<best:
			best=dist
			entry=i
	return entry


func toggle() -> void:
	if game.paused or game.flying:return
	if inside>=0:
		leave()
		return
	if scan(game.player.position)<0:return
	inside=entry
	entry=-1
	near_table=false
	near_note=false
	returned_to=game.player.position
	heading=game.player.rotation.y
	previous_pitch=game.player.pitch
	for obj in art.get_children():
		obj.visible=obj.name=="Room%d"%inside or obj.name=="Glass%d"%inside
		if obj.visible:obj.position=Vector3.ZERO
	art.show()
	if inside == 7:
		if not display:
			display = preload("res://performer.gd").new()
			add_child(display)
			display.prepare(5)
			display.scale = Vector3.ONE * .28
			display.position = Vector3(1.28, .919, -1.42)
			display.rotation.y = -.28
		display.show()
	light_rig.show()
	_shell()
	for box in furnishings[inside]:
		_shape(Vector3(box[0],box[1],box[2]),Vector3(box[3],box[4],box[5]))
	game.nearby=-1
	game.resident_near=-1
	game.story.highlighted=""
	game.player.orbit_arm.spring_length=1.91
	game.player.orbit_arm.position.x=.48
	game.player.reset_to(ORIGIN+Vector3(0,.08,1.63),0)
	game.player._update_view()
	game.sound.effect("accept",.81)
	game.remaining=0
	visited[inside]=true
	game.journal.save_progress()


func _shell() -> void:
	_shape(Vector3(0,-.14,0),Vector3(9.42,.28,8.27))
	_shape(Vector3(0,4.68,0),Vector3(9.42,.32,8.27))
	for s in [-1,1]:
		_shape(Vector3(4.48*s,2.28,0),Vector3(.48,4.67,8.18))
		_shape(Vector3(0,2.28,3.96*s),Vector3(9.36,4.67,.71))


func leave() -> void:
	if inside<0:return
	game.counter.close_home()
	inside=-1
	near_table=false
	near_note=false
	art.hide()
	if display:display.hide()
	light_rig.hide()
	_clear()
	game.player.orbit_arm.spring_length=3.8
	game.player.orbit_arm.position.x=.42
	game.player.reset_to(returned_to+Vector3.UP*.052,heading+PI)
	game.player.pitch=previous_pitch
	game.player._update_view()
	game.remaining=0
	game.sound.effect("accept",1.12)


func advance(delta:float) -> void:
	timer+=delta
	if inside == 7 and display:display.advance(delta, 6.0, false)
	counter_light.light_energy=2.18+.176*sin(timer*8.3) if inside==0 else 1.68
	var p: Vector3=game.player.position-ORIGIN
	if p.y<-.4 or absf(p.x)>4.9 or absf(p.z)>4.25:
		game.player.reset_to(ORIGIN+Vector3(0,.1,1.7),0)
	var spot:=Vector2(p.x,p.z)
	near_table=absf(p.x)<2.15 and absf(p.z+1.68)<2.14
	near_note=spot.distance_to(Vector2(-2.891,3.265))<1.51
	var text:="Q  返回街道"
	if near_table:text="E  "+ITEMS[inside]+"        "+text
	if near_table and inside==7 and game.echo.tracking and game.echo.step==game.echo.Step.BOOK:
		text="E  翻开旧航图        Q  返回街道"
	elif near_note:text="E  阅读便笺        "+text
	if game.counter.home:text="E  休息        Q  返回街道"
	elif game.counter.allowed():text+="        T  "+("阁楼与委托" if inside==3 else "山谷邮社")
	if near_table and inside==11 and game.lantern.tracking and game.lantern.step==game.lantern.Step.BEACON:
		text="三路收音机    ·    夜航电台"
	game.prompt.text=text


func use() -> void:
	if game.counter.home:
		game.counter.rest()
		return
	if near_table:
		if inside==11 and game.lantern.tracking and game.lantern.step==game.lantern.Step.BEACON:
			game.lantern.show_page("tuner")
			return
		if game.echo.counter(inside):return
		if inside==7 and game.echo.data.last>=0:
			game.hud.open_echo("souvenir")
			return
		if game.gale.counter(inside):return
		if inside==6:
			game.sound.effect("bell0")
			game.sound.effect("bell2",.75)
		else:game.sound.effect("stamp",1.13)
		game._note(NOTES[inside])
	elif near_note:
		game._note("「"+LABELS[inside]+"」    "+LETTERS[inside])
		game.sound.effect("hover")
