extends Control

const NAMES:=["沿岸见闻","海窗里的星图","云雀号的试飞簿","守夜人的回信"]
const TITLES:=["风向袋上的绳结","凉掉的半条面包","窗台的空花盆","留在门外的靴子","会响的鱼线"]
const NOTES:=[
	["早上我爬上梯子，看见风向袋的绳结松了。往常我都自己拴。","今天我喊了你一声。等你走上梯子才发现，原来我一直把绳结打反了。"],
	["昨晚有人把半条凉面包放回我窗台，下面还压了张纸。","上面写着，『下次不用等我，趁热分了吧。』于是我把炉门打开，又烤了五个。"],
	["你走以后，花店门口一直搁着个空盆。今早它长出两片小叶子。","我认得。是雪山那边的苍月草。等它开花，我给你留种子。"],
	["弟弟把靴子摆在客房门外，鞋尖朝着楼梯。小时候他怕黑，总要我陪他走那段路。","我问他为什么。他说，『姐，今晚换我等你下班。』"],
	["旧浮标上的铃铛裂了，我拿鱼线把它串在窗边。","以后半夜它要是响了，我就煮一壶茶。要是响三下，就多摆一把椅子。"]
]
var ui
var game
var heading:Label
var message:Label
var status:Label
var result:Label
var tabs:Array[Button]=[]
var writers:Array[Button]=[]
var action:Button
var choice:=0
var writer:=0

func setup(hud) -> void:
	ui=hud
	game=ui.game
	var panel=ui._panel(self,Rect2(157,64,966,592),Color("#102e38fb"),Color("#dfbd84"))
	ui._text(panel,"旅途纪念册",Rect2(42,26,252,54),29,ui.CREAM)
	ui._place(panel,preload("res://emblem.gd").new(),Rect2(781,36,138,33))
	for i in 4:
		var tab=ui._button(panel,"album%d"%i,NAMES[i],Rect2(42,107+i*59,252,48),select.bind(i))
		tabs.append(tab)
	result=ui._text(panel,"",Rect2(45,365,244,117),17,ui.MINT)
	heading=ui._text(panel,"",Rect2(338,100,579,54),26,ui.GOLD)
	message=ui._text(panel,"",Rect2(338,169,570,193),19)
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	message.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	message.add_theme_constant_override("line_spacing",5)
	for i in 5:
		var b=ui._button(panel,"writer%d"%i,game.residents.PEOPLE[i][0],Rect2(338+i*116,373,106,44),select_letter.bind(i))
		b.add_theme_font_size_override("font_size",17)
		writers.append(b)
	status=ui._text(panel,"",Rect2(338,434,579,55),17,ui.MINT)
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	action=ui._button(panel,"album_set","自由探索",Rect2(338,507,284,51),accept,true)
	ui._button(panel,"album_back","回到手记",Rect2(635,507,282,51),close)

func open() -> void:
	ui.set_mode(ui.PanelState.ALBUM)
	select(choice)

func close() -> void:
	ui.set_mode(ui.PanelState.JOURNAL)

func select_letter(i:int) -> void:
	writer=i
	select(3)

func _bits(value:int) -> int:
	var count:=0
	while value>0:
		count+=value&1
		value>>=1
	return count

func select(i:int) -> void:
	choice=i
	var d:Dictionary=game.lantern.data
	var pages:=_bits(d.letters)
	for k in 4:
		tabs[k].add_theme_stylebox_override("normal",ui._box(Color("#296559") if i==k else Color("#193f49"),ui.GOLD if i==k else Color("#67909a55")))
	for k in 5:
		writers[k].visible=i==3
		writers[k].add_theme_color_override("font_color",ui.GOLD if k==writer else ui.CREAM if d.letters&(1<<k) else ui.MUTED)
	result.text="到访驿站     %d / 14\n\n室内足迹     %d / %d\n\n收到回信     %d / 5"%[game.journal.waypoints.size(),game.rooms.visited.size(),game.rooms.LABELS.size(),pages]
	action.text=["自由探索","寻找描星纸","前往瀑顶邮台","拜访"+str(game.residents.PEOPLE[writer][0])][i]
	action.disabled=game.gale.running or game.echo.active_clock or game.gale.step==game.gale.Step.LAND and game.gale.tracking or (i==3 and d.ending<0)
	match i:
		0:
			heading.text="一封信走过的地方"
			message.text="从柳树机场出发，沿着石板路去广场。钟楼投下的影子指向北方，山上的积雪正化进河里。\n\n南边的麦穗一黄，风车就会响。越过南港的木桥，涨潮前还能听见海洞深处的回声。"
			status.text="邮戳  %d / 5     ·     着陆  %d 次     ·     纪念品  %d / 4"%[game.journal.stamps.size(),game.journal.landings,_bits(game.journal.daily.keepsakes)]
		1:
			heading.text="有一扇窗等船回来"
			message.text="三张描星纸在海岬走散了。第一张落在灯塔下的小径上，第二张卡在海窗外的旧船里，最后一张留在洞里的分拣柜。\n\n带齐它们，走到崖顶的黄铜观星仪前。白天，也能看见星星。"
			status.text="描星纸   %d / 3    ·    "%_bits(ui.tideglass.data.get("sheets",0))+("已收藏《等船的窗》" if ui.tideglass.data.get("gift",false) else "海岬观星台")
			if ui.tideglass.data.get("gift",false):action.text="重访观星台"
		2:
			heading.text="伊诺的三页试飞簿"
			message.text="瀑布顶上的短跑道旁有一间红顶邮台，试飞簿夹在红色邮筒里。\n\n带着热茶平飞，替栈桥和风车捎句话，最后像羽毛一样轻轻落地。天色还早，今天也可以只练一次。"
			status.text="试飞印章   %d / 3    ·    "%_bits(ui.air_log.stamps)+("已获得双翼勋章" if ui.air_log.stamps==7 else "瀑顶机场")
		3:
			heading.text=TITLES[writer]
			if d.letters&(1<<writer):
				message.text="「"+"\n\n".join(NOTES[writer])+"」"
				status.text="来自"+str(game.residents.PEOPLE[writer][0])+"    ·    "+("机场灯下" if not d.get("ink",0)&(1<<writer) else "广场灯下")
			else:
				message.text="一只空信封，封口还没粘好。\n\n"+("等到最后一班夜航落地，镇上的人会写信给你。" if d.ending<0 else "今天的信还在"+str(game.residents.PEOPLE[writer][0])+"手里。等忙完手上的事，也许能坐下来聊两句。")
				status.text="尚未收取"
	if action.disabled and game.gale.running:status.text="海上救援途中，等返港再出发。"

func accept() -> void:
	if action.disabled:return
	game.lantern.untrack()
	game.echo.untrack()
	game.gale.untrack()
	game.story.data.follow=false
	game.journal.selected=-1
	game.lantern.data.roam=choice
	game.lantern.data.visiting=writer
	if choice==1:ui.tideglass.data.started=true
	game.journal.lantern.tideglass=ui.tideglass.data
	game.journal.save_progress()
	ui._begin()
	game._note("旅途纪念册   ·   "+NAMES[choice])

func target() -> Array:
	var d:Dictionary=game.lantern.data
	match d.get("roam",-1):
		1:
			if ui.tideglass.data.get("gift",false):return ["海岬观星台",ui.tideglass.SITES[3]]
		2:
			if game.plane.at_summit():return ["试飞簿",game.lantern.POST]
			if game.flying:return ["瀑顶机场",game.lantern.MARKS[0]]
			return ["云雀号",game.plane.position]
		3:
			var k:=clampi(int(d.get("visiting",0)),0,4)
			return [game.residents.PEOPLE[k][0],game.residents.actors[k].global_position]
	return []

func may_collect(who:int) -> bool:
	var d:Dictionary=game.lantern.data
	return d.ending>=0 and not d.letters&(1<<who) and not game.lantern.tracking and not game.echo.tracking and not game.gale.tracking and (game.story.stage==game.story.Stage.SEALED or not game.story.tracked())

func collect(who:int) -> void:
	var d:Dictionary=game.lantern.data
	if d.letters&(1<<who):return
	d.letters|=1<<who
	if d.ending==1:d.ink=int(d.get("ink",0))|(1<<who)
	if d.get("roam",-1)==3 and d.get("visiting",0)==who:d.roam=0
	game.journal.save_progress()
	game.sound.effect("stamp")
	game._note("五封回信都到了。今晚，六个人一起值班。" if d.letters==31 else "收到了"+str(game.residents.PEOPLE[who][0])+"的回信。")

func key_input(event:InputEvent) -> void:
	if event.is_action_pressed("pause_village"):close()
	elif event.is_action_pressed("open_journal"):ui._begin()
	elif event.is_action_pressed("examine"):accept()
	elif event.is_action_pressed("walk_forward"):select(posmod(choice-1,4))
	elif event.is_action_pressed("walk_back"):select(posmod(choice+1,4))
	elif choice==3 and event.is_action_pressed("strafe_left"):select_letter(posmod(writer-1,5))
	elif choice==3 and event.is_action_pressed("strafe_right"):select_letter(posmod(writer+1,5))
