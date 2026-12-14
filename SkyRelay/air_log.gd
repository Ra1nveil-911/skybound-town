extends Control

const Summit = preload("res://summit.gd")
const LESSONS := ["一杯热茶", "湖畔的风", "轻羽落地"]
const LIMITS := [65.0, 85.0, 60.0]
const LANDMARKS := [Vector3(14.9,62,5.2), Vector3(13,62,67.3)]
const PLACES := ["湖边栈桥", "麦田风车"]
const TASKS := [
	"向南飞过瀑布。海拔 53 至 77 米时，保持机翼平稳，连续平飞 3 秒。\n\n伊诺把茶杯放在后座。他说，山下等信的人也想喝一口热的。",
	"先飞过湖边栈桥，再飞过麦田风车。海拔 46 至 92 米，离地标中心 18 米内。\n\n栈桥的钓线在晃，麦穗却纹丝不动。两处的风，今天往哪边吹？",
	"从瀑顶起飞，绕回同一条跑道。接地前至少手动飞行 2 秒，离中线不超过 2.5 米，下沉速度不超过 1.6 米每秒。\n\n后座有一盒刚出炉的果挞。"
]
const TIPS := [
	"起飞后松开油门，等机头自然放平。稳住后可辅助返场。",
	"前两站手动飞行。掠过风车后，可辅助返场。",
	"可先辅助对准跑道。接手后先平飞，过入口白线再下降，接地后刹停。"
]
const DRILLS := [
	"练习时，爬升到海拔 50 米即可返场。",
	"练习时，两处地标都放宽到 35 米，高度不限。",
	"练习时，只需在瀑顶机场着陆并停稳。"
]
const NOTES := [
	"“茶还是热的。”伊诺把另一只杯子推到你手边。",
	"栈桥和麦田各寄来一根蓝丝带。它们在邮筒上打了个结。",
	"果挞一个也没碎。伊诺挑了颗最大的草莓，留给了你。"
]
const ENDING := "伊诺在末页写着：“以前看见云雀号回来，我才敢关灯。现在有人陪我等了。”"
enum Phase { IDLE, READY, FLIGHT, ROLLOUT }

var ui
var game
var plane
var phase := Phase.IDLE
var tracking: bool:
	get: return phase != Phase.IDLE
var lesson := -1
var selected := 0
var practice := false
var elapsed := 0.0
var steady := 0.0
var manual := 0.0
var passed := 0
var stamps := 0
var best: Array[int] = [0,0,0]
var _tabs: Array[Button] = []
var _summary: Label
var _heading: Label
var _body: Label
var _advice: Label
var _postscript: Label
var _record: Label
var _seal: Control
var _cancel_button: Button


func setup(hud) -> void:
	ui = hud
	game = ui.game
	plane = game.plane
	name = "AirLog"
	_read_book()
	plane.took_off.connect(_depart)
	plane.landed.connect(_touchdown)
	var sheet = ui._panel(self, Rect2(254,57,772,606), Color("#102e38fc"), Color("#dcb477"))
	ui._text(sheet, "瀑顶邮台     /     试飞记录", Rect2(36,22,320,26), 16, ui.MINT)
	ui._text(sheet, "云雀号的试飞簿", Rect2(34,51,387,51), 32, ui.GOLD)
	_summary = ui._text(sheet, "", Rect2(429,58,242,38), 18, ui.CREAM, true)
	_seal = Control.new()
	ui._place(sheet, _seal, Rect2(664,29,73,73))
	_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal.draw.connect(_draw_seal)
	for i in 3:
		var tab: Button = ui._button(sheet, "air_log_page"+str(i), "", Rect2(36+i*236,119,226,51), _select.bind(i))
		tab.add_theme_font_size_override("font_size",18)
		_tabs.append(tab)
	_heading = ui._text(sheet, "", Rect2(37,189,343,35), 21, ui.CREAM)
	_record = ui._text(sheet, "", Rect2(379,190,358,34), 17, ui.GOLD)
	_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_body = ui._text(sheet, "", Rect2(37,239,696,125), 19, ui.CREAM)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_body.add_theme_constant_override("line_spacing",4)
	_advice = ui._text(sheet, "", Rect2(37,367,698,67), 17, ui.MINT)
	_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_postscript = ui._text(sheet, "", Rect2(37,442,698,59), 17, ui.GOLD)
	_postscript.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui._button(sheet,"air_log_main","开始挑战",Rect2(36,520,201,53),_accept.bind(false),true)
	ui._button(sheet,"air_log_drill","不限时练习",Rect2(247,520,193,53),_accept.bind(true))
	_cancel_button = ui._button(sheet,"air_log_cancel","撤销",Rect2(450,520,120,53),_cancel)
	ui._button(sheet,"air_log_close","合上",Rect2(580,520,156,53),_close)
	_select(0)


func _draw_seal() -> void:
	var hub := Vector2(36,36)
	var ink: Color = ui.GOLD if stamps == 7 else ui.MINT
	_seal.draw_arc(hub,33,0,TAU,64,ink,1.5,true)
	for i in 3:
		var a := -PI/2 + i*TAU/3.
		_seal.draw_arc(hub,27,a+.077,a+TAU/3.-.077,28,ink if stamps & (1<<i) else Color("#385863"),4.0,true)
	for i in 8:
		var v := Vector2.UP.rotated(i*PI/4.)
		var w := v.orthogonal()*3.
		var length := 20 if i%2==0 else 11
		_seal.draw_colored_polygon(PackedVector2Array([hub-w,hub+v*length,hub+w]),ink)
	_seal.draw_circle(hub,4.,ui.COPPER)


func _read_book() -> void:
	var page = game.journal.lantern.get("air_log",{})
	if not page is Dictionary:
		return
	var mask = page.get("stamps",0)
	stamps = mask & 7 if mask is int and mask >= 0 else 0
	var times = page.get("best",[])
	if times is Array:
		for i in mini(times.size(),3):
			if times[i] is int and times[i] > 0 and times[i] <= LIMITS[i]*100:
				best[i] = times[i]
				stamps |= 1<<i


func _select(index: int) -> void:
	selected = wrapi(index,0,3)
	var count := 0
	for i in 3:
		if stamps & (1<<i):
			count += 1
		var tab := _tabs[i]
		tab.text = "%02d   %s%s" % [i+1, LESSONS[i], "   已盖章" if stamps & (1<<i) else ""]
		tab.add_theme_stylebox_override("normal", ui._box(Color("#285561") if i==selected else Color("#183941"), ui.GOLD if i==selected else Color("#4a6871")))
		tab.add_theme_color_override("font_color", ui.GOLD if i==selected else ui.CREAM)
	_summary.text = "双翼勋章  ·  三枚齐了" if stamps==7 else "已收集   %d / 3   枚航印"%count
	_heading.text = "瀑顶起降    ·    限时 %d 秒" % int(LIMITS[selected])
	_record.text = "最快  %.2f 秒" % (best[selected]*.01) if best[selected] else "尚无计时成绩"
	_body.text = TASKS[selected]
	_advice.text = TIPS[selected]+"\n"+DRILLS[selected]+"不限时，可全程辅助。"
	_postscript.text = ENDING if stamps==7 else (NOTES[selected] if stamps & (1<<selected) else "练习也能盖章。三枚航印集齐后，伊诺会在末页留一封短信。")
	if tracking:
		_postscript.text = "本次试飞   ·   "+LESSONS[lesson]+("  ·  练习" if practice else "  ·  计时")+"。起飞前可以换一页。"
	_cancel_button.disabled = not tracking
	_cancel_button.visible = tracking
	ui.buttons.air_log_close.position.x = 580 if tracking else 450
	ui.buttons.air_log_close.size.x = 156 if tracking else 286
	_seal.queue_redraw()


func _busy() -> bool:
	if game.lantern.tracking or game.gale.tracking or game.echo.tracking or game.gale.running or game.echo.active_clock:
		return true
	# A sealed letter is also the fallback navigation goal during free exploration.
	if game.story.stage == game.story.Stage.SEALED:
		return game.story.data.get("follow",false) == true
	return game.story.tracked()


func prompt(p: Vector3) -> String:
	if game.flying or not plane.at_summit() or p.distance_to(Summit.MAILBOX) > 2.35:
		return ""
	if _busy() or game.boats.active or game.balloon.active or game.rooms.inside >= 0:
		return ""
	return "翻开试飞簿"


func examine() -> bool:
	if game.paused or prompt(game.player.position).is_empty():
		return false
	_select(lesson if tracking else selected)
	ui.set_mode(ui.PanelState.AIR_LOG)
	return true


func key_input(event: InputEvent) -> void:
	if ui.mode != ui.PanelState.AIR_LOG:
		return
	if event.is_action_pressed("pause_village"):
		_close()
	elif event.is_action_pressed("examine"):
		_accept(false)
	elif event.is_action_pressed("door"):
		_accept(true)
	elif event.is_action_pressed("strafe_left"):
		_select(selected-1)
	elif event.is_action_pressed("strafe_right"):
		_select(selected+1)
	elif event is InputEventKey and event.pressed and not event.echo:
		var index: int = event.physical_keycode-KEY_1
		if index in [0,1,2]:
			_select(index)


func _close() -> void:
	ui._begin()


func _cancel() -> void:
	_reset()
	_close()
	game._note("合上试飞簿，等下一个好天气。")


func _accept(drill: bool) -> void:
	if ui.mode != ui.PanelState.AIR_LOG or prompt(game.player.position).is_empty():
		return
	_reset()
	lesson = selected
	practice = drill
	phase = Phase.READY
	_close()
	game._note(LESSONS[lesson]+"   ·   在瀑顶机场登机，起飞后开始试飞。")


func _reset() -> void:
	phase = Phase.IDLE
	lesson = -1
	practice = false
	elapsed = 0.
	steady = 0.
	manual = 0.
	passed = 0


func _depart() -> void:
	if not tracking:
		return
	if phase != Phase.READY or _busy() or not Summit.on_runway(plane.position):
		_reset()
		return
	phase = Phase.FLIGHT
	game._note(DRILLS[lesson] if practice else TIPS[lesson])


func _touchdown() -> void:
	if phase != Phase.FLIGHT:
		return
	if _busy():
		_reset()
	elif not plane.at_summit():
		_fail("这趟要回到瀑顶机场。")
	elif lesson==0 and passed<1:
		_fail("还差一段平稳的飞行。")
	elif lesson==1 and passed<2:
		_fail("还有地标没飞过。")
	elif lesson==2 and not practice and (manual<2.0 or plane.guidance!=plane.Guidance.MANUAL):
		_fail("下次提前两秒接手。")
	elif lesson==2 and not practice and absf(plane.position.x-Summit.CENTRE.x)>2.5:
		_fail("下次靠近跑道中线。")
	elif lesson==2 and not practice and plane.touchdown_rate>1.6:
		_fail("下次再轻一点。")
	else:
		phase = Phase.ROLLOUT


func _fail(message: String) -> void:
	_reset()
	game._note(message+"  邮台随时可以重试。")


func _finish() -> void:
	var unlocked := stamps != 7
	stamps |= 1<<lesson
	var centis := maxi(1,roundi(elapsed*100))
	if not practice and (not best[lesson] or centis<best[lesson]):
		best[lesson] = centis
	game.journal.lantern["air_log"] = {"stamps":stamps, "best":best.duplicate()}
	game.journal.save_progress()
	var result: String = "双翼勋章   ·   伊诺在末页给你留了封信。" if unlocked and stamps==7 else NOTES[lesson]
	var mark := "练习盖章" if practice else "%.2f 秒"%(centis*.01)
	_reset()
	game.sound.effect("stamp")
	game._note(mark+"   ·   "+result)


func advance(dt: float) -> void:
	if not tracking or game.paused:
		return
	if _busy() or plane.last_impact>0 or game.boats.active or game.balloon.active:
		_reset()
		return
	if phase == Phase.READY:
		if not plane.at_summit() or (not game.flying and game.player.position.distance_to(Summit.CENTRE)>66):
			_reset()
		return
	if phase == Phase.ROLLOUT:
		if not plane.at_summit():
			_reset()
		elif game.can_leave() or not game.flying:
			_finish()
		return
	if not game.flying or not plane.airborne:
		_reset()
		return
	elapsed += dt
	if not practice and elapsed > LIMITS[lesson]:
		_fail("本次计时结束。")
		return
	var by_hand: bool = plane.guidance == plane.Guidance.MANUAL
	manual = manual+dt if by_hand else 0.
	if not by_hand and not practice:
		steady = 0.
		return
	var p: Vector3 = plane.position
	if lesson==0 and passed==0:
		var level: bool = absf(plane.climb)<=1.4 and absf(plane.bank)<.14
		var south: bool = -plane.basis.z.z > .91
		steady = steady+dt if level and south and p.y>=53 and p.y<=77 else 0.
		if (practice and p.y>=50) or steady>=3.0:
			passed = 1
			game.sound.effect("bell1")
			game._note("杯里的茶没洒。回瀑顶机场吧。")
	elif lesson==1 and passed<2:
		var offset: Vector3 = p-LANDMARKS[passed]
		var within := Vector2(offset.x,offset.z).length() <= (35.0 if practice else 18.0)
		if within and (practice or (p.y>=46 and p.y<=92)):
			passed += 1
			game.sound.effect("bell"+str(passed))
			game._note("看见栈桥了。下一站，麦田风车。" if passed==1 else "两根丝带都收到了。回瀑顶机场吧。")


func target(_location: Vector3) -> Array:
	if not tracking or _busy():
		return []
	if phase==Phase.READY:
		return ["云雀号",plane.position] if not game.flying else ["瀑顶起飞",Summit.CENTRE]
	if phase==Phase.FLIGHT:
		if lesson==0 and passed==0:
			return ["向南平飞",Vector3(68,62,75)]
		if lesson==1 and passed<2:
			return [PLACES[passed],LANDMARKS[passed]]
	return ["瀑顶机场",Summit.CENTRE]


func detail() -> String:
	if not tracking:
		return ""
	if phase==Phase.READY:
		return LESSONS[lesson]+("  ·  练习" if practice else "  ·  起飞计时")
	if phase==Phase.ROLLOUT:
		return "平稳刹停后盖章"
	var clock := "练习" if practice else "余 %d秒"%ceili(LIMITS[lesson]-elapsed)
	var height := roundi(plane.position.y)
	if lesson==0 and not passed:
		if practice:
			return "海拔 %d / 50 米"%height
		if height<53 or height>77:
			return clock+"  ·  海拔 %d / 53~77米"%height
		return clock+"  ·  平飞 %.1f / 3秒"%steady
	if lesson==1 and passed<2:
		return clock+"  ·  %d/2  ·  海拔 %d米"%[passed,height]
	if lesson==2 and not practice and plane.basis.z.z>.9 and plane.position.z < -78:
		if plane.guidance==plane.Guidance.RETURNING:
			return clock+"  ·  现在接手，先平飞"
		if plane.position.z > -104:
			return clock+"  ·  到入口白线再下降"
		return clock+"  ·  手动下降 %.1f / 2秒"%minf(2.,manual)
	return clock+"  ·  可辅助返场"
