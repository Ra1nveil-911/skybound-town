extends "res://tests/journey.gd"

var story
var ui
var capture := false

func settle(n=10):
	for i in n:await physics_frame

func position_at(point,angle=0.0):
	game.player.reset_to(point,angle)
	await settle(14)

func restart():
	var save=game.journal.save_file
	await game.sound.drain()
	game.queue_free()
	for i in 3:await process_frame
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=save
	game.hud.save_path=output+"/letter-options.cfg"
	root.add_child(game)
	story=game.story
	ui=game.hud
	await settle(6)
	await tap(KEY_ENTER)
	await settle(6)

func snap(label):
	if not capture:return
	for i in 5:await process_frame
	await RenderingServer.frame_post_draw
	var pixels=root.get_texture().get_image()
	pixels.save_png(output.path_join("story-"+label+".png"))
	print(label," ",root.get_camera_3d().name," ",game.prompt.text)

func talk(i):
	var p=game.residents.PEOPLE[i][2]
	await position_at(p+Vector3(0,.12,1.1))
	await tap(KEY_E)
	expect(game.speaker==i,"talk "+str(i))
	await settle(16)
	await snap("witness"+str(i))
	await tap(KEY_E)
	await tap(KEY_E)

func play_air(reset_player=true):
	if reset_player:await position_at(game.START,game.START_HEADING)
	await tap(KEY_F)
	key(KEY_SHIFT,true)
	var plane=game.plane
	for i in 750:
		if plane.airborne and plane.speed>17.4:break
		await physics_frame
	key(KEY_SHIFT,false)
	expect(plane.airborne,"story departure")
	for i in 2:
		var closest=INF
		var saved=false
		for step in 1350:
			if (story.data.sky & (1<<i))!=0 or plane.last_impact>0:break
			var offset=story.markers[i].position-plane.position
			if not saved and offset.length()<52:
				saved=true
				await snap("air"+str(i))
			closest=minf(closest,offset.length())
			var error=angle_difference(plane.rotation.y,atan2(-offset.x,-offset.z))-.15*plane.steering
			key(KEY_A,error>.026)
			key(KEY_D,error<-.026)
			key(KEY_W,plane.position.y+maxf(plane.climb,0)*.57 < 42.0)
			await physics_frame
		print("Approach ",i," ",closest," ",plane.position)
		for k in [KEY_A,KEY_D,KEY_W]:key(k,false)
		expect(story.data.sky&(1<<i),"overflight "+str(i))
	await tap(KEY_R)
	for i in 3900:
		if plane.last_impact>0 or (not plane.airborne and plane.guidance==plane.Guidance.TAXI):break
		await physics_frame
	expect(story.stage==story.Stage.INN and plane.last_impact==0 and game.journal.landings==1,"land with both lights")
	await tap(KEY_F)
	await settle(10)
	expect(game.player.active and not game.flying,"walk to inn")

func _run():
	capture="--capture" in OS.get_cmdline_user_args()
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/legacy.cfg"
	game.hud.save_path=output+"/letter-options.cfg"
	var original=ConfigFile.new()
	original.set_value("journal","stamps",{0:true,4:true})
	original.set_value("journal","met",{2:true})
	original.save(game.journal.save_file)
	root.add_child(game)
	story=game.story
	ui=game.hud
	await settle()
	ui._begin()
	game.journal.save_file=output+"/new-letters.cfg"
	await settle()
	expect(game.journal.stamps.size()==2 and story.stage==story.Stage.SEALED,"legacy progress")
	expect(story.highlighted=="mail" and game.can_board(),"airport supports letter and aircraft")
	await snap("start")
	await tap(KEY_E)
	expect(ui.mode==ui.PanelState.LETTER and story.camera.current,"open letter")
	await snap("mail")
	await tap(KEY_ESCAPE)
	expect(story.stage==story.Stage.SEALED and game.player.active,"cancel leaves unopened")
	await tap(KEY_E)
	await tap(KEY_E)
	expect(story.stage==story.Stage.VOICES and not story.art.get_node("Unsent").visible,"take envelope")
	await position_at(Vector3(-3.1,.14,.97),PI/2)
	await tap(KEY_E)
	expect(ui.mode==ui.PanelState.LETTER and ui.letter_panel.page=="music","visit before clues")
	for k in [KEY_2,KEY_3,KEY_1]:await tap(k)
	expect(story.stage==story.Stage.VOICES,"no skipping")
	await tap(KEY_ESCAPE)
	for i in [4,1,2]:
		await talk(i)
		expect(story.has_voice(story.LOCALS.find(i)),"clue saved "+str(i))
		if i==4:
			await tap(KEY_J)
			ui.buttons.stamp2.pressed.emit()
			expect(game.journal.selected==2 and not story.tracked(),"choose a stamp")
			await restart()
			expect(story.stage==story.Stage.VOICES and story.data.heard==4 and game.journal.stamps.size()==2,"partial letter and stamps on restart")
			expect(game.journal.selected==2 and not story.tracked(),"restore stamp target")
			await tap(KEY_J)
			ui.buttons.letter_notes.pressed.emit()
			await tap(KEY_E)
			expect(story.tracked(),"switch to story")
	expect(story.stage==story.Stage.CHIMES,"independent order")
	await tap(KEY_J)
	ui.buttons.letter_notes.pressed.emit()
	await snap("memo")
	await tap(KEY_ESCAPE)
	expect(ui.mode==ui.PanelState.JOURNAL,"back to journal")
	await tap(KEY_J)
	await position_at(Vector3(-3.19,.16,1.02),PI/2)
	await tap(KEY_E)
	await snap("music")
	for k in [KEY_1,KEY_2,KEY_3]:await tap(k)
	expect(not story.data.get("tune",false) and not story.last_result.is_empty(),"incorrect order")
	await snap("retry")
	for k in [KEY_2,KEY_3,KEY_1]:await tap(k)
	expect(story.stage==story.Stage.SKY and story.markers[0].visible,"correct answer")
	await snap("solved")
	await tap(KEY_E)
	if failures.size()>0:
		print("Stopped at ",story.stage," ",game.prompt.text," ",failures)
		await game.sound.drain()
		quit(failures.size())
		return
	await play_air()
	if story.stage!=story.Stage.INN:
		await game.sound.drain()
		quit(1)
		return
	await talk(3)
	expect(ui.mode==ui.PanelState.LETTER and story.stage==story.Stage.DECISION,"reveal")
	await snap("choice")
	await tap(KEY_1)
	expect(story.stage==story.Stage.DELIVERY and story.data.home==0,"select airport")
	await talk(3)
	await tap(KEY_2)
	expect(story.data.home==1 and story.stage==story.Stage.DELIVERY,"change before delivery")
	var before=story.data.duplicate()
	game.weather.hour=19.5
	game.weather.cycle=false
	game.weather.advance(0)
	for index in [1,0]:
		if index==0:
			story.data.clear()
			story.data.merge(before)
			story.send_to(0)
		var p=story.lamps[index].position + Vector3(0,.18,1.55)
		await position_at(p)
		await tap(KEY_E)
		expect(story.stage==story.Stage.COMPLETE and story.gleams[index].visible and not story.gleams[1-index].visible,"ending "+str(index))
		await snap("ending"+str(index))
		await tap(KEY_E)
		await snap("after"+str(index))
		expect(game.player.active,"resume after choice "+str(index))
		await restart()
		expect(story.stage==story.Stage.COMPLETE and story.data.home==index and game.journal.stamps.size()>=2,"reload "+str(index))
		expect(story.gleams[index].visible and not story.gleams[1-index].visible,"light stays on "+str(index))
		expect(game.player.active and not story.tracked() and not story.art.get_node("Unsent").visible,"finish stays complete "+str(index))
		await position_at(p)
		await tap(KEY_E)
		expect(ui.mode==ui.PanelState.LETTER and ui.letter_panel.page=="finish","reread reply "+str(index))
		await tap(KEY_ESCAPE)
		game.weather.hour=19.5
		game.weather.cycle=false
		game.weather.advance(0)
	print("FINISH ",failures)
	await game.sound.drain()
	quit(failures.size())
