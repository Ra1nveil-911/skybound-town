extends Control

const NAMES:=["柳树机场","喷泉广场","湖边栈桥","山谷书屋","西林观景台","初雪峰","南港码头","海岬灯塔","月镜冰湖","晨钟教堂","湖畔气球","西林木屋","潮汐邮站","麦田风车"]
const CODES:="1234567890ABCD"
const SITES:=[Vector3(-17.5,.12,8.15),Vector3(-2.8,.2,1.36),Vector3(14.9,1.5,5.2),Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3(65,.63,145.3),Vector3(115,10.11,92.55)]
var extent:=236.
var map_origin:=Vector2.ZERO
var ui
var game
var map:Control
var info:Label
var goal_label:Label
var buttons:Array[Button]=[]
var source:=0
var selected:=-1
var travel:Button
var jump_button:Button
var offshore_button:Button
var location:=Vector3.ZERO
var destination:Array=[]
var points:Array[Vector3]=[]
var known:Dictionary
var trail:=AStar2D.new()


func setup(hud) -> void:
	ui=hud
	game=ui.game
	known=game.journal.waypoints
	known[0]=true
	points.assign(SITES)
	points.append(Vector3(-46,31.08,-136.9))
	points.append(game.rooms.ENTRY[6]+Vector3.UP*.16)
	points.append_array([Vector3(36,.41,11.18),Vector3(-100.9,14.56,-61.95),game.island.grotto.ENTRY+Vector3.UP*.17,Vector3(13,2.46,67.3)])
	points[3]=game.rooms.ENTRY[7]+Vector3.UP*.08
	for i in 2:
		var scope:Node3D=game.echo.station(i)
		points[4+i]=scope.to_global(Vector3(0,.16,1.26))
		if game.story.data.get("outlook%d"%i,false):known[4+i]=true
	if game.rooms.visited.has(7):known[3]=true
	var page=ui._panel(self,Rect2(76,50,1128,620),Color("#102e38fa"),Color("#dab578aa"))
	map=Control.new()
	ui._place(page,map,Rect2(25,25,570,570))
	map.draw.connect(draw_map)
	map.gui_input.connect(map_input)
	ui._text(page,"环岛邮路",Rect2(631,28,206,52),30,ui.CREAM)
	offshore_button=ui._button(page,"islet","西南海域",Rect2(865,31,217,43),select.bind(14))
	offshore_button.add_theme_font_size_override("font_size",16)
	goal_label=ui._text(page,"",Rect2(631,83,454,42),18,ui.GOLD)
	for i in NAMES.size():
		var b=ui._button(page,"site%d"%i,NAMES[i],Rect2(630+(i%2)*232,130+floori(i/2.0)*40,220,36),select.bind(i))
		b.add_theme_font_size_override("font_size",17)
		buttons.append(b)
	info=ui._text(page,"",Rect2(631,416,457,73),17,ui.MINT)
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	travel=ui._button(page,"travel","前往",Rect2(630,520,148,55),go)
	jump_button=ui._button(page,"sky_transfer","跳伞",Rect2(789,520,153,55),air,true)
	ui._button(page,"fold","收起地图",Rect2(953,520,129,55),close)
	for item in [travel,jump_button,ui.buttons.fold]:item.add_theme_font_size_override("font_size",17)
	_build_trail()


func _build_trail() -> void:
	var paths:Array=ui.chart.route_lines.duplicate()
	paths.append([Vector2(-14,10),Vector2(-17.4,8)])
	paths.append([Vector2(-16.9,10.95),Vector2(-14,10)])

	var ids:={}
	for path in paths:
		var prior:=-1
		for v in path:
			if not ids.has(v):
				var id:=ids.size()
				ids[v]=id
				trail.add_point(id,v)
			var current:int=ids[v]
			if prior>=0 and current!=prior and not trail.are_points_connected(prior,current):
				trail.connect_points(prior,current)
			prior=current


func road_to(goal:Vector3) -> PackedVector2Array:
	if game.flying or game.balloon.active or game.boats.active or game.drop.active or game.drop.on_islet:return PackedVector2Array()
	var origin:=trail.get_closest_point(Vector2(location.x,location.z))
	var end:=trail.get_closest_point(Vector2(goal.x,goal.z))
	if trail.get_point_position(end).distance_to(Vector2(goal.x,goal.z))>10.0:return PackedVector2Array()
	return trail.get_point_path(origin,end)


func discover(pos:Vector3) -> void:
	if game.player.swimming or not game.player.is_on_floor():return
	for i in points.size():
		if known.has(i) or points[i].distance_squared_to(pos)>36.0:continue
		known[i]=true
		game.journal.save_progress()
		game.sound.effect("stamp",1.04)
		if game.remaining<=0 and game.speaker<0:game._note("发现驿站   ·   "+NAMES[i])


func can_go() -> bool:
	return not game.drop.active and not game.flying and not game.balloon.active and not game.boats.active and not game.player.swimming and game.rooms.inside<0 and not game.gale.running and not game.echo.active_clock and game.speaker<0


func open(origin:int) -> void:
	source=origin
	var offshore:bool=game.boats.active and game.boats.selected==1
	extent=355. if offshore else 236.
	map_origin=Vector2(0,139) if offshore else Vector2.ZERO
	location=game.plane.position if game.flying else game.player.position
	if game.boats.active:location=game.boats.helm.position
	if game.rooms.inside>=0:location=game.rooms.returned_to
	destination=game.navigation_goal(location)
	goal_label.text="驿站   %d / %d"%[known.size(),points.size()] if destination.is_empty() else "当前目的地    "+str(destination[0])
	var best:=INF
	var index:=0
	var near:Vector3=location if destination.is_empty() else destination[1]
	for i in points.size():
		var d:=points[i].distance_squared_to(near)
		if d<best:
			index=i
			best=d
	if game.drop.travel.found and near.distance_to(game.windrose.CENTER)<36.:index=14
	select(index)


func select(i:int) -> void:
	selected=i
	for j in buttons.size():
		var b:=buttons[j]
		b.text=CODES[j]+"    "+NAMES[j]
		var tint:Color=Color("#356863") if j==i else Color("#19404a")
		b.add_theme_stylebox_override("normal",ui._box(tint,ui.GOLD if j==i else Color("#b6dacf33")))
		b.add_theme_color_override("font_color",ui.CREAM if known.has(j) else ui.MUTED)
	var found:bool=game.drop.travel.found
	offshore_button.text=("L    风笺岛    %d/4"%game.drop.count()) if found else "L    西南海域 ？"
	offshore_button.add_theme_stylebox_override("normal",ui._box(Color("#356863") if i==14 else Color("#19404a"),ui.GOLD if i==14 else Color("#b6dacf33")))
	jump_button.disabled=not game.drop.ticket_available() or (i==14 and not found)
	jump_button.text="X  空降" if not jump_button.disabled else "空降暂停"
	if i==14:
		travel.disabled=true
		travel.text="海上航线"
		info.text="风笺岛  ·  %d 米     风笺  %d / 4\n南岸泊位通往四盏风灯。"%[roundi(game.windrose.CENTER.distance_to(location)),game.drop.count()] if found else "西南海域  ·  无名浅滩\n南港向西南，越过主岛的尾岬，有座风亭在等潮。"
		map.queue_redraw()
		return
	var distance:=roundi(points[i].distance_to(location))
	travel.disabled=not can_go() or not known.has(i)
	info.text=NAMES[i]+"   ·   %d 米     驿站 %d / %d\n"%[distance,known.size(),points.size()]
	if game.drop.active:info.text+="正在滑翔，落地后可重新出发。"
	elif game.drop.restricted():info.text+="正在执行航段，定点空降暂时关闭。"
	elif not can_go():
		info.text+="乘车需回到室外，离开载具并在陆地上站稳。"
	elif not known.has(i):
		if i==8:info.text+="在初雪峰西侧回头弯，沿红白雪标前往湖岸。"
		elif i==9:info.text+="从月镜冰湖南岸沿石径往西，跟着尖塔走。"
		elif i==10:info.text+="在湖东草地搭乘星帆号。顺着小桥旁的路向东走。"
		elif i==11:info.text+="从森林西侧山道的缓坡走上木屋门廊。"
		elif i==12:info.text+="从南港向东过木桥，或从灯塔沿海岸步道往南走。"
		elif i==13:info.text+="从南郊的金色麦田转入石径，风车脚下就是琴房。"
		else:info.text+="沿石路到访后，邮车会在这里停靠。"
	else:info.text+="下一班邮车可以送你到"+NAMES[i]+"。"
	travel.text="搭乘邮车" if not travel.disabled else ("尚未到访" if not known.has(i) else "暂不通车")
	map.queue_redraw()


func air() -> void:
	if not jump_button.disabled and selected>=0:game.drop.depart(selected)

func go() -> void:
	if not can_go() or selected<0 or selected>=points.size() or not known.has(selected):return
	var yaw:float=game.START_HEADING if selected==0 else 0.0
	if selected in [4,5]:yaw=game.echo.station(selected-4).rotation.y
	if selected==6:yaw=PI
	if selected==8:yaw=.32
	if selected==9:yaw=game.island.abbey_pose.basis.get_euler().y
	if selected==11:yaw=PI*.5
	if selected==12:yaw=-PI*.58
	if selected==13:yaw=PI
	game.player.reset_to(points[selected],yaw)
	game.story.highlighted=""
	game.resident_near=-1
	game.nearby=-1
	ui._begin()
	game._note("抵达   ·   "+NAMES[selected])


func close() -> void:
	ui.set_mode(source)


func key_input(event:InputEvent) -> void:
	if event.is_action_pressed("pause_village") or event.is_action_pressed("map"):close()
	elif event.is_action_pressed("examine"):go()
	elif event.is_action_pressed("parachute"):air()
	elif event is InputEventKey and event.pressed and not event.echo:
		var i:int=event.physical_keycode-KEY_1
		if event.physical_keycode==KEY_0:i=9
		if event.physical_keycode>=KEY_0 and event.physical_keycode<=KEY_9 and i>=0 and i<points.size():select(i)
		elif event.physical_keycode in [KEY_A,KEY_B,KEY_C,KEY_D]:select(10+event.physical_keycode-KEY_A)
		elif event.physical_keycode==KEY_L:select(14)


func project(p:Vector3) -> Vector2:
	return Vector2(285,285)+((Vector2(p.x,p.z)-map_origin)*285.0/extent).clamp(Vector2(-271,-271),Vector2(271,271))


func pin(i:int) -> Vector2:
	var p:=project(points[i])
	match i:
		0:p+=Vector2(-12,5)
		2:p+=Vector2(8,-15)
		8:p+=Vector2(1,14)
		9:p+=Vector2(-11,-6)
		10:p+=Vector2(19,9)
		12:p+=Vector2(3,11)
		13:p+=Vector2(19,-2)
	return p


func map_input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var best:=23.0
		var index:=-1
		for i in points.size():
			var diff:float=event.position.distance_to(pin(i))
			if diff<best:
				index=i
				best=diff
		if event.position.distance_to(project(game.windrose.CENTER))<31.:select(14)
		elif index>=0:select(index)
		map.accept_event()


func draw_map() -> void:
	var image:ImageTexture=ui.chart.topography
	if not image:return
	var tex:=image.get_size()
	var rect:=Rect2(Vector2.ZERO,Vector2(570,570))
	map.draw_rect(rect,Color("#2c7589"))
	var chart_rect:=Rect2(Vector2(285,285)-(Vector2.ONE*276.+map_origin)*285./extent,Vector2.ONE*552.*285./extent)
	var shown:=rect.intersection(chart_rect)
	map.draw_texture_rect_region(image,shown,Rect2((shown.position-chart_rect.position)*tex/chart_rect.size,shown.size*tex/chart_rect.size))
	if game.boats.active and game.boats.selected==1 and game.gale.tracking and game.gale.step==game.gale.Step.HARBOR:
		for whirl in game.gale.EDDIES:
			map.draw_arc(project(whirl),9.4*285./extent,0,TAU,24,Color("#fa7257"),2.4,true)
		for sailor in game.gale.people:
			if sailor.visible:map.draw_circle(project(sailor.position),5,ui.GOLD)
	map.draw_string(ui.ui_font,project(Vector3(9,0,76))+Vector2(-13,4),"麦田",HORIZONTAL_ALIGNMENT_CENTER,32,13,ui.CREAM)
	var c=game.island.grotto
	var coast:=PackedVector2Array()
	for vertex in [Vector2(83,140),Vector2(95,144),Vector2(112,143),Vector2(139,136),Vector2(149,147),Vector2(140,157),Vector2(122,166),Vector2(109,165),Vector2(96,158)]:
		coast.append(project(Vector3(vertex.x,0,vertex.y)))
	map.draw_colored_polygon(coast,Color("#78937a"))
	map.draw_circle(project(c.LOOKOUT),3.,ui.CREAM)
	if game.lantern.tracking and game.lantern.step==game.lantern.Step.BUOYS and game.boats.selected==1:
		for i in 3:
			var dot:=project(game.lantern.SEA[i])
			var received:bool=(game.lantern.data.buoys & (1<<i))!=0
			map.draw_circle(dot,6.,ui.INK)
			map.draw_circle(dot,4.,ui.MINT if received else ui.GOLD)
			map.draw_string(ui.ui_font,dot+Vector2(9,4),game.lantern.LIGHTS[i],HORIZONTAL_ALIGNMENT_LEFT,85,13,ui.MINT if received else ui.CREAM)

	for path in ui.chart.route_lines:
		var line:=PackedVector2Array()
		for p in path:line.append(project(Vector3(p.x,0,p.y)))
		if line.size()>1:map.draw_polyline(line,Color("#ffdf9bca"),1.8,true)
	map.draw_line(project(Vector3(-41,0,-77)),project(Vector3(-41,0,77)),ui.INK,5,true)
	var north:=project(Vector3(68,31,-160))
	var south:=project(Vector3(68,31,-104))
	map.draw_line(north,south,ui.INK,6,true)
	map.draw_dashed_line(north,south,ui.CREAM,1.4,4,true)
	map.draw_string(ui.ui_font,north+Vector2(12,7),"瀑顶机场",HORIZONTAL_ALIGNMENT_LEFT,80,14,ui.CREAM)
	var mail:=project(game.lantern.POST)
	map.draw_circle(mail,5,ui.INK)
	map.draw_circle(mail,3,ui.GOLD)
	if game.flying and game.lantern.tracking and game.lantern.step in [game.lantern.Step.ASCENT,game.lantern.Step.POST,game.lantern.Step.RETURN]:
		map.draw_dashed_line(project(location),project(game.lantern.MARKS[0] if game.lantern.step!=game.lantern.Step.RETURN else game.plane.PARK),ui.GOLD,2.,6.,true)
	if not destination.is_empty():
		var highlight:=PackedVector2Array()
		for waypoint in road_to(destination[1]):
			highlight.append(project(Vector3(waypoint.x,0,waypoint.y)))
		if highlight.size()>1:
			map.draw_polyline(highlight,Color("#1c3c43c0"),5.5,true)
			map.draw_polyline(highlight,ui.GOLD,3.3,true)
	map.draw_rect(rect,Color("#f7da8a"),false,2.0)
	map.draw_string(ui.ui_font,Vector2(267,28),"N",HORIZONTAL_ALIGNMENT_CENTER,36,17,ui.CREAM)
	for i in points.size():
		var p:=pin(i)
		if p!=project(points[i]):map.draw_line(project(points[i]),p,ui.INK,2.,true)
		if selected==i:map.draw_arc(p,18,0,TAU,34,ui.GOLD,2.5,true)
		map.draw_circle(p,12,ui.INK,true,-1,true)
		map.draw_arc(p,11.5,0,TAU,28,ui.MINT if known.has(i) else ui.MUTED,1.5,true)
		map.draw_string(ui.ui_font,p+Vector2(-8,5),CODES[i],HORIZONTAL_ALIGNMENT_CENTER,16,13,ui.GOLD if known.has(i) else ui.CREAM)
	if not destination.is_empty():
		var p:=project(destination[1])
		for site in points:
			if project(site).distance_to(p)<16:
				p=project(site)+Vector2(20,-8)
				break
		var marker:=PackedVector2Array([p,p+Vector2(8,-13),p+Vector2(0,-26),p+Vector2(-8,-13),p])
		map.draw_colored_polygon(marker,ui.GOLD)
		map.draw_polyline(marker,ui.INK,2,true)
	var island_center:=project(game.windrose.CENTER)
	if game.drop.travel.found:
		map.draw_circle(island_center,25.*285./extent,Color("#e8ca8a"),true,-1,true)
		map.draw_circle(island_center,21.*285./extent,Color("#599068"),true,-1,true)
		for i in 4:
			map.draw_circle(project(game.windrose.LANDMARKS[i]),3.5,ui.GOLD if game.drop.travel.cards&(1<<i) else ui.INK)
		map.draw_string(ui.ui_font,island_center+Vector2(36,5),"风笺岛",HORIZONTAL_ALIGNMENT_LEFT,77,15,ui.CREAM)
	else:
		map.draw_arc(island_center,24.,0,TAU,48,Color("#fed790b8"),1.8,true)
		map.draw_string(ui.ui_font,island_center+Vector2(-10,7),"?",HORIZONTAL_ALIGNMENT_CENTER,20,22,ui.GOLD)
	if selected==14:map.draw_arc(island_center,34.,0,TAU,48,ui.GOLD,2.5,true)
	if game.drop.ticket_available() and (selected!=14 or game.drop.travel.found):
		var pad:=project(game.drop.PADS[selected])
		map.draw_dashed_line(project(location),pad,Color("#ffb664"),2.,5.,true)
		map.draw_arc(pad,5.,0,TAU,16,ui.GOLD,2.,true)
	var here:=project(location)
	for site in points:
		if project(site).distance_to(here)<11:
			here=project(site)+Vector2(-11,10)
			break
	map.draw_circle(here,6,ui.INK,true,-1,true)
	map.draw_circle(here,4.5,ui.MINT,true,-1,true)
