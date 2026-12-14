extends Node3D

const Log := preload("res://lantern_log.gd")
const Step := Log.Step
const TRAILS := ["湖畔风标","西林抽屉","麦田风琴"]
const SPOTS := [Vector3(36,.14,11.1),Vector3(-101.05,14.38,-61.95),Vector3(13,2.2,67.7)]
const POST := Vector3(87,31,-145.25)
const MARKS := [Vector3(68,31,-132),Vector3(115,28.78,88)]
const SEA := [Vector3(25,-3,214),Vector3(103,-3,263),Vector3(177,-3,202)]
const LIGHTS := ["西南雾钟","深海信标","东礁风铃"]
const TITLES := ["把灯留给明天","机场有一封挂号信","找回三段值班记录","海岬灯塔的暗号","唤醒潮汐邮站","海上寻声","飞往瀑顶机场","给第一班夜航回电","带着回音回到柳树","最后一封信","有人为你守夜"]
const HELP := [
	"伊诺第一次独自飞完夜航。清晨，一封没有署名的挂号信从山上寄到了机场。",
	"机场红邮筒上结了一层薄霜。外面的挂号信上只写着「给下一个不敢起飞的人」。",
	"星帆号能看见两盏信号灯。西林小屋里有一只抽屉，风车里还藏着一架旧风琴。三处旧记录原本属于同一班守夜人。",
	"海岬灯塔的柜台上留着一部三路接收机。把三段记录里的数目拨回各自的频道。",
	"南港东侧有一座藏在崖壁里的邮站。依照灯塔留下的次序，让三件旧乐器重新发声。",
	"从南港驾驶海燕号出海。贴近三枚浮标，减速收听录音，最后回到原来的泊位。",
	"从柳树机场驾机升空，飞到瀑布上方的山脊。等飞机滑到东侧机位，再去邮台找伊诺。",
	"离开停稳的飞机，走到东侧燕尾旗下的红色邮筒前。十年前的最后一张值班表还夹在收发机里。",
	"从瀑顶机场起飞，安全降落在柳树机场。伊诺会在地面替你守着最后一盏灯。",
	"回到最初收到挂号信的红邮筒前。寄件人留了一行空白，等你填上最后一句。",
	"夜航结束。岛上的人记得你曾为他们做过什么。"]
var game
var ledger:=Log.new()
var data:Dictionary
var step:int:
	get:return ledger.step
var tracking:bool:
	get:return ledger.tracking
var count:int:
	get:return int(bool(data.traces&1))+int(bool(data.traces&2))+int(bool(data.traces&4))
var art:=preload("res://lantern_art.gd").new()
var elapsed:=0.
var launched_from:=-1
var sail_seconds:=0.
var sailing:=false
var hot:=-1
var focus:=-1
var started_light:=-1
var cave
var active_clue:=-1

func setup(host) -> void:
	game=host
	name="LastPost"
	ledger.load_page(game.journal.lantern)
	data=ledger.data
	if game.gale.tracking or game.echo.tracking:data.follow=false
	cave=game.island.grotto
	add_child(art)
	art.setup(self)
	refresh()

func start() -> void:
	ledger.start()
	game.journal.selected=-1
	launched_from=-1
	persist()

func restore_airfield() -> void:
	if not tracking or step not in [Step.POST,Step.RETURN]:return
	game.plane.park(true)
	game.player.reset_to(game.plane.SUMMIT_PARK+Vector3(3.45,.09,0),PI*.5)
	game.player._update_view()

func untrack() -> void:
	if not tracking:return
	data.follow=false
	launched_from=-1
	sailing=false
	refresh()
	game.journal.save_progress()

func refresh() -> void:
	if cave:cave.set_resonance(ledger.sound_mask() if tracking or ledger.previous>=0 else 0)
	art.refresh()

func persist() -> void:
	refresh()
	game.journal.save_progress()

func show_page(key:String) -> void:
	game.hud.open_lantern(key)

func open_envelope() -> void:
	if ledger.advance(Step.LETTER):
		data.pinned=0
		persist()
		show_page("invitation")

func next_trail(location:Vector3) -> int:
	if game.balloon.active and not data.traces&Log.WIND:return 0
	var best:=-1
	var distance:=INF
	for i in SPOTS.size():
		if data.traces & (1<<i):continue
		var d:=location.distance_to(SPOTS[i])
		if d<distance:
			distance=d
			best=i
	if best>=0 and distance<13:return best
	if not data.traces & (1<<int(data.pinned)):return data.pinned
	return maxi(0,best)

func pin(i:int) -> void:
	if not tracking or step!=Step.TRAILS or data.traces & (1<<i):return
	data.pinned=i
	game.journal.save_progress()

func clue_done(i:int) -> void:
	if not ledger.trace(1<<i):return
	game.sound.effect("stamp",1.13)
	active_clue=i
	persist()
	show_page("trace")

func tune() -> void:
	if ledger.advance(Step.BEACON):
		data.reverse=game.gale.data.get("ending",-1)==1
		game.sound.effect("bell2")
		persist()
		show_page("tide")

func sequence() -> String:
	var order=ledger.order()
	return "%s    →    %s    →    %s"%[Log.TONES[order[0]],Log.TONES[order[1]],Log.TONES[order[2]]]

func chime(i:int) -> void:
	if cave:cave.pulse(i)
	game.sound.effect("bell%d"%i)
	if not ledger.strike(i):
		game._note("海水退了一步。下一声应当来自"+Log.TONES[ledger.order()[data.notes]]+"。")
		return
	persist()
	if step==Step.BUOYS:show_page("logbook")
	else:game._note(["门缝里飘出一声「我在」。第二声藏在洞的另一头。","「别关灯，还有一架飞机。」铜簧仍在轻颤。"][data.notes-1])

func view_index() -> int:
	var best:=0
	var angle:=INF
	for i in 2:
		if data.views & (1<<i):continue
		var error:=absf(bearing_error(i))
		if error<angle:
			angle=error
			best=i
	return best

func bearing_error(i:int) -> float:
	var d:Vector3=MARKS[i]-game.balloon.balloon.global_position
	return angle_difference(game.balloon.azimuth,atan2(-d.x,-d.z))

func aerial_text() -> String:
	if data.traces&Log.WIND:return "两束灯光都已记录   ·   可以返回湖畔"
	var b=game.balloon
	if b.height<32.:return "云底观测线   ·   还差 %d 米"%ceili(32.-b.height)
	if absf(b.speed)>.45:return "风标在晃   ·   等吊篮悬停"
	var i:=view_index()
	var turn:=rad_to_deg(bearing_error(i))
	var site:String=["瀑顶邮台","海岬灯塔"][i]
	if absf(turn)<14:return "收录"+site+"的灯光"
	return "%s   ·   %s %d°"%[site,"向左" if turn>0 else "向右",roundi(absf(turn))]

func watch() -> void:
	if not tracking or step!=Step.TRAILS or not game.balloon.active or data.traces&Log.WIND:return
	var i:=view_index()
	if game.balloon.height<32 or absf(game.balloon.speed)>.45 or absf(rad_to_deg(bearing_error(i)))>=14:
		game._note(aerial_text())
		return
	if not ledger.expose(i):return
	game.sound.effect("bell%d"%i,1.14)
	persist()
	if data.views==3:
		active_clue=0
		show_page("trace")
	else:game._note("一束光落在信纸上。转向另一座灯台。")

func nearest_buoy(where:Vector3) -> int:
	var nearest:=-1
	var r:=INF
	for i in SEA.size():
		if data.buoys & (1<<i):continue
		var d:=where.distance_to(SEA[i])
		if d<r:
			r=d
			nearest=i
	return nearest

func boat_hint() -> String:
	if not tracking or step!=Step.BUOYS or game.boats.selected!=1:return ""
	var ship=game.boats
	if ship.dockable():return "卸下三卷录音" if data.buoys==7 else ""
	if ship.casting_off or ship.limit or ship.helm.position.length()>ship.OFFSHORE_LIMIT-12:return ""
	if data.buoys==7:return "满载返港   ·   海燕号泊位"
	var i:=nearest_buoy(ship.helm.position)
	if i>=0 and ship.helm.position.distance_to(SEA[i])<6.4:
		return ("收听" if absf(ship.speed)<1.5 else "慢速靠近")+LIGHTS[i]
	return ""

func listen() -> void:
	if not tracking or step!=Step.BUOYS or game.boats.selected!=1:return
	var ship=game.boats
	var i:=nearest_buoy(ship.helm.position)
	if i<0 or ship.helm.position.distance_to(SEA[i])>=6.4 or absf(ship.speed)>=1.5:return
	if ledger.recover(i):
		game.sound.effect("bell%d"%i,.86)
		active_clue=i
		persist()
		show_page("ocean")

func docked(berth:int) -> void:
	if berth!=1 or not ledger.dock():return
	if sailing:
		data.last_sea=sail_seconds
		if data.get("clean",true):data.best_sea=minf(sail_seconds,float(data.get("best_sea",INF)))
	sailing=false
	persist()
	show_page("ashore")

func interrupt_voyage() -> void:
	if tracking and step==Step.BUOYS:
		sailing=false
		data.clean=false

func takeoff() -> void:
	if not tracking:return
	launched_from=1 if game.plane.position.z< -86.0 and game.plane.position.x>35. else 0

func landed() -> void:
	if not tracking or launched_from<0:return
	var summit:bool=game.plane.position.z< -90 and absf(game.plane.position.x-68)<10.
	if step==Step.ASCENT and launched_from==0 and summit:
		ledger.advance(Step.ASCENT)
		persist()
	elif step==Step.RETURN and launched_from==1 and not summit and absf(game.plane.position.x+41)<8.:
		ledger.advance(Step.RETURN)
		persist()
	launched_from=-1

func transmit(choice:int) -> void:
	if choice not in [0,1] or not ledger.advance(Step.POST):return
	data.choice=choice
	persist()
	show_page("takehome")

func conclude(choice:int) -> void:
	if not ledger.finish(choice):return
	persist()
	show_page("finish")

func advance(dt:float) -> void:
	elapsed+=dt
	art.advance(dt)
	if not tracking:return
	if step==Step.BUOYS and game.boats.selected==1:
		if not sailing and not game.boats.dockable():
			sailing=true
			sail_seconds=0.
			data.clean=data.buoys==0
		if sailing:sail_seconds+=dt

func trail_name(i:int) -> String:
	return TRAILS[i]+("    已收到" if data.traces&(1<<i) else "")

func detail() -> String:
	match step:
		Step.TRAILS:return "值班记录   %d / 3   ·   可换序"%count
		Step.BEACON:return "三路电台   ·   领航室"
		Step.CAVE:return sequence()
		Step.BUOYS:
			var found:=int(bool(data.buoys&1))+int(bool(data.buoys&2))+int(bool(data.buoys&4))
			return "浮标录音   %d / 3   ·   %s"%[found,"回港" if found==3 else "海燕号"]
		Step.ASCENT:return "柳树机场   →   瀑顶机场"
		Step.POST:return "红邮筒   ·   东侧停机位"
		Step.RETURN:return "瀑顶机场   →   柳树机场"
	return "终章   ·   把灯留给明天"

func target(where:Vector3) -> Array:
	if not tracking:return []
	if game.boats.active:
		var b=game.boats
		if step==Step.BUOYS and b.selected==1 and data.buoys!=7:
			var next:=nearest_buoy(b.helm.position)
			return [LIGHTS[next],SEA[next]]
		return ["返回泊位",b.DOCK[b.selected]]
	if game.balloon.active:return ["湖畔升降台",SPOTS[0]]
	if game.flying:
		if step in [Step.ASCENT,Step.POST] or (step==Step.RETURN and launched_from==0):return ["瀑顶机场",MARKS[0]]
		return ["柳树机场",game.plane.PARK]
	match step:
		Step.LETTER,Step.REPLY:return ["机场红邮筒",game.story.mailbox.global_position]
		Step.TRAILS:
			var i:=next_trail(where)
			return [TRAILS[i],SPOTS[i]]
		Step.BEACON:return ["海岬灯塔",game.rooms.ENTRY[11]]
		Step.CAVE:
			if not cave:return []
			var next:int=ledger.order()[data.notes]
			if where.distance_to(cave.ENTRY)>14 and where.distance_to(cave.EXIT)>14 and not cave.sheltered(where):
				return ["潮汐邮站",cave.ENTRY if where.distance_to(cave.ENTRY)<where.distance_to(cave.EXIT) else cave.EXIT]
			return [Log.TONES[next],cave.STANDS[next]]
		Step.BUOYS:return ["海燕救援艇",game.boats.BOARD[1]]
		Step.ASCENT,Step.RETURN:return ["云雀号",game.plane.position]
		Step.POST:
			if where.distance_to(POST)>90 and game.plane.position.distance_to(game.plane.PARK)<5.:
				return ["重返瀑顶",game.plane.position]
			return ["瀑顶邮筒",POST]
	return []

func prompt(p:Vector3) -> String:
	hot=-1
	if not tracking:return ""
	if step in [Step.LETTER,Step.REPLY] and p.distance_to(game.story.mailbox.global_position)<2.48:
		return "拆开挂号信" if step==Step.LETTER else "在信尾署名"
	if step==Step.TRAILS:
		if p.distance_to(SPOTS[1])<1.58 and not data.traces&Log.FOREST:return "翻检木屋抽屉"
		if p.distance_to(SPOTS[2])<2.05 and not data.traces&Log.MILL:return "校准风琴"
	if step==Step.CAVE and cave:
		for i in 3:
			if p.distance_to(cave.POINTS[i])<3.25:
				hot=i
				return "听"+Log.TONES[i]
	if step==Step.POST and p.distance_to(POST)<2.1:return "接通瀑顶收发机"
	return ""

func examine() -> bool:
	if not tracking or game.flying or prompt(game.player.position)=="":return false
	match step:
		Step.LETTER:open_envelope()
		Step.TRAILS:show_page("cabin" if game.player.position.distance_to(SPOTS[1])<2. else "mill")
		Step.CAVE:chime(hot)
		Step.POST:show_page("signal")
		Step.REPLY:show_page("reply")
	return true

func lines(i:int) -> Array:
	return [
		["我一直以为，第一次飞完夜航，第二次就不会怕了。","可今晚排班表上，山顶的守夜人那一栏空着。"],
		["我把明天第一炉的面包留了半条，给那个迟迟不肯下班的人。","她说她喜欢面包凉一点。其实是怕有人晚到。"],
		["木屋窗前那枝花是我插的。抽屉上有三张被风吹乱的纸。","先找写着清早的那一张，再读午后的，最后才是天黑。"],
		["伊诺问我，如果两个人都害怕，是谁先开口？","我说，你先喊我一声。叫出对方名字的时候，就已经有人跟你一起飞了。"],
		["南港那三枚浮标，我每年都刷漆。有人问，坏掉的铃留着做什么？","我把耳朵贴上去，里面都是好好回了家的人。"]
	][i]
