extends Node3D

const Player = preload("res://player.gd")
const Island = preload("res://island.gd")
var island := Island.new()
var weather := preload("res://weather.gd").new()
var plane := preload("res://flight.gd").new()
var recorder := preload("res://flight_recorder.gd").new()
var daily:=preload("res://daily_scene.gd").new()
var counter:=preload("res://counter.gd").new()
const START := Vector3(-17.5, 0.12, 8.15)
const START_HEADING := 1.48
const PLACES := [
	["广场喷泉", Vector3(0, 0, -0.15), "喷泉池沿被磨得光滑，午后常有人坐在一旁听水声。"],
	["红瓦面包房", Vector3(-9.0000,0.32,8.9184), "窗台上放着一只倒扣的篮子，缝隙里还透出麦香。"],
	["蓝顶管理处", Vector3(-3.0000,0.65,-8.6272), "门前的石阶磨出两道浅槽。来往的探险者习惯在钟声里整装备。"],
	["湖畔花房", Vector3(9.0000,0.29,0.8102), "温室的小窗敞着，湖风吹动架上的花叶。"],
	["旅行家旅馆", Vector3(12.0000,1.98,-11.4520), "木阶上的泥印已经干了。上一位住客大概赶上了清晨的航班。"]
]
var player = Player.new()
var flying := false
var residents := preload("res://residents.gd").new()
var journal := preload("res://journal.gd").new()
var story := preload("res://letter.gd").new()
var rooms := preload("res://rooms.gd").new()
var boats := preload("res://boats.gd").new()
var balloon := preload("res://balloon.gd").new()
var windrose:=preload("res://windrose.gd").new()
var drop:=preload("res://drop.gd").new()
var gale := preload("res://gale.gd").new()
var echo := preload("res://echo.gd").new()
var lantern:=preload("res://lantern.gd").new()
var speech := []
var taking_reply:=false
var speaker := -1
var page := 0
var resident_near := -1
var hud := preload("res://hud.gd").new()
var sound := preload("res://soundscape.gd").new()
var nearby := -1
var paused := false
var remaining := 0.0
var prompt: Label
var entry: Label


func _ready() -> void:
	var keys := {"walk_forward":KEY_W, "walk_back":KEY_S, "strafe_left":KEY_A, "strafe_right":KEY_D,
		"summit_approach":KEY_G, "seat_view":KEY_B, "watch_flight":KEY_P,
		"counter":KEY_T, "parachute":KEY_X,
		"jump":KEY_SPACE, "walk_slow":KEY_CTRL, "village_run":KEY_SHIFT, "switch_view":KEY_V,
		"examine":KEY_E, "pause_village":KEY_ESCAPE, "board":KEY_F,
		"flight_camera":KEY_C, "return_home":KEY_R, "open_journal":KEY_J, "door":KEY_Q, "map":KEY_M}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var key := InputEventKey.new()
			key.physical_keycode = keys[action]
			InputMap.action_add_event(action, key)
	add_child(island)
	island.town.get_node("Airplane").hide()
	$TownCollision/Aircraft.disabled = true
	add_child(plane)
	add_child(residents)
	residents.populate(island)
	add_child(journal)
	journal.discovered.connect(_on_discovery)
	plane.message.connect(_note)
	plane.took_off.connect(_on_takeoff)
	plane.landed.connect(_on_landing)
	add_child(weather)
	weather.setup(island, $Sun)
	player.exploring = true
	add_child(player)
	player.reset_to(START, START_HEADING)
	add_child(sound)
	add_child(hud)
	journal.restore()
	add_child(story)
	story.setup(self)
	add_child(rooms)
	rooms.setup(self)
	add_child(boats)
	boats.setup(self)
	add_child(balloon)
	balloon.setup(self)
	add_child(gale)
	gale.setup(self)
	add_child(echo)
	echo.setup(self)
	add_child(lantern)
	lantern.setup(self)
	lantern.restore_airfield()
	add_child(windrose)
	windrose.setup(self)
	add_child(drop)
	drop.setup(self)
	hud.setup(self)
	add_child(recorder)
	recorder.setup(self)
	add_child(daily)
	daily.setup(self)
	counter.fit(daily.props)
	get_tree().auto_accept_quit = false
	prompt = hud.hint
	entry = hud.toast
	if Island.prepared.size()>0:
		push_warning("Unused startup scenery: "+str(Island.prepared.keys()))
		Island.discard_prepared()


func prepare_departure() -> void:
	drop.cancel()
	lantern.interrupt_voyage()
	balloon.reset_ride()
	if gale.tracking:gale.cancel_trip()
	echo.stop_flight()
	rooms.leave()
	boats.leave(true)
	if speaker>=0:_close_dialogue()
	plane.park()
	plane.set_piloted(false)
	flying=false
	player.show()
	player.body_collision.set_deferred("disabled",false)
	player.first_person=false
	player.reset_to(START,START_HEADING)
	player._update_view()
	remaining=0
	prompt.text=""
	nearby=-1
	resident_near=-1


func begin_chapter(number:int, from_title:bool) -> void:
	lantern.data.erase("roam")
	if number!=3:lantern.untrack()
	if number!=1:gale.untrack()
	if number!=2:echo.untrack()
	if from_title:prepare_departure()
	story.highlighted=""
	journal.selected=-1
	story.data.follow=number==0
	match number:
		0:story.start()
		1:gale.start()
		2:echo.start()
		3:
			lantern.start()
			if from_title:lantern.restore_airfield()


var side_goal:Array=[]

func navigation_goal(location:Vector3) -> Array:
	side_goal=[]
	if drop.active or drop.on_islet:
		var local:=drop.local_goal()
		if drop.active or not local.is_empty():return local
	if lantern.tracking:return lantern.target(location)
	if echo.tracking:return echo.target(location)
	if gale.tracking:return gale.target(location)
	if counter.data.parcel>=0 and not lantern.data.has("roam") and not hud.air_log.tracking:return counter.target()
	if story.stage!=story.Stage.SEALED and story.tracked():return story.target(location)
	side_goal=hud.air_log.target(location)
	if side_goal.is_empty():side_goal=hud.album.target()
	if not side_goal.is_empty():return side_goal
	if lantern.data.get("roam",-1)!=0 and journal.selected<0:

		side_goal=hud.tideglass.target(location)
		if not side_goal.is_empty():return side_goal
	if story.tracked():return story.target(location)
	if journal.selected>=0:
		var stamp:Array=journal.STAMPS[journal.selected]
		return [stamp[2],stamp[1]]
	return []


func _physics_process(delta: float) -> void:
	if paused or not player.is_inside_tree():
		return
	var observer: Vector3 = plane.position if flying else player.position
	gale.advance(delta)
	if paused:return
	echo.advance(delta)
	if paused:return
	weather.advance(delta)
	windrose.advance(delta)
	drop.arm_time=maxf(0.,drop.arm_time-delta)
	balloon.advance(delta)
	lantern.advance(delta)
	if hud.air_log:hud.air_log.advance(delta)
	if paused:return
	plane.breeze=weather.breeze if not gale.running and not echo.active_clock and weather.rain>.05 else 0.
	residents.animate(delta, observer)
	daily.step(delta)
	if speaker >= 0:
		return
	remaining = maxf(0.0, remaining - delta)
	entry.modulate.a = clampf(remaining * 2, 0, 1)
	if drop.active:
		drop.advance(delta)
		return
	if balloon.active:
		if lantern.tracking and lantern.step==lantern.Step.TRAILS:
			prompt.text=lantern.aerial_text()
		elif balloon.height>=drop.Glide.MINIMUM_EXIT:prompt.text+="     X  跳伞"
		return
	if rooms.inside>=0:
		rooms.advance(delta)
		return
	if boats.active:
		boats.advance(delta)
		var action:String=lantern.boat_hint() if lantern.tracking else gale.boat_prompt()
		if action:prompt.text=action
		return
	journal.advance(delta, observer, flying and plane.airborne)
	if not flying:hud.atlas.discover(observer)
	if story.tracked():story.advance(observer, flying and plane.airborne)
	if flying:
		prompt.text = "F  下机" if can_leave() else ""
		if recorder.available():prompt.text+="       P  飞行回放"
		if plane.airborne and drop.exit_reason()=="":prompt.text="X  跳伞"
		if echo.tracking and plane.airborne:
			if echo.can_send():prompt.text="E  放飞折翼信"
			elif echo.step==echo.Step.LAND:prompt.text="R  辅助返航" if plane.guidance==plane.Guidance.MANUAL else "返航中"
		return
	var p: Vector3 = player.position
	if p.y < -9.0:
		player.reset_to(START, START_HEADING)
		_note("沿着林间小径，你回到了村口。")
	nearby = -1
	var nearest := 2.2
	for i in PLACES.size():
		var distance: float = player.position.distance_to(PLACES[i][1])
		if distance < nearest:
			nearby = i
			nearest = distance
	prompt.text = "" if nearby < 0 else ("E  重读" if journal.sights.has(nearby) else "E  观察") + " · " + PLACES[nearby][0]
	if can_board():
		prompt.text = "F  登机"
	resident_near = residents.nearest(p)
	if resident_near >= 0 and nearby >= 0 and nearest + .15 < p.distance_to(residents.actors[resident_near].global_position):
		resident_near = -1
	if resident_near >= 0:
		prompt.text = "E  交谈  ·  " + residents.PEOPLE[resident_near][0]+"   "+residents.schedule.activity(resident_near)
		if can_board():
			prompt.text += "       F  登机"
	var object_name := "" if lantern.tracking or gale.tracking or echo.tracking else story.nearby(p)
	if echo.tracking:
		story.highlighted=""
		object_name=echo.prompt(p)
	if lantern.tracking:
		object_name=lantern.prompt(p)
	if not object_name.is_empty() and lantern.tracking:
		resident_near=-1
		nearby=-1
	if object_name.is_empty() and resident_near<0 and nearby<0:
		for quest in [hud.air_log,hud.tideglass]:
			if quest:
				object_name=quest.prompt(p)
				if not object_name.is_empty():break
	if not object_name.is_empty() and resident_near<0 and nearby<0:
		prompt.text = "E  "+object_name+("       F  登机" if can_board() else "")
	else:
		story.highlighted = ""
	if rooms.scan(p)>=0:
		prompt.text+="       Q  进入"+rooms.LABELS[rooms.entry]
	if boats.scan(p)>=0:
		prompt.text+="       F  驾驶"+boats.NAMES[boats.mooring]
		if boats.waiting_at_islet and boats.mooring==1 and not drop.on_islet:prompt.text="F  召回海燕号并登船"
	if can_board() and recorder.available() and resident_near<0 and story.highlighted.is_empty():
		prompt.text+="       P  飞行回放"
	if balloon.available():prompt.text="F  搭乘星帆号"
	prompt.text=prompt.text.strip_edges()
	drop.scan()


func _open_excursion() -> bool:
	for quest in [hud.air_log,hud.tideglass]:
		if quest and not quest.prompt(player.position).is_empty() and quest.examine():return true
	return false


func _talk() -> void:
	if speaker < 0:
		speaker = resident_near
		taking_reply=false
		speech = lantern.lines(speaker) if lantern.tracking else echo.lines(speaker) if echo.tracking else (gale.lines(speaker) if gale.tracking else story.lines(speaker))
		if not lantern.tracking and not gale.tracking and not echo.tracking:
			taking_reply=hud.album.may_collect(speaker)
			var reply:Array=hud.album.NOTES[speaker] if taking_reply else echo.reaction(speaker)
			if not reply.is_empty():speech=reply
		residents.speaking = speaker
		residents.frame_speaker(player.position)
		page = 0
		player.active = false
	elif page == 0:
		page = 1
	else:
		var who := speaker
		var collected:=taking_reply
		journal.visit(who, not collected and not lantern.tracking and not gale.tracking and not echo.tracking and story.memory_lines.is_empty())
		_close_dialogue()
		if collected:hud.album.collect(who)
		elif not lantern.tracking and not gale.tracking and not echo.tracking:story.heard(who)
		return
	residents.speak(speech[page])
	sound.effect("speech", [1.0,1.06,1.18,1.11,.76][speaker])
	entry.text = speech[page]
	entry.modulate.a = 1
	prompt.text = residents.PEOPLE[speaker][0] + "    ·    E  " + ("继续" if page == 0 else "收下线索")


func _close_dialogue() -> void:
	taking_reply=false
	speaker = -1
	residents.speaking = -1
	residents.portrait_fill.visible = false
	player._update_view()
	player.active = not paused and not flying
	remaining = 0
	entry.text = ""


func _on_discovery(index: int) -> void:
	sound.effect("stamp")
	_note("获得邮戳  ·  " + journal.STAMPS[index][0])


func can_board() -> bool:
	return not flying and not plane.ferrying and not drop.active and not balloon.active and not boats.active and not player.swimming and player.position.distance_to(plane.position) <= 4.3


func can_leave() -> bool:
	return flying and not plane.airborne and plane.speed < 0.25 and plane.guidance not in [plane.Guidance.ROLLOUT, plane.Guidance.PARKING]


func change_vehicle() -> void:
	if paused:
		return
	if flying:
		if not can_leave():
			_note("请着陆并停稳后再下机")
			return
		var exit_spot := _exit_position()
		if not exit_spot.is_finite():
			_note("机身旁空间不足，请移到开阔的停机位")
			return
		flying = false
		plane.set_piloted(false)
		player.show()
		player.body_collision.set_deferred("disabled", false)
		player.first_person = false
		player.reset_to(exit_spot, atan2(plane.position.x - exit_spot.x, plane.position.z - exit_spot.z))
		player._update_view()
		player.active = true
	elif can_board():
		flying = true
		nearby = -1
		player.active = false
		player.hide()
		player.velocity = Vector3.ZERO
		player.body_collision.set_deferred("disabled", true)
		plane.set_piloted(true)
		sound.effect("accept")
		_note("云雀号已就绪")


func _exit_position() -> Vector3:
	var space := get_world_3d().direct_space_state
	var capsule := PhysicsShapeQueryParameters3D.new()
	capsule.shape = player.body_collision.shape
	capsule.collision_mask = 5
	for local in [Vector3(0, 0, 3.45), Vector3(3.4, 0, .72), Vector3(-3.4, 0, .72), Vector3(0, 0, -3.7)]:
		var at: Vector3 = plane.to_global(local)
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.1, at - Vector3.UP * 1.5, 1)
		var ground := space.intersect_ray(ray)
		if not ground or ground.normal.y < .8 or ground.position.y < Island.water_at(at):
			continue
		var feet: Vector3 = ground.position + Vector3.UP * .065
		capsule.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * .85)
		if space.intersect_shape(capsule, 1).is_empty():
			return feet
	return Vector3.INF


func _on_takeoff() -> void:
	lantern.takeoff()
	journal.flights += 1
	journal.save_progress()
	gale.took_off()
	echo.took_off()
	if lantern.tracking and lantern.step in [lantern.Step.ASCENT,lantern.Step.POST,lantern.Step.RETURN]:
		_note("回家了。伊诺正等你在柳树机场降落。" if lantern.step==lantern.Step.RETURN and lantern.launched_from==1 else "沿河往北，瀑布顶上有一条短跑道。")
		return
	if echo.tracking and echo.step==echo.Step.MAIL:
		_note("向北转弯，爬升到海拔 67 米。两座山邮台都在等信。")
		return
	_note("正前方第一道风门，松开加速，准备左转。" if gale.running else "已离地，沿海岸可以找到灯塔")


func _on_landing() -> void:
	lantern.landed()
	journal.landings += 1
	journal.save_progress()
	if plane.at_summit():
		sound.effect("stamp",.89)
		_note("瀑顶机场   ·   着陆   %.2f m/s"%plane.touchdown_rate)
		return
	if story.tracked():story.landed()
	echo.landed()
	gale.landed()
	sound.effect("stamp",.76)
	_note(("轻柔着陆" if plane.touchdown_rate<1.6 else "已接地")+"   ·   %.2f m/s"%plane.touchdown_rate)


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(hud) or not hud.is_inside_tree():
		return
	if recorder.playing:
		recorder.key_input(event)
		return
	if not paused and drop.active:
		if event.is_action_pressed("pause_village"):hud.escape()
		elif event.is_action_pressed("map"):hud.open_map()
		else:drop.control(event)
		return
	if not paused and event.is_action_pressed("parachute") and (flying or balloon.active):
		drop.exit_vehicle()
		return
	if not paused and not balloon.active and event.is_action_pressed("watch_flight"):
		recorder.play()
		return
	if hud.mode in [hud.PanelState.TIDEGLASS,hud.PanelState.AIR_LOG,hud.PanelState.ALBUM]:
		hud.panels[hud.mode].key_input(event)
		return
	if hud.mode==hud.PanelState.LANTERN:
		hud.lantern_panel.key_input(event)
		return
	if hud.mode==hud.PanelState.ECHO:
		hud.echo_panel.key_input(event)
		return
	if hud.mode==hud.PanelState.ATLAS:
		hud.atlas.key_input(event)
		return
	if hud.mode==hud.PanelState.TITLE and event is InputEventKey and event.pressed and not event.echo:
		var slot:int=event.physical_keycode-KEY_1
		if slot in [0,1,2,3]:hud.chapter(slot)
		return
	if hud.mode==hud.PanelState.GALE:
		hud.gale_panel.key_input(event)
		return
	if hud.mode == hud.PanelState.LETTER:
		if event.is_action_pressed("pause_village"):hud.escape()
		else:hud.letter_panel.key_input(event)
		return
	if speaker >= 0 and not paused:
		if event.is_action_pressed("examine"):
			_talk()
		elif event.is_action_pressed("pause_village"):
			_close_dialogue()
		return
	if event.is_action_pressed("pause_village"):
		hud.escape()
	elif event.is_action_pressed("map") and not paused:
		hud.open_map()
	elif event.is_action_pressed("open_journal") and not drop.active:
		if not paused:
			hud._journal()
		elif hud.mode == hud.PanelState.JOURNAL:
			hud._back()
	elif balloon.active:
		if not paused:
			if event.is_action_pressed("examine"):lantern.watch()
			else:balloon.control(event)
	elif boats.active:
		if paused:return
		if event.is_action_pressed("board"):
			if boats.island_stop():
				boats.visit()
				return
			if gale.running and gale.saved!=3 and boats.dockable():
				_note("还有人等待营救。按 R 可以重新出港。")
				return
			var from_berth:=boats.selected
			boats.leave()
			if not boats.active:
				gale.docking(from_berth)
				lantern.docked(from_berth)
		elif event.is_action_pressed("examine"):
			if lantern.tracking:lantern.listen()
			else:gale.pickup()
		elif event.is_action_pressed("flight_camera"):boats.far_view=not boats.far_view
		elif event.is_action_pressed("return_home"):
			if gale.running:gale.fail_trip("已请求拖带返港。重新出航时，两名船员的位置会重置。")
			else:
				lantern.interrupt_voyage()
				boats.reset()
	elif event.is_action_pressed("door"):
		rooms.toggle()
	elif rooms.inside>=0:
		if not paused and event.is_action_pressed("examine"):rooms.use()
		elif not paused and event.is_action_pressed("counter"):counter.open()
	elif event.is_action_pressed("board"):
		if balloon.available():balloon.board()
		elif not paused and boats.scan(player.position)>=0:boats.board()
		else:change_vehicle()
	elif flying and not paused:
		if event.is_action_pressed("summit_approach"):
			if not gale.running and not echo.active_clock:plane.toggle_summit()
			else:_note("正在执行计时航段，瀑顶进近稍后开放。")
			return
		if event.is_action_pressed("examine") and echo.tracking and echo.step==echo.Step.MAIL:
			echo.send()
		elif event.is_action_pressed("flight_camera"):
			plane.switch_camera()
		elif event.is_action_pressed("seat_view"):
			plane.toggle_seat()
		elif event.is_action_pressed("switch_view"):
			plane.toggle_inspection()
		elif event.is_action_pressed("return_home"):
			if gale.running:gale.fail_trip("已请求退出风门航线。可以重新起飞，或留到下一次挑战。")
			else:plane.toggle_return()
	elif event.is_action_pressed("examine") and not paused and drop.examine():
		return
	elif event.is_action_pressed("examine") and not paused and lantern.examine():
		return
	elif event.is_action_pressed("examine") and not paused and echo.examine():
		return
	elif event.is_action_pressed("examine") and not paused and not story.highlighted.is_empty():
		story.examine()
	elif event.is_action_pressed("examine") and not paused and resident_near<0 and nearby<0 and _open_excursion():
		return
	elif event.is_action_pressed("examine") and not paused and resident_near >= 0:
		_talk()
	elif event.is_action_pressed("examine") and not paused and nearby >= 0:
		journal.sights[nearby] = true
		journal.save_progress()
		sound.effect("accept")
		_note(PLACES[nearby][2])


func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(recorder) and recorder.playing:
		recorder.held=true
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(hud) and hud.is_inside_tree():
		hud._quit()
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(hud) and hud.is_inside_tree() and not paused:
		_set_paused(true)


func _set_paused(value: bool) -> void:
	hud.set_mode(hud.PanelState.PAUSE if value else hud.PanelState.PLAY)


func _note(message: String) -> void:
	entry.text = message
	entry.modulate.a = 1
	remaining = 6
