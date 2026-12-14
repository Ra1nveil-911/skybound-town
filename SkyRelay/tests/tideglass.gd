extends "res://tests/journey.gd"

const Quest := preload("res://tideglass.gd")

var quest
var state: Dictionary
var archive: String


func _at(index: int) -> void:
	var p: Vector3 = Quest.SITES[index]
	game.player.reset_to(p+Vector3.UP*.12,0.)
	for frame in 14:
		await physics_frame
	expect(game.player.is_on_floor() and game.player.position.distance_to(p)<.2 and not game.player.swimming,"footing %d"%index)
	expect(not quest.prompt(game.player.position).is_empty() and quest.prompt(game.player.position) in game.prompt.text,"live prompt %d"%index)
	await tap(KEY_E)
	expect(game.hud.mode==game.hud.PanelState.TIDEGLASS and game.paused,"open %d"%index)
	await _layout("site %d"%index)


func _layout(place: String) -> void:
	await process_frame
	await process_frame
	var body = quest.words
	var aside = quest.aside
	print("TIDEGLASS ",place," text ",body.get_line_count()," size ",body.size," aside ",aside.size)
	expect(body.position.y+body.size.y<=aside.position.y and aside.position.y+aside.size.y<=quest.main.position.y,"type area "+place)
	expect(quest.main.get_rect().end.x<quest.back.position.x,"button gap "+place)


func _back() -> void:
	await tap(KEY_ESCAPE)
	expect(game.hud.mode==game.hud.PanelState.PLAY and game.player.active,"return to free walk")


func _gather(i: int) -> void:
	await _at(i)
	expect(quest.page==Quest.Page.PAPER,"read %d"%i)
	await tap(KEY_E)
	expect(quest.page==Quest.Page.INVENTORY and quest.data.sheets & (1<<i),"collected %d"%i)
	await _layout("inventory")
	await tap(KEY_E)
	expect(not game.paused,"store and leave")


func _disk() -> Dictionary:
	var file := ConfigFile.new()
	expect(file.load(archive)==OK,"load saved journal")
	var story: Dictionary = file.get_value("story","lantern",{})
	var tide = story.get("tideglass",{}).duplicate()
	story.erase("tideglass")
	expect(story==state,"main chapter unchanged")
	return tide


func _move_mouse(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.pressed = down
	event.button_index = MOUSE_BUTTON_LEFT
	root.push_input(event,true)
	await process_frame


func _drag(dx: Vector2) -> void:
	var transform: Transform2D = quest.art.get_global_transform_with_canvas()
	var here := Quest.CENTER+Vector2(3,8)
	await _move_mouse(transform*here,true)
	var motion := InputEventMouseMotion.new()
	motion.position = transform*(here+dx)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	await process_frame
	await _move_mouse(transform*(here+dx),false)


func _click(button: Button) -> void:
	var center := button.get_global_transform_with_canvas() * (button.size*.5)
	await _move_mouse(center,true)
	await _move_mouse(center,false)


func _reload() -> void:
	await game.sound.drain()
	game.queue_free()
	for i in 3:
		await process_frame
	game = load("res://village.tscn").instantiate()
	game.journal.save_file = archive
	game.hud.save_path = output.path_join("unused-settings.cfg")
	root.add_child(game)
	await tap(KEY_ENTER)
	quest = game.hud.tideglass


func _run() -> void:
	assert(OS.has_environment("SKYBOUND_TEST_DIR"))
	archive = output.path_join("star-lens.cfg")
	game = load("res://village.tscn").instantiate()
	game.journal.save_file = output.path_join("unused-lens.cfg")
	game.hud.save_path = output.path_join("unused-settings.cfg")
	root.add_child(game)
	game.journal.save_file = archive
	await tap(KEY_ENTER)
	quest = game.hud.tideglass
	if not quest:
		expect(false,"missing tideglass panel")
		quit(1)
		return
	state = game.journal.lantern.duplicate(true)
	expect(quest.target(Vector3.ZERO)==[] and not state.has("tideglass"),"no implicit side quest")
	expect(quest.prompt(Vector3(112,.85,157))=="" and quest.prompt(Vector3(125,1.,166.75))=="","no roof or water shortcut")
	await _at(3)
	expect(quest.page==Quest.Page.INVENTORY,"see missing papers")
	await _back()
	await _at(2)
	await _back()
	expect(quest.target(Vector3.ZERO)==[] and not game.journal.lantern.has("tideglass"),"decline safely")
	await _gather(2)
	expect(quest.target(Quest.SITES[2])[1]==Quest.SITES[1],"next nearby clue")
	await _gather(2)
	expect(quest.data.sheets==4,"repeat clue idempotent")
	game.weather.hour = 23.
	await _gather(1)
	expect(quest.target(Quest.SITES[1])[1]==Quest.SITES[0],"third clue")
	game.weather.hour = 11.
	await _gather(0)
	expect(quest.target(Quest.SITES[0])[1]==Quest.SITES[3],"next observatory")
	expect(_disk().sheets==7,"three saved papers")
	await _at(3)
	expect(quest.page==Quest.Page.OPTICS and quest.stage==0,"daytime plate")
	await tap(KEY_E)
	expect(quest.stage==0 and not quest._complete(),"wrong alignment")
	await tap(KEY_R)
	await tap(KEY_R)
	await tap(KEY_A)
	await _back()
	var saved := _disk()
	expect(saved.turn==0 and saved.shift==Vector2i(1,-1),"resume position")
	await _reload()
	await _at(3)
	expect(quest.turn==0 and quest.shift==Vector2i(1,-1),"restored first plate")
	await tap(KEY_S)
	await tap(KEY_A)
	await tap(KEY_E)
	expect(quest.page==Quest.Page.OPTICS and quest.stage==1 and _disk().stage==1,"second exposure")
	await _back()
	game.weather.hour = 1.
	await _at(3)
	expect(quest.turn==3 and quest.stage==1,"nighttime plate")
	var layer: Control = game.hud.panel_layer
	var original := layer.scale
	layer.scale = original*.75
	await _drag(Vector2(2,-1)*Quest.PITCH)
	expect(quest.shift==Vector2i.ZERO,"scaled mouse drag")
	await _click(quest.dials[0])
	expect(quest.turn==2,"scaled rotation control")
	layer.scale = original
	for i in 2:
		await tap(KEY_Q)
	expect(quest.turn==0,"left turn")
	await tap(KEY_E)
	await _layout("postage")
	expect(quest.page==Quest.Page.STAMP and quest._complete(),"award postcard")
	expect(quest.target(Quest.SITES[3]).is_empty(),"navigation cleared")
	var reward := _disk()
	await _back()
	game.plane.reduced_motion = true
	await _at(3)
	expect(not quest.is_processing(),"reduced motion")
	await tap(KEY_E)
	expect(quest.page==Quest.Page.OPTICS and quest.stage==0,"start replay")
	await tap(KEY_D)
	expect(quest.shift.x==2,"bounded movement")
	await tap(KEY_H)
	expect("右旋" in quest.aside.text,"contextual hint")
	await _back()
	expect(_disk()==reward,"replay keeps stamp")
	await _reload()
	await _at(2)
	await tap(KEY_E)
	expect(quest.page==Quest.Page.STAMP,"revisit stamp at cabinet")
	await _back()
	var damaged := ConfigFile.new()
	expect(damaged.load(archive)==OK,"load separate test fixture")
	var story: Dictionary = damaged.get_value("story","lantern")
	story["tideglass"] = {"sheets":-8,"stage":4,"turn":"east","shift":[0,1],"started":7,"gift":"?"}
	damaged.set_value("story","lantern",story)
	expect(damaged.save(archive)==OK,"test fixture")
	await _reload()
	expect(quest.target(Vector3.ZERO).is_empty() and not quest._complete(),"malformed side data")
	await _at(3)
	await tap(KEY_E)
	expect(not quest.target(Quest.SITES[3]).is_empty(),"start from lookout")
	expect(_disk().get("started",false)==true,"repair only side data")
	print("TIDEGLASS FINISH ",checks.size()," checks, failures ",failures)
	await game.sound.drain()
	game.queue_free()
	for frame in 3:
		await process_frame
	quit(failures.size())
