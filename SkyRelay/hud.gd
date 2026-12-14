extends CanvasLayer

const INK := Color("#142e39")
const CREAM := Color("#fff7df")
const MINT := Color("#9ce4d3")
const GOLD := Color("#ffd57b")
const COPPER := Color("#ed8855")
const DEEP := Color("#102a34ef")
const GHOST := Color("#102b36ca")
const MUTED := Color("#c0d5d8")
const Chart = preload("res://chart.gd")
const Emblem = preload("res://emblem.gd")
enum PanelState { PLAY, TITLE, PAUSE, SETTINGS, JOURNAL, LETTER, GALE, ECHO, ATLAS, COUNTER, LANTERN, TIDEGLASS, AIR_LOG, ALBUM }
var album:=preload("res://passport.gd").new()
var tideglass:=preload("res://tideglass.gd").new()
var air_log:=preload("res://air_log.gd").new()
var echo_panel := preload("res://echo_panel.gd").new()
var lantern_panel:=preload("res://lantern_panel.gd").new()
var atlas := preload("res://atlas.gd").new()
var chapter_marks:Array[Label]=[]
var gale_panel := preload("res://gale_panel.gd").new()
var countdown:Label
var report:Label
var letter_panel := preload("res://letter_panel.gd").new()
var mode := PanelState.PLAY
var previous := PanelState.PLAY
var game
var canvas := Control.new()
var walking := Control.new()
var panel_layer := Control.new()
var dialogue := Panel.new()
var chart := Chart.new()
var headline: Label
var detail: Label
var toast: Label
var hint: Label
var speaker: Label
var line: Label
var next: Label
var time: Label
var target: Label
var gauges := Panel.new()
var speed: Label
var altitude: Label
var flight_state: Label
var panels := {}
var buttons := {}
var objective_rows := []
var summary: Label
var title_camera := Camera3D.new()
var time_passed := 0.0
var title_font := SystemFont.new()
var ui_font := SystemFont.new()
var compass_bearing: Label
var save_path := "user://preferences.cfg"
var focus_button: Button
var quitting := false
var smooth_fps := true
var shade := TextureRect.new()
var modal_backs: Array[ColorRect] = []


func _box(color: Color, border := Color.TRANSPARENT, radius := 6) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	if border.a > 0:
		box.set_border_width_all(1)
		box.border_color = border
	return box


func _place(parent: Node, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size


func _panel(parent: Node, rect: Rect2, color: Color, border := Color.TRANSPARENT) -> Panel:
	var panel := Panel.new()
	_place(parent, panel, rect)
	panel.add_theme_stylebox_override("panel", _box(color, border))
	return panel


func _text(parent: Node, value: String, rect: Rect2, font_size: int, color := CREAM, centered := false) -> Label:
	var label := Label.new()
	_place(parent, label, rect)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = value
	label.add_theme_font_override("font", ui_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color",color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _button(parent: Node, key: String, label: String, rect: Rect2, action: Callable, primary := false) -> Button:
	var button := Button.new()
	_place(parent, button, rect)
	button.text = label
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font",ui_font)
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", INK if primary else CREAM)
	button.add_theme_color_override("font_focus_color", INK if primary else CREAM)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color",INK)
	button.add_theme_stylebox_override("normal", _box(GOLD if primary else Color("#1b3c46e8"), Color("#d1e9e038")))
	button.add_theme_stylebox_override("hover",_box(CREAM))
	button.add_theme_stylebox_override("pressed",_box(MINT))
	button.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT, CREAM))
	button.mouse_entered.connect(func(): game.sound.effect("hover"))
	button.pressed.connect(func():
		game.sound.effect("accept")
		action.call()
	)
	buttons[key] = button
	return button


func setup(owner_game: Node3D) -> void:
	game = owner_game
	name = "FlightDesk"
	title_font.font_names = ["Georgia","Constantia","Times New Roman"]
	title_font.font_weight = 700
	ui_font.font_names = ["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","Segoe UI"]
	ui_font.font_weight = 550
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(canvas,walking,Rect2(0,0,1280,720))
	walking.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_overlay()
	_build_dialogue()
	_place(canvas,panel_layer,Rect2(0,0,1280,720))
	_build_title()
	_build_pause()
	_build_settings()
	_build_journal()
	_place(panel_layer,letter_panel,Rect2(0,0,1280,720))
	panels[PanelState.LETTER]=letter_panel
	letter_panel.setup(self)
	_place(panel_layer,gale_panel,Rect2(0,0,1280,720))
	panels[PanelState.GALE]=gale_panel
	gale_panel.setup(self)
	for panel in [echo_panel,atlas,lantern_panel,tideglass,air_log,album]:
		_place(panel_layer,panel,Rect2(0,0,1280,720))
		panel.setup(self)
	panels[PanelState.ECHO]=echo_panel
	panels[PanelState.LANTERN]=lantern_panel
	panels[PanelState.ATLAS]=atlas
	panels[PanelState.TIDEGLASS]=tideglass
	panels[PanelState.AIR_LOG]=air_log
	panels[PanelState.ALBUM]=album
	game.counter.setup(self)
	game.add_child(title_camera)
	title_camera.name = "NestOverview"
	title_camera.fov = 49
	game.get_viewport().size_changed.connect(_resize)
	_resize()
	_update_title_camera()
	set_mode(PanelState.TITLE)


func _resize() -> void:
	var visible_size := get_viewport().get_visible_rect().size
	var factor := minf(visible_size.x / 1280.0, visible_size.y / 720.0)
	for part in [walking, panel_layer]:
		part.scale = Vector2.ONE * factor
		part.position = (visible_size - Vector2(1280,720)*factor) * .5


	var extra := (visible_size / factor - Vector2(1280,720)) * .5
	letter_panel.lens_mask.position = -extra
	letter_panel.lens_mask.size = visible_size / factor
	echo_panel.shade.position=-extra
	echo_panel.shade.size=visible_size/factor
	if mode==PanelState.ECHO and echo_panel.page=="scope":echo_panel.aim_camera()
	for screen in modal_backs:
		screen.position = -extra
		screen.size = Vector2(1280,720) + extra * 2
		var body := screen.get_child(0) as Panel
		body.position = (screen.size - body.size) * .5
	shade.position = -extra
	shade.size = Vector2(760 + extra.x,720 + extra.y)
	if visible_size.x / visible_size.y < 1.6:
		title_camera.fov = 57
	else:
		title_camera.fov = 49


func _build_title() -> void:
	var title := Control.new()
	_place(panel_layer,title,Rect2(0,0,1280,720))
	panels[PanelState.TITLE] = title
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#0a222ee6"),Color("#122b35aa"),Color("#14273300")])
	gradient.offsets = PackedFloat32Array([0,.39,1])
	var backdrop := GradientTexture2D.new()
	backdrop.gradient = gradient
	backdrop.width = 720
	backdrop.height = 8
	backdrop.fill_to = Vector2(1,0)
	shade.texture = backdrop
	_place(title, shade,Rect2(0,0,760,720))
	var wings := Emblem.new()
	_place(title,wings,Rect2(76,50,144,36))
	var logo := _text(title,"SKYBOUND",Rect2(72,85,530,85),71)
	logo.add_theme_font_override("font",title_font)
	var town := _text(title,"TOWN",Rect2(72,160,500,88),79)
	town.add_theme_font_override("font",title_font)
	_text(title,"云端童话镇",Rect2(79,250,300,42),26,GOLD)
	_button(title,"start","开始探索",Rect2(78,303,390,52),_begin,true)
	for i in 4:
		var text:String=["第一章    寄给明天的信","第二章    暴风眼里的灯塔","第三章    初雪峰的回声","第四章    把灯留给明天"][i]
		var b:=_button(title,["letters","storm","echo","homeward"][i],text,Rect2(78,369+57*i,390,50),chapter.bind(i))
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("h_separation",0)
		b.text="   "+text
		var badge:=_text(b,"",Rect2(275,0,104,52),15,MINT,true)
		b.mouse_entered.connect(func():badge.add_theme_color_override("font_color",INK))
		b.mouse_exited.connect(func():badge.add_theme_color_override("font_color",MINT))
		chapter_marks.append(badge)
	_button(title,"settings","设置",Rect2(78,607,188,47),_settings)
	_button(title,"quit","退出游戏",Rect2(280,607,188,47),_quit)


func chapter(i:int) -> void:
	match i:
		0:open_letter("record")
		1:open_gale("record")
		2:open_echo("record")
		3:open_lantern("record")


func update_chapters() -> void:
	var states:Array=[game.story.stage,game.gale.step,game.echo.step,game.lantern.step]
	var ends:Array=[game.story.Stage.COMPLETE,game.gale.Step.COMPLETE,game.echo.Step.COMPLETE,game.lantern.Step.COMPLETE]
	for i in states.size():
		chapter_marks[i].text="未开始" if states[i]==0 else ("已完成" if states[i]==ends[i] else "进行中")
	buttons.start.text="开始探索" if states==[0,0,0,0] else "继续探索"


func open_map() -> void:
	atlas.open(mode if mode in [PanelState.PAUSE,PanelState.JOURNAL] else PanelState.PLAY)
	set_mode(PanelState.ATLAS)


func open_lantern(page:String) -> void:
	if page=="record":lantern_panel.source=mode if mode in [PanelState.TITLE,PanelState.JOURNAL] else PanelState.PLAY
	set_mode(PanelState.LANTERN)
	lantern_panel.present(page)


func open_echo(page:String) -> void:
	if page=="record":echo_panel.source=mode if mode in [PanelState.TITLE,PanelState.JOURNAL] else PanelState.PLAY
	set_mode(PanelState.ECHO)
	echo_panel.present(page)
	if page=="scope":
		game.player.adventurer.hide()
		echo_panel.focus.grab_focus()
	elif page=="finish":game.echo.stage_finale()
	else:echo_panel.primary.grab_focus()


func _build_overlay() -> void:
	var task := _panel(walking,Rect2(26,24,291,89),GHOST,Color("#e2f9eb35"))
	headline = _text(task,"",Rect2(17,9,258,33),20)
	detail = _text(task,"",Rect2(17,46,258,26),15,MINT)
	time = _text(walking,"",Rect2(1100,187,145,30),16,CREAM,true)
	time.add_theme_constant_override("outline_size",5)
	time.add_theme_color_override("font_outline_color",INK)
	chart.game = game
	_place(walking,chart,Rect2(1093,24,160,160))
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target = _text(walking,"",Rect2(413,23,454,36),19,GOLD,true)
	_place(walking,gauges,Rect2(26,586,358,108))
	gauges.add_theme_stylebox_override("panel",_box(GHOST,Color("#d1e9e047")))
	_text(gauges,"空速  km/h",Rect2(17,9,134,24),14,MINT)
	_text(gauges,"离地高度  m",Rect2(132,9,140,24),14,MINT)
	speed = _text(gauges,"",Rect2(16,31,100,51),35)
	altitude = _text(gauges,"",Rect2(132,31,114,51),35)
	compass_bearing = _text(gauges,"",Rect2(248,17,98,40),22,GOLD,true)
	flight_state = _text(gauges,"",Rect2(16,76,325,26),14,CREAM)
	hint = _text(walking,"",Rect2(305,627,670,49),19,CREAM,true)
	toast = _text(walking,"",Rect2(249,89,782,43),19,CREAM,true)
	countdown=_text(walking,"",Rect2(472,545,336,60),32,GOLD,true)
	report=_text(walking,"",Rect2(26,119,294,34),16,CREAM)
	for item in [hint,toast,target,countdown,report]:
		item.add_theme_constant_override("outline_size",6)
		item.add_theme_color_override("font_outline_color",Color("#112b35df"))


func _build_dialogue() -> void:
	_place(walking,dialogue,Rect2(246,503,788,183))
	dialogue.add_theme_stylebox_override("panel",_box(DEEP, Color("#ebc98e97")))
	speaker = _text(dialogue,"",Rect2(30,13,722,35),22,GOLD)
	line = _text(dialogue,"",Rect2(30,51,730,77),20)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next = _text(dialogue,"",Rect2(507,132,249,31),16,MINT)
	next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dialogue.hide()


func _modal(state: PanelState, title: String, rect: Rect2) -> Panel:
	var screen := ColorRect.new()
	screen.color = Color("#081e2b91")
	modal_backs.append(screen)
	_place(panel_layer,screen,Rect2(0,0,1280,720))
	panels[state] = screen
	var body := _panel(screen,rect,DEEP,Color("#bef8db65"))
	_text(body,title,Rect2(30,24,rect.size.x-60,46),27,GOLD)
	return body


func _build_pause() -> void:
	var body := _modal(PanelState.PAUSE,"暂停",Rect2(448,117,384,487))
	_button(body,"resume","继续探索",Rect2(32,91,320,50),_begin,true)
	_button(body,"journal","飞行手记",Rect2(32,152,155,50),_journal)
	_button(body,"pause_map","环岛图",Rect2(197,152,155,50),open_map)
	_button(body,"pause_settings","设置",Rect2(32,213,320,50),_settings)
	_button(body,"rescue","返回停机坪",Rect2(32,274,320,50),_rescue)
	_button(body,"title","回到主菜单",Rect2(32,335,320,50),_title)
	_button(body,"leave","退出游戏",Rect2(32,396,320,50),_quit)


func _build_settings() -> void:
	var body := _modal(PanelState.SETTINGS,"设置",Rect2(372,117,536,487))
	var config := ConfigFile.new()
	config.load(save_path)
	for i in 2:
		var key: String = ["volume","sensitivity"][i]
		_text(body,["总音量","视角灵敏度"][i],Rect2(34,85+i*57,185,39),18)
		var slider := HSlider.new()
		_place(body,slider,Rect2(206,95+i*57,278,29))
		slider.min_value = 0 if i == 0 else .25
		slider.max_value = 1 if i == 0 else 2.0
		slider.step = .025
		slider.value = config.get_value("options",key, .68 if i == 0 else 1.0)
		for part in ["slider", "grabber_area", "grabber_area_highlight"]:
			var style := _box(Color("#496976") if part == "slider" else GOLD, Color.TRANSPARENT, 3)
			style.content_margin_top = 3
			style.content_margin_bottom = 3
			slider.add_theme_stylebox_override(part,style)
		_apply_option(key,slider.value)
		slider.value_changed.connect(func(v):_apply_option(key,v))
	for i in 5:
		var key: String = ["cycle","shadows","reduced","smooth_fps","dynamic"][i]
		var switch := CheckButton.new()
		_place(body,switch,Rect2(34,182+i*41,461,39))
		switch.text = ["昼夜交替","动态阴影","减弱镜头晃动","稳定帧率上限  ·  60 FPS","动态天气"][i]
		switch.add_theme_font_override("font",ui_font)
		switch.add_theme_font_size_override("font_size",18)
		switch.button_pressed = config.get_value("options", key, i != 2)
		_apply_option(key,switch.button_pressed)
		switch.toggled.connect(func(value):_apply_option(key,value))
	_button(body,"back","完成",Rect2(34,396,468,52),_back,true)


func _apply_option(key: String, value: Variant) -> void:
	match key:
		"volume": game.sound.volume = value
		"sensitivity": game.player.sensitivity = value
		"cycle": game.weather.cycle = value
		"dynamic": game.weather.dynamic = value
		"shadows": game.get_node("Sun").shadow_enabled = value
		"reduced": game.plane.reduced_motion = value
		"smooth_fps":
			smooth_fps = value
			if DisplayServer.get_name() != "headless":Engine.max_fps = 60 if value else 0


func _save_options() -> void:
	var config := ConfigFile.new()
	var values := {"volume":game.sound.volume, "sensitivity":game.player.sensitivity,
		"cycle":game.weather.cycle, "shadows":game.get_node("Sun").shadow_enabled,
		"reduced":game.plane.reduced_motion, "smooth_fps":smooth_fps,"dynamic":game.weather.dynamic}
	for key in values:
		config.set_value("options",key,values[key])
	config.save(save_path)


func _build_journal() -> void:
	var body := _modal(PanelState.JOURNAL,"飞行手记",Rect2(300,46,680,628))
	_button(body,"journal_map","环岛图",Rect2(492,22,155,45),open_map)
	_button(body,"letter_notes","寄给明天的信",Rect2(24,86,150,46),chapter.bind(0))
	_button(body,"gale_notes","暴风眼里的灯塔",Rect2(182,86,156,46),chapter.bind(1))
	_button(body,"echo_notes","初雪峰的回声",Rect2(346,86,150,46),chapter.bind(2))
	_button(body,"lantern_notes","把灯留给明天",Rect2(504,86,150,46),chapter.bind(3))
	for k in ["letter_notes","gale_notes","echo_notes","lantern_notes"]:buttons[k].add_theme_font_size_override("font_size",17)
	summary = _text(body,"",Rect2(33,142,614,32),17,MINT)
	for i in 5:
		var label := _text(body,"",Rect2(35,184+i*63,360,48),18)
		var choice := _button(body,"stamp%d"%i,"追踪",Rect2(460,185+i*63,186,43),_track.bind(i))
		objective_rows.append([label,choice])
	_button(body,"close_journal","返回",Rect2(352,535,294,55),_back,true)


	_button(body,"album","旅途纪念册",Rect2(34,535,304,55),album.open)


func open_gale(page:String) -> void:
	if page=="record":gale_panel.source=mode if mode in [PanelState.TITLE,PanelState.JOURNAL] else PanelState.PLAY
	gale_panel.present(page)
	set_mode(PanelState.GALE)


func open_letter(page: String) -> void:
	if page=="record":letter_panel.source=mode
	letter_panel.present(page)
	set_mode(PanelState.LETTER)
	if page in ["mail","music","finish","scope","choose"]:
		game.player.adventurer.hide()
		game.story.frame(page)


func _track(index: int) -> void:
	game.lantern.untrack()
	game.echo.untrack()
	game.gale.untrack()
	game.story.data.follow=false
	game.lantern.data.erase("roam")
	game.journal.selected = index
	game.journal.save_progress()
	_begin()


func _settings() -> void:
	previous = mode
	set_mode(PanelState.SETTINGS)


func _journal() -> void:
	previous = mode
	set_mode(PanelState.JOURNAL)


func _back() -> void:
	if mode == PanelState.SETTINGS:
		_save_options()
	set_mode(previous)


func _begin() -> void:
	set_mode(PanelState.PLAY)


func _rescue() -> void:
	game.drop.cancel()
	game.echo.stop_flight()
	if game.gale.tracking:game.gale.cancel_trip()
	game.rooms.leave()
	game.boats.leave(true)
	game.balloon.reset_ride()
	game.lantern.interrupt_voyage()
	if game.speaker >= 0:
		game._close_dialogue()
	game.plane.park()
	if not game.flying:
		game.player.reset_to(game.START, game.START_HEADING)
	set_mode(PanelState.PLAY)


func _title() -> void:
	game.journal.save_progress()
	set_mode(PanelState.TITLE)


func _quit() -> void:
	if quitting:
		return
	quitting = true
	game.journal.save_progress()
	_save_options()
	await game.sound.drain()
	get_tree().quit()


func escape() -> void:
	match mode:
		PanelState.PLAY: set_mode(PanelState.PAUSE)
		PanelState.PAUSE: _begin()
		PanelState.COUNTER: _begin()
		PanelState.JOURNAL, PanelState.SETTINGS: _back()
		PanelState.LETTER:
			if letter_panel.page == "margins":letter_panel.turn_page()
			elif letter_panel.page == "record":set_mode(letter_panel.source)
			else:_begin()


func set_mode(value: PanelState) -> void:
	if mode==PanelState.LANTERN:game.lantern.art.close_film()
	if mode==PanelState.ECHO:
		game.echo.close_finale()
		for signal_lamp in game.echo.signals:signal_lamp.hide()
	var releasing_mouse := mode == PanelState.PLAY and value in [PanelState.PAUSE, PanelState.JOURNAL]
	mode = value
	for key in panels:
		panels[key].visible = key == mode
	panel_layer.visible = mode != PanelState.PLAY
	walking.visible = mode == PanelState.PLAY
	game.paused = mode != PanelState.PLAY
	buttons.journal.disabled=game.drop.active
	game.player.active = not game.drop.active and not game.paused and not game.flying and not game.boats.active and not game.balloon.active and game.speaker < 0
	game.boats.wet.stream_paused=game.paused
	game.plane.paused = game.paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if game.paused else Input.MOUSE_MODE_CAPTURED
	if releasing_mouse and get_window().has_focus() and DisplayServer.get_name() != "headless":
		var header := Vector2(640,164) if value == PanelState.PAUSE else Vector2(640,121)
		get_viewport().warp_mouse(panel_layer.get_global_transform() * header)
	var at_title := mode == PanelState.TITLE or (mode == PanelState.SETTINGS and previous == PanelState.TITLE)
	if at_title:
		update_chapters()
		title_camera.current = true
	elif game.drop.active:
		game.drop.camera.make_current()
	elif game.balloon.active:
		game.balloon.camera.make_current()
	elif game.boats.active:
		game.boats.chase.make_current()
	elif game.speaker >= 0:
		game.residents.portrait.make_current()
	elif game.flying:
		game.plane.restore_view()
	else:
		game.player._update_view()
	if mode == PanelState.JOURNAL:
		for key in ["letter_notes","echo_notes","gale_notes","lantern_notes","stamp0","stamp1","stamp2","stamp3","stamp4"]:
			buttons[key].disabled=(game.gale.running or game.gale.step==game.gale.Step.LAND) and key!="gale_notes" or game.echo.active_clock and key!="echo_notes"
		summary.text = "居民 %d / 5     邮戳 %d / 5     见闻 %d / 5     降落 %d 次" % [game.journal.met.size(),game.journal.stamps.size(),game.journal.sights.size(),game.journal.landings]
		for i in 5:
			var row: Array = objective_rows[i]
			var met: bool = game.journal.met.has(i)
			var collected: bool = game.journal.stamps.has(i)
			row[0].text = game.residents.PEOPLE[i][0] + "    ·    " + (game.journal.STAMPS[i][2] if met or collected else game.residents.PEOPLE[i][1])
			row[1].disabled = row[1].disabled or collected or not met
			row[1].text = "已盖章" if collected else ("追踪" if met else "待拜访")
	if game.paused:
		var focus_key: String = ["","start","resume","back","close_journal","letter_done","gale_main","echo_main","fold","counter_close","lantern_main","tideglass_main","air_log_main","album_back"][mode]
		focus_button = buttons["scope_zoom"] if mode==PanelState.LETTER and letter_panel.page=="scope" else buttons[focus_key]
		focus_button.grab_focus()
	else:
		get_viewport().gui_release_focus()


func _update_title_camera() -> void:
	var offset := sin(time_passed*.085) if not game.plane.reduced_motion else 0.0
	title_camera.position = Vector3(-39.4 + offset, 8.3+offset*.2, 20.0)
	title_camera.look_at(Vector3(-17, 3.15, 4.3))


func _process(delta: float) -> void:
	if quitting or not is_instance_valid(game):
		return
	var location: Vector3 = game.plane.position if game.flying else game.player.position
	if title_camera.current:
		time_passed += delta
		_update_title_camera()
	game.sound.update(delta, location, game.plane, game.weather.daylight, title_camera.current, game.paused, game.weather.storm,minf(1.,game.drop.motion.velocity.length()/20.) if game.drop.active and not game.paused else 0.)
	if not walking.visible:
		return
	var chatting: bool = game.speaker >= 0
	dialogue.visible = chatting
	hint.visible = not chatting
	toast.visible = not chatting
	if chatting:
		var npc: Array = game.residents.PEOPLE[game.speaker]
		speaker.text = npc[0] + "   ·   " + npc[1]+"      "+game.residents.schedule.activity(game.speaker)
		line.text = game.speech[game.page]
		next.text = "E   继续" if game.page == 0 else ("E   收下回信" if game.taking_reply else "E   收下线索")
	headline.text = game.journal.objective()
	detail.text = "邮戳 %d / 5    ·    居民 %d / 5" % [game.journal.stamps.size(),game.journal.met.size()]
	time.text = game.weather.time_label()+"   "+game.weather.forecast()
	chart.visible=game.rooms.inside<0
	time.visible=chart.visible
	gauges.visible = game.flying
	target.text = ""
	countdown.text=""
	report.text=""
	var mission=game.gale
	if game.drop.active:
		game.drop.display(self)
		return
	if game.balloon.active:
		headline.text="星帆号   ·   湖畔升降台"
		detail.text="离地 %.1f m     ·     %+.1f m/s"%[game.balloon.height,game.balloon.speed]
		return
	if mission.tracking:
		headline.text=mission.objective()
		detail.text="暴风眼里的灯塔  ·  "+("海岬电台" if mission.kit<0 else mission.SUPPLIES[mission.kit])
		if mission.running:
			var secs:=ceili(mission.remaining)
			countdown.text="%02d:%02d"%[floori(secs/60.0),secs%60]
			countdown.add_theme_color_override("font_color",COPPER if secs<=12 else GOLD)
		if mission.after:detail.text="后日谈  ·  两杯热可可"
		if mission.step==mission.Step.KIT:report.text="面包房  +18 秒   ·   花房  抗旋流"
		if mission.step==mission.Step.LAND:report.text="信号已同步   ·   可辅助返航"
	if game.boats.active:
		var helm=game.boats
		if not mission.tracking and not game.lantern.tracking:headline.text=helm.NAMES[helm.selected]
		detail.text="%02d km/h    ·    泊位 %d m"%[roundi(absf(helm.speed)*3.6),roundi(helm.helm.position.distance_to(helm.DOCK[helm.selected]))]
		location=helm.helm.position
		if not game.lantern.tracking and not mission.tracking and not game.echo.tracking and game.counter.data.parcel<0:return
	if game.rooms.inside>=0:
		if game.counter.home:
			headline.text="旅行家旅馆   ·   阁楼"
			detail.text="纪念品    %d / %d"%[game.counter.ornaments.filter(func(o):return o.visible).size(),game.counter.ornaments.size()]
			target.text="窗边的书桌"
			return
		headline.text=game.rooms.LABELS[game.rooms.inside]
		detail.text="已到访    %d / %d"%[game.rooms.visited.size(),game.rooms.LABELS.size()]
		target.text=game.rooms.ITEMS[game.rooms.inside]
		if game.lantern.tracking:report.text=game.lantern.TITLES[game.lantern.step]
		elif mission.tracking:report.text=mission.objective()
		elif game.echo.tracking:report.text=game.echo.objective()
		return
	var goal: Array = game.navigation_goal(location)
	if game.lantern.data.get("roam",-1)==0 and goal.is_empty():
		headline.text="沿岸见闻"
		detail.text="驿站 %d / 14    ·    室内 %d / 15"%[game.journal.waypoints.size(),game.rooms.visited.size()]
	if game.side_goal.size()>0:
		headline.text=game.side_goal[0]
		detail.text=air_log.detail() if air_log.tracking else "旅途纪念册"
	if game.lantern.tracking:
		headline.text=game.lantern.TITLES[game.lantern.step]
		if game.boats.active:report.text=game.lantern.detail()
		else:detail.text=game.lantern.detail()
	if game.echo.tracking:
		var route=game.echo
		headline.text=route.objective()
		detail.text=route.detail()
		if game.flying and route.step in [route.Step.MAIL,route.Step.LAND]:
			report.text=route.flight_message()
			detail.text="海拔 %d 米   ·   %s   %d/2"%[roundi(game.plane.position.y),"特快" if route.express else "普通",int(bool(route.posted&1))+int(bool(route.posted&2))]
		if route.active_clock:
			var sec:=ceili(route.seconds)
			countdown.text="%02d:%02d"%[floori(sec/60.0),sec%60]
			countdown.add_theme_color_override("font_color",COPPER if sec<=12 else GOLD)
	elif not game.lantern.tracking and not mission.tracking and game.counter.data.parcel>=0 and not game.lantern.data.has("roam") and not air_log.tracking and not goal.is_empty():
		headline.text=game.counter.route()[2]
		if not game.boats.active:detail.text="山谷邮社   ·   送往"+str(goal[0])
	elif game.side_goal.is_empty() and not game.lantern.tracking and not mission.tracking and game.story.tracked():
		headline.text = game.story.objective()
		detail.text = "寄给明天的信  ·  "+game.story.milestone()
	if game.drop.on_islet and not game.drop.local_goal().is_empty():
		headline.text="风笺岛"
		detail.text="风笺   %d / 4    ·    自由探索"%game.drop.count()
		report.text="花环已点亮" if game.drop.travel.cards==15 else ""
	elif not game.flying and game.plane.ferrying and not game.boats.active and not mission.running:
		report.text="云雀号正自行返航"
	if not goal.is_empty() and not chatting:
		var offset: Vector3 = goal[1] - location
		var bearing := fposmod(rad_to_deg(atan2(offset.x, -offset.z)), 360)
		var heading: float = game.plane.rotation.y if game.flying else game.player.rotation.y
		var relative := wrapf(bearing + rad_to_deg(heading), -180, 180)
		var direction := "前方" if absf(relative) < 8 else ("向左" if relative < 0 else "向右") + " %d°" % roundi(absf(relative))
		target.text = str(goal[0]) if offset.length()<2.5 else "%s    %d m    ·    %s" % [goal[0],roundi(offset.length()),direction]
		if game.flying and mission.running:
			report.text=("爬升" if offset.y>0 else "下降")+" %d m"%roundi(absf(offset.y)) if absf(offset.y)>6 else "高度合适"
		elif game.flying and game.plane.airborne and game.counter.data.parcel<0 and game.story.tracked() and game.story.stage==game.story.Stage.SKY:
			if absf(offset.y)>11 and offset.length()<120:
				target.text+="    "+("爬升" if offset.y>0 else "下降")+" %d m"%roundi(absf(offset.y))
	if game.flying:
		var plane = game.plane
		speed.text = "%03d" % roundi(plane.speed*3.6)
		altitude.text = "%03d" % roundi(plane.altitude)
		compass_bearing.text = "%03d°" % (roundi(fposmod(-rad_to_deg(plane.rotation.y),360)) % 360)
		flight_state.text = ["自由飞行" if plane.airborne else "地面滑行","柳树机场  ·  待出发","返航辅助","着陆减速","滑向停机坪"][plane.guidance]
		if plane.to_summit:flight_state.text="瀑顶机场  ·  进近"
		elif plane.at_summit() and plane.guidance==plane.Guidance.TAXI:flight_state.text="瀑顶机场  ·  待出发"
