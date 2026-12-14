extends Control

const Grotto := preload("res://grotto.gd")
const SITES := [Vector3(121,9.31,100),Vector3(125,-2.38,166.75),Vector3(110.2,.85,155),Grotto.LOOKOUT]
const PLACES := ["灯塔小径","海窗下的邮船","旧信分拣柜","海岬观星台"]
const READ := ["拾起路边的描星纸","取下船舷上的纸船","翻看分拣柜里的信"]
const TITLES := ["灯塔下的影子","船舷边的纸折痕","寄给长大后的阿禾"]
const FRAGMENTS := [
	"阿禾　「妈妈，白天星星去哪儿了？」\n\n「去上班了。你把这张纸举起来。」\n\n光从三个针眼漏下来。阿禾伸出小指，在路上接住了一颗。",
	"船板缝里卡着一只纸船。沿折痕展开，能看见母女俩的铅笔字。\n\n「寄信的船也会迷路吗？」\n「会呀。所以你得替我画个家。」",
	"「阿禾，最后一班船靠岸那天，你在码头睡着了。我背你回家，你还攥着半截蓝铅笔。」\n\n信封背面，一行新墨迹还带着淡淡的茶渍。"
]
const TIPS := [
	"沿花径下坡，右手是上山的木桥。另一头通往海洞。",
	"桅杆顶的灯，对着纸上最高的针眼。船底还有两颗。",
	"信上画着一扇窗。那扇窗的轮廓，和观星仪上的刻线一样。"
]
const DIRS := ["沿碎石花径往灯塔走，留意南坡的野花。","找到洞里能看见船帆的缺口，沿木坡下到水边。","在贝壳和音叉之间，找红白篷下的信格。","沿着崖壁一侧的木桥上山，最高处有一架观星仪。"]
const SKY := [Vector2(-67,29),Vector2(71,40),Vector2(-16,-86)]
const HOME := [Vector2(-75,39),Vector2(59,56),Vector2(22,-80)]
const DRIFT := [Vector2i(2,-1), Vector2i(-2,1)]
const ROTATION := [10,3]
const CENTER := Vector2(265,253)
const PITCH := 24.
const RAD := 197.
const NIGHT := Color("#0a2837")
const HONEY := Color("#ffda89")
const FOAM := Color("#8be4d4")
const PETAL := Color("#ef8969")
const PALE := Color("#fff5d6")
const PEACOCK := Color("#296875")

enum Page { PAPER, INVENTORY, OPTICS, STAMP }

var ui
var game
var data: Dictionary
var page := Page.PAPER
var site := 0
var stage := 0
var turn := 0
var shift := Vector2i.ZERO
var replay := false
var _clock := 0.
var _dragging := false
var _anchor := Vector2.ZERO
var _initial := Vector2i.ZERO
var _last_draw := 0.
var art := Control.new()
var header: Label
var title: Label
var words: Label
var aside: Label
var caption: Label
var main: Button
var back: Button
var dials: Array[Button] = []


func setup(hud) -> void:
	ui = hud
	game = ui.game
	name = "Tideglass"
	var saved = game.journal.lantern.get("tideglass",{})
	data = saved.duplicate() if saved is Dictionary else {}
	for key in ["sheets","stage","turn"]:
		var value = data.get(key)
		var limit: int = {"sheets":7,"stage":1,"turn":11}[key]
		if not value is int or value < 0 or value > limit:
			data.erase(key)
	if not data.get("shift") is Vector2i:
		data.erase("shift")
	for key in ["started","gift"]:
		if not data.get(key) is bool:
			data.erase(key)
	if _complete():
		data.sheets = 7
	elif _sheets()!=7:
		for key in ["turn","shift","stage"]:
			data.erase(key)
	var sheet: Panel = ui._panel(self,Rect2(98,57,1084,606),Color("#0d2b35fc"),Color("#dbc491"))
	header = ui._text(sheet,"",Rect2(47,39,467,33),17,ui.MINT)
	title = ui._text(sheet,"",Rect2(46,88,480,55),31,ui.GOLD)
	words = ui._text(sheet,"",Rect2(48,171,464,222),20)
	aside = ui._text(sheet,"",Rect2(48,412,466,78),17,ui.MINT)
	for label in [words,aside]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		label.add_theme_constant_override("line_spacing",5)
	ui._place(sheet,art,Rect2(536,0,530,496))
	art.draw.connect(_paint)
	art.gui_input.connect(_lens_input)
	caption = ui._text(sheet,"",Rect2(557,515,482,53),18,ui.GOLD,true)
	main = ui._button(sheet,"tideglass_main","",Rect2(48,510,236,54),_act,true)
	back = ui._button(sheet,"tideglass_back","收起",Rect2(300,510,166,54),_leave)
	for i in 3:
		var label: String = ["左旋","提示","右旋"][i]
		var dial: Button = ui._button(sheet,"tideglass_"+str(i),label,Rect2(590+i*147,510,136,54),_adjust.bind(i-1))
		dial.tooltip_text = ["逆时针转一格 · Q","读一行铅笔字 · H","顺时针转一格 · R"][i]
		dials.append(dial)
	back.tooltip_text = "返回海岬 · Esc"
	visibility_changed.connect(_visibility)
	get_viewport().size_changed.connect(queue_redraw)
	_visibility()


func _visibility() -> void:
	_dragging = false
	set_process(is_visible_in_tree() and not game.plane.reduced_motion)


func _save() -> void:
	game.journal.lantern["tideglass"] = data
	game.journal.save_progress()


func _sheets() -> int:
	return data.get("sheets",0)


func _complete() -> bool:
	return data.get("gift",false) == true


func _nearest_missing(p: Vector3) -> int:
	var best := 3
	var distance := INF
	for i in 3:
		if _sheets() & (1 << i):
			continue
		var d := p.distance_squared_to(SITES[i])
		if d < distance:
			distance = d
			best = i
	return best


func target(location: Vector3) -> Array:
	if _complete() or (_sheets()==0 and data.get("started",false)!=true):
		return []
	var index := _nearest_missing(location)
	return [PLACES[index],SITES[index]]


func _directions() -> String:
	var index := _nearest_missing(game.player.position)
	var first := ""
	if site==3:
		first = "从观星台下坡。"
	elif site==0:
		first = "沿花径下到岔路。"
	elif index in [0,3]:
		first = "经过铜喇叭，从东口绕回岸上。"
	if site in [0,3] and index in [1,2]:
		first += "顺海边的木桥进洞。"
	return first+DIRS[index]


func _near(p: Vector3) -> int:
	if game.flying or game.balloon.active or game.boats.active or game.rooms.inside>=0 or game.speaker>=0:
		return -1
	for i in 4:
		if absf(p.y-SITES[i].y)>1.3:
			continue
		if p.distance_to(SITES[i]) < [3.4,2.24,2.13,2.61][i]:
			return i
	return -1


func prompt(p: Vector3) -> String:
	var i := _near(p)
	if i == -1:
		return ""
	if i == 3:
		return "重温海窗星图" if _complete() else "查看观星仪"
	return "重读描星纸" if _sheets() & (1<<i) else READ[i]


func examine() -> bool:
	if game.paused:
		return false
	site = _near(game.player.position)
	if site < 0:
		return false
	replay = false
	if site < 3:
		page = Page.PAPER
	elif _complete():
		page = Page.STAMP
	elif _sheets() != 7:
		page = Page.INVENTORY
	else:
		_load_plate(data.get("stage",0))
		turn = data.get("turn",turn)
		shift = data.get("shift",shift)
		shift = shift.clamp(Vector2i(-2,-2),Vector2i(2,2))
	_show_page()
	ui.set_mode(ui.PanelState.TIDEGLASS)
	main.grab_focus()
	_visibility()
	return true


func _load_plate(index: int) -> void:
	page = Page.OPTICS
	stage = index
	turn = ROTATION[stage]
	shift = DRIFT[stage]
	_dragging = false


func _show_page() -> void:
	var lens := page == Page.OPTICS
	for button in dials:
		button.visible = lens
	art.mouse_default_cursor_shape = Control.CURSOR_DRAG if lens else Control.CURSOR_ARROW
	art.tooltip_text = "拖动描星纸 · WASD   转动铜环 · 滚轮" if lens else ""
	main.tooltip_text = "确认 · E"
	caption.visible = not lens
	back.text = "收起"
	header.text = "海窗里的星图    /    "+PLACES[site]
	match page:
		Page.PAPER:
			title.text = TITLES[site]
			words.text = FRAGMENTS[site]
			var owned := bool(_sheets() & (1 << site))
			caption.text = ["小径上的光","一张旧船票","写了两次的信"][site]
			aside.text = TIPS[site]
			main.text = ("翻看纪念邮票" if _complete() else "核对描星纸") if owned else "收下描星纸"
			if not owned:
				back.text = "暂时放回"
		Page.INVENTORY:
			title.text = "白天也能看星星"
			var list := PackedStringArray()
			for i in 3:
				list.append(("已收好    " if _sheets() & (1<<i) else "还差一张    ")+PLACES[i])
			words.text = "铜框内夹着两张旧底片。对着天光，海面上的星星就浮了出来。\n\n"+"\n".join(list)
			aside.text = _directions()
			caption.text = "阿禾的描星册"
			main.text = "记下地点" if _sheets()==0 else "继续寻找"
			if _sheets()==7:
				main.text = "收好三张纸"
		Page.OPTICS:
			header.text = "海窗里的星图    /    "+("第一张底片" if stage==0 else "第二张底片")
			title.text = "海上的三盏灯" if stage==0 else "岸上的三盏灯"
			words.text = ("阿禾　「桅灯在上面。剩下那两盏，一盏是你的，一盏是我的。」" if stage==0 else "妈妈　「把船灯留在海上。再看看岸边，能找到咱家的窗吗？」")
			words.text += "\n\n铜环边刻着一行小字。\n「转动镜片，挪一挪描星纸。三个青色针眼，各藏一颗金星。」"
			_update_alignment()
		Page.STAMP:
			title.text = "窗里多了一颗星"
			header.text = "海窗里的星图    /    纪念邮票"
			words.text = "阿禾　「妈，轮到我开船了。你还会在窗边等我吗？」\n\n「会。灯绳长了，我坐着织毛衣也够得着。」\n\n邮票上，窗边的人果然牵着一根线。"
			aside.text = "已收藏《等船的窗》。回到观星台，还能让两张底片再相逢。"
			caption.text = "等船的窗    ·    海岬邮局"
			main.text = "再观一次" if site==3 else "重读这封信"
	art.queue_redraw()


func _act() -> void:
	match page:
		Page.PAPER:
			if _complete():
				page = Page.STAMP
			else:
				var bit := 1<<site
				if not (_sheets() & bit):
					data.sheets = _sheets() | bit
					_save()
					game.sound.effect("stamp")
				page = Page.INVENTORY
			_show_page()
		Page.INVENTORY:
			if not _sheets():
				data.started = true
				_save()
			_leave()
		Page.OPTICS:
			if turn!=0 or shift!=Vector2i.ZERO:
				_hint()
			elif stage==0:
				game.sound.effect("stamp",1.18)
				_load_plate(1)
				_remember()
				_show_page()
			else:
				if not replay:
					data.gift = true
					data.erase("stage")
					data.erase("shift")
					data.erase("turn")
					_save()
				game.sound.effect("stamp",1.32)
				page = Page.STAMP
				_show_page()
		Page.STAMP:
			if site==3:
				replay = true
				_load_plate(0)
			else:
				page = Page.PAPER
			_show_page()


func _remember() -> void:
	if replay:
		return
	data.stage = stage
	data.turn = turn
	data.shift = shift
	_save()


func _leave() -> void:
	if page==Page.OPTICS:
		_remember()
	ui.set_mode(ui.PanelState.PLAY)


func _hint() -> void:
	if turn!=0:
		aside.text = "铜环顶上的刻痕和小三角相遇时，方向就对了。再%s %d 格。" % ["左旋" if turn<=6 else "右旋",mini(turn,12-turn)]
	elif shift.x:
		aside.text = "角度刚好。把描星纸往%s挪 %d 格。" % ["左" if shift.x>0 else "右",absi(shift.x)]
	elif shift.y:
		aside.text = "只差一点了。再往%s挪 %d 格。" % ["上" if shift.y>0 else "下",absi(shift.y)]
	else:
		_update_alignment()


func _points() -> Array:
	return SKY if stage==0 else HOME


func _offset(p: Vector2) -> Vector2:
	return p.rotated(turn*TAU/12.)+Vector2(shift)*PITCH


func _update_alignment() -> void:
	var count := 0
	for p: Vector2 in _points():
		count += int(_offset(p).distance_to(p)<5.)
	aside.text = "星孔已重合    %d / 3" % count
	main.text = "验看星图"
	if count == 3:
		aside.text += "      "+("船灯亮了。" if stage==0 else "窗边有人在招手。")
		main.text = "换上第二张底片" if stage==0 else "揭开信封"
	art.queue_redraw()


func _adjust(delta: int) -> void:
	if delta==0:
		_hint()
		return
	turn = posmod(turn+delta,12)
	_update_alignment()


func _slide(next: Vector2i) -> void:
	next = next.clamp(Vector2i(-2,-2),Vector2i(2,2))
	if shift == next:
		return
	shift = next
	game.sound.effect("hover",1.16)
	_update_alignment()


func _lens_input(event: InputEvent) -> void:
	if page!=Page.OPTICS:
		return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			_dragging = event.pressed and event.position.distance_to(CENTER)<RAD
			_anchor = event.position
			_initial = shift
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_adjust(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
	elif event is InputEventMouseMotion and _dragging:
		_slide(_initial + Vector2i(((event.position-_anchor)/PITCH).round()))
	elif event is InputEventScreenTouch:
		_dragging = event.pressed and event.position.distance_to(CENTER)<RAD
		_anchor = event.position
		_initial = shift
	elif event is InputEventScreenDrag and _dragging:
		_slide(_initial + Vector2i(((event.position-_anchor)/PITCH).round()))
	art.accept_event()


func key_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_village"):
		_leave()
	elif event.is_action_pressed("examine"):
		_act()
	elif page==Page.OPTICS and event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode if event.physical_keycode else event.keycode:
			KEY_A: _slide(shift + Vector2i.LEFT)
			KEY_D: _slide(shift + Vector2i.RIGHT)
			KEY_W: _slide(shift + Vector2i.UP)
			KEY_S: _slide(shift + Vector2i.DOWN)
			KEY_Q: _adjust(-1)
			KEY_R: _adjust(1)
			KEY_H: _hint()


func _process(delta: float) -> void:
	_clock += delta
	if _clock-_last_draw>=.05:
		_last_draw = _clock
		art.queue_redraw()


# All coordinates on the painted dial are measured from the spindle.
func _poly(points: Array, tint: Color) -> void:
	art.draw_colored_polygon(PackedVector2Array(points),tint)


func _stroke(points: Array, tint: Color, width := 2.) -> void:
	art.draw_polyline(PackedVector2Array(points),tint,width,true)


func _star(center: Vector2, radius: float, tint: Color) -> void:
	var points := []
	for i in 8:
		points.append(center+Vector2.from_angle(i*PI/4.)*radius*(.235 if i%2 else 1.))
	_poly(points,tint)


func _paint() -> void:
	art.draw_set_transform(CENTER)
	if page==Page.STAMP:
		_stamp_border()
	else:
		art.draw_circle(Vector2(0,5),224,Color("#071d27"))
		art.draw_circle(Vector2.ZERO,222,Color("#a57442"))
		art.draw_circle(Vector2.ZERO,218,HONEY)
		art.draw_circle(Vector2.ZERO,216,Color("#143d47"))
		art.draw_arc(Vector2.ZERO,220,-2.87,-1.23,55,PALE,2.4,true)
		for i in 72:
			var direction := Vector2.from_angle(i*TAU/72)
			art.draw_line(direction*(201 if i%6==0 else 207),direction*212,HONEY if i%6==0 else PEACOCK,1.8,true)
		art.draw_circle(Vector2.ZERO,199,Color("#ca9253"))
	_sky()
	if page==Page.OPTICS:
		_overlay()
	elif page==Page.INVENTORY:
		for i in 3:
			var center := Vector2((i-1)*48,143)
			art.draw_circle(center,18,NIGHT)
			art.draw_arc(center,17,0,TAU,36,HONEY,1.5,true)
			_star(center,11.,HONEY if _sheets() & (1<<i) else PEACOCK)
	elif page==Page.STAMP:
		_postmark()
	art.draw_set_transform(Vector2.ZERO)


func _sky() -> void:
	var day := page==Page.PAPER and site==0
	var sunset := page==Page.PAPER and site==1
	var view := stage if page==Page.OPTICS else 0
	var sky := Color("#74bcbd") if day else (Color("#72496b") if sunset else Color("#102c46"))
	var rim := Color("#f9dfa1") if day else (Color("#f7ad77") if sunset else Color("#477f8b"))
	art.draw_circle(Vector2.ZERO,RAD,sky)
	# Circular segments let the sea, cloud banks and light end cleanly at the rim.
	for row in 24:
		var y := -113.+row*7.
		var w := sqrt(RAD*RAD-y*y)
		var k := (row+1.)/24.
		art.draw_line(Vector2(-w,y),Vector2(w,y),sky.lerp(rim,k*k),7.5)
	for i in 56:
		var p := Vector2.from_angle(i*2.39996)*(30.+fmod(27.42*i,154.))
		if p.y > 42.:
			continue
		if day and i%3:
			continue
		var alpha := .55+.25*cos(i*6.45+_clock*1.34)
		art.draw_circle(p,.81+fmod(i*1.21,1.12),Color(PALE,alpha))
		if i%9==0:
			_star(p,4.9,Color(PALE,alpha))
	if page!=Page.OPTICS:
		art.draw_circle(Vector2(78,-104),27,HONEY)
		if not day and not sunset:
			art.draw_circle(Vector2(68,-112),22,sky.lerp(rim,.02))
		for i in 5:
			var x := -111.+i*28
			var y := -84.+sin(i*1.2)*12
			_stroke([Vector2(x-9,y-3),Vector2(x-3,y-3),Vector2(x,y),Vector2(x+6,y-6),Vector2(x+10,y-6)],NIGHT if day else FOAM,1.5)
	var waves := Color("#347f86") if day else Color("#155064")
	_poly([Vector2(-192,41),Vector2(-135,9),Vector2(-108,18),Vector2(-71,-8),Vector2(-34,35),
		Vector2(44,36),Vector2(107,12),Vector2(148,16),Vector2(192,41)],Color("#39707a"))
	var bay := []
	for i in 75:
		var t := .21+i*(PI-.42)/74
		bay.append(Vector2.from_angle(t)*RAD)
	_poly(bay,waves)
	for i in 41:
		var y := 45.+fmod(23.17*i,145.)
		var w := sqrt(RAD*RAD-y*y)
		var x := sin(i*2.46+sin(_clock*.65)*.047)*w*.67
		var length := minf(w*.28,6.+fmod(i*27.41,42.))
		var color := Color(HONEY if x>37 and x<110 else FOAM,.25+fmod(i*.271,.39))
		art.draw_line(Vector2(x-length,y),Vector2(x+length,y),color,1.+fmod(i,2.),true)
	if page==Page.PAPER and site==0:
		_tower()
	elif page==Page.PAPER and site==1:
		_sail()
	elif page==Page.PAPER or page==Page.STAMP:
		_cottage()
	elif page==Page.INVENTORY:
		_tower()
		_sail()
	elif view==0:
		_sail()
	else:
		_cottage()


func _tower() -> void:
	_poly([Vector2(-184,63),Vector2(-161,29),Vector2(-118,11),Vector2(-73,23),Vector2(-37,67),
		Vector2(-104,76),Vector2(-166,69)],NIGHT)
	_poly([Vector2(-131,26),Vector2(-115,-58),Vector2(-86,-58),Vector2(-78,32)],PALE)
	for i in 2:
		var y := -49.+i*42
		_poly([Vector2(-117-i*7,y),Vector2(-85+i*4,y),Vector2(-83+i*4,y+21),Vector2(-121-i*7,y+21)],PETAL)
	art.draw_rect(Rect2(-122,-61,43,6),NIGHT)
	art.draw_rect(Rect2(-115,-85,29,24),NIGHT)
	art.draw_rect(Rect2(-111,-81,21,19),HONEY)
	art.draw_line(Vector2(-100,-80),Vector2(-100,-63),NIGHT,2.)
	_poly([Vector2(-124,-83),Vector2(-100,-102),Vector2(-77,-83)],PETAL)
	art.draw_line(Vector2(-100,-110),Vector2(-100,-100),NIGHT,3.)
	_star(Vector2(-100,-110),6,HONEY)


func _sail() -> void:
	var drift := 2.*sin(_clock*.95)
	var base := Vector2(11,55+drift)
	_poly([base+Vector2(-69,3),base+Vector2(72,-5),base+Vector2(50,22),base+Vector2(-48,25)],NIGHT)
	_stroke([base+Vector2(-69,1),base+Vector2(8,4),base+Vector2(72,-5)],PETAL,5.)
	art.draw_line(base+Vector2(-4,-125),base+Vector2(-4,3),PALE,3.2,true)
	_poly([base+Vector2(-10,-105),base+Vector2(-11,-9),base+Vector2(-68,-6)],Color("#ecc98c"))
	_poly([base+Vector2(3,-106),base+Vector2(63,-17),base+Vector2(3,-9)],PALE)
	_poly([base+Vector2(-4,-126),base+Vector2(37,-117),base+Vector2(-4,-108)],PETAL)
	for i in 5:
		art.draw_circle(base+Vector2(-35+i*17,12),2.65,HONEY)
	_star(base+Vector2(-4,-126),9.,PALE)


func _cottage() -> void:
	_poly([Vector2(-188,51),Vector2(-133,25),Vector2(-77,14),Vector2(41,14),Vector2(96,45),
		Vector2(128,76),Vector2(44,87),Vector2(-87,81),Vector2(-174,65)],NIGHT)
	for x in [-116,-96,85]:
		for i in 3:
			var y := -64.+i*23+sin(x)*18
			_poly([Vector2(x,y),Vector2(x-22-i*3,y+58),Vector2(x+20+i*3,y+58)],PEACOCK)
	art.draw_rect(Rect2(-61,-31,121,95),Color("#b66d55"))
	_poly([Vector2(-79,-25),Vector2(-4,-88),Vector2(79,-25)],NIGHT)
	_stroke([Vector2(-79,-27),Vector2(-4,-91),Vector2(79,-27)],PETAL,5.)
	art.draw_rect(Rect2(-44,-17,77,68),NIGHT)
	art.draw_rect(Rect2(-38,-12,66,58),HONEY)
	art.draw_line(Vector2(-5,-10),Vector2(-5,46),NIGHT,4.)
	art.draw_line(Vector2(-38,8),Vector2(28,8),NIGHT,3.)
	art.draw_circle(Vector2(9,21),7,NIGHT)
	art.draw_circle(Vector2(14,14),3.6,NIGHT)
	_poly([Vector2(0,44),Vector2(4,26),Vector2(12,25),Vector2(22,45)],NIGHT)
	_stroke([Vector2(6,30),Vector2(19,32),Vector2(23,22),Vector2(23,-8)],NIGHT,1.7)
	_star(Vector2(23,-7),4.5,PALE)
	art.draw_rect(Rect2(-51,51,92,6),PALE)


func _overlay() -> void:
	art.draw_circle(Vector2.ZERO,RAD,Color("#051928ab"))
	var pattern := _points()
	var mobile := []
	var fixed := []
	for p: Vector2 in pattern:
		fixed.append(p)
		mobile.append(_offset(p))
	_poly(mobile,Color("#7ef1d626"))
	_stroke(mobile+[mobile[0]],FOAM,1.8)
	# Three gold target stars and punched rings on the movable mica sheet.
	for i in 3:
		var q: Vector2 = fixed[i]
		var eye: Vector2 = mobile[i]
		art.draw_circle(q,14.,Color("#ffdc7c27"))
		_star(q,12.,HONEY)
		art.draw_circle(q,3.35,PALE)
		art.draw_arc(eye,14.,0,TAU,38,FOAM,2.9,true)
		if eye.distance_to(q)<5.:
			art.draw_arc(q,19.,0,TAU,32,HONEY,1.5,true)
	var d := Vector2.UP.rotated(turn*PI/6)
	var side := d.orthogonal()
	_poly([d*195-side*8,d*195+side*8,d*181],FOAM)
	_poly([Vector2(-7,-212),Vector2(7,-212),Vector2(0,-198)],HONEY)
	for i in range(-2,3):
		for j in range(-2,3):
			var dot := Vector2(i*PITCH,j*PITCH)
			art.draw_circle(dot,1.3,Color("#9ccac87a"))
	art.draw_arc(Vector2.ZERO,5,0,TAU,18,HONEY,1.6,true)
	art.draw_circle(Vector2(shift)*PITCH,3.,FOAM)


func _stamp_border() -> void:
	art.draw_rect(Rect2(-213,-213,426,426),PALE)
	for i in range(23):
		var x := -209.+19.*i
		for side in [-1,1]:
			art.draw_circle(Vector2(x,side*213),5.75,Color("#0d2b35"))
			art.draw_circle(Vector2(side*213,x),5.75,Color("#0d2b35"))
	art.draw_rect(Rect2(-199,-199,398,398),PEACOCK)
	art.draw_circle(Vector2.ZERO,198,HONEY)
	for x in [-1,1]:
		for y in [-1,1]:
			_star(Vector2(x*174,y*174),10,HONEY)


func _postmark() -> void:
	var seal := Vector2(148,131)
	art.draw_circle(seal,58,PETAL)
	for r in [49,53]:
		art.draw_arc(seal,r,0,TAU,64,PALE,1.7,true)
	art.draw_string(ui.title_font,seal+Vector2(-36,12),"08",HORIZONTAL_ALIGNMENT_CENTER,72,39,PALE)
	for i in 3:
		var points := []
		for j in 25:
			points.append(seal+Vector2(-51-5*j,10*i-10+sin(.42*j)*3.))
		_stroke(points,Color(PALE,.85),2.25)


func _draw() -> void:
	var viewport := get_viewport_rect().size
	var factor := minf(viewport.x/1280.,viewport.y/720.)
	var margin := (viewport/maxf(factor,.001)-Vector2(1280,720))*.5
	draw_rect(Rect2(-margin,Vector2(1280,720)+2.*margin),Color("#06161f99"))
