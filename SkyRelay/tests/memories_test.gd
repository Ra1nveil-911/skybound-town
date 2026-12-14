extends "res://tests/last_post.gd"

func _jump(seconds:float):
	last.art.elapsed=seconds
	last.art.roll(0.)
	page._caption()

func _run():
	var art
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/reprise-blank.cfg"
	game.hud.save_path=output+"/reprise-options.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/reprise.cfg"
	bind_game()
	art=last.art
	await settle(6)
	await tap(KEY_ENTER)
	await settle(10)
	var original=game.player.position
	var weather=game.weather
	weather.cycle=false
	weather.hour=6.21
	weather.advance(0.)
	var fog=weather.weather.fog_density
	var plane=game.plane.transform
	# Confirm all three keyboard handoffs with their recorded clues.
	story.data.merge({"read":true,"heard":7,"tune":true,"sky":3,"returned":true,"sister":true,"home":1,"posted":true},true)
	story.persist()
	ui.open_letter("finish")
	await tap(KEY_2)
	expect(ui.mode==ui.PanelState.GALE and panel.message.text.contains("湖畔栈桥"),"letter to radio with lake reply")
	await tap(KEY_E)
	await settle()
	expect(rescue.step==rescue.Step.CLOCK,"chapter II follows I")
	rescue.data.merge({"kit":1,"sea":78.3,"air":44.,"coda":6},true)
	rescue._set_stage(rescue.Step.SIGNAL)
	rescue.choose(1)
	await tap(KEY_3)
	expect(ui.mode==ui.PanelState.ECHO and ui.echo_panel.body.text.contains("青灯") and ui.echo_panel.body.text.contains("酒馆"),"radio to mountain includes both clues")
	await tap(KEY_E)
	expect(game.echo.step==game.echo.Step.BOOK,"chapter III follows II")
	game.echo.data.step=game.echo.Step.HEAR
	game.echo.finish(0)
	await tap(KEY_4)
	expect(ui.mode==ui.PanelState.LANTERN and page.page=="record" and page.body.text.contains("耳机"),"mountain to final letter with private ending")
	await tap(KEY_E)
	expect(last.step==last.Step.LETTER and last.tracking,"chapter IV follows III")
	# Keep the final reply in the ordinary UI path, then skip ahead with inputs.
	last.data.step=last.Step.POST
	last.transmit(0)
	await tap(KEY_E)
	last.data.step=last.Step.REPLY
	last.show_page("reply")
	await tap(KEY_2)
	expect(art.camera.current and art.last_hour>=0 and game.paused,"last reply opens recap")
	expect(last.data.get("memories",[])==[1,1,0,0] and last.ledger.previous==1,"record decisions once")
	var cfg=ConfigFile.new()
	expect(cfg.load(game.journal.save_file)==OK and cfg.get_value("story","lantern",{}).get("memories",[])==[1,1,0,0],"decisions on disk")
	expect(art.Memories.LENGTH==54. and art.festival.LENGTH==60. and art.DURATION==114.,"54 second film and 60 second night")
	expect(absf(art.song.stream.get_length()-54.)<.001,"music length")
	expect(art.memories.notes[1].contains("湖畔") and art.memories.notes[3].contains("青灯") and art.memories.notes[5].contains("耳机") and art.memories.notes[6].contains("怕过") and art.memories.notes[7].contains("笔"),"four chapters and radio answer reflected")
	for i in 8:
		_jump(i*6.75+1.)
		var initial=art.camera.transform
		_jump(i*6.75+4.5)
		expect(art.view==i and art.cue==floori(i/2.) and initial.is_finite() and art.camera.transform!=initial and page.words.text==art.memories.notes[i],"story shot "+str(i))
		expect(art.memories.boat.visible==(i==2) and art.memories.biplane.visible==(i in [4,6]),"vehicle visibility "+str(i))
	_jump(53.975)
	expect(not art.in_festival and page.subtitles.visible,"last recall frame")
	_jump(54.)
	expect(art.in_festival and art.festival.active and not art.song.playing and not page.subtitles.visible and not art.memories.visible,"pyrotechnics and music handoff")
	expect(weather.hour==21. and weather.storm==0. and weather.weather.fog_density<.002,"clear festival night")
	_jump(113.94)
	expect(art.festival.active and art.camera.current and absf(art.festival.time-59.94)<.001,"festival through final second")
	await settle(10)
	expect(not game.paused and not art.festival.active and not art.festival.music.playing and game.player.active and game.player.orbit_camera.current and art.last_hour<0,"automatic exit to player")
	expect(absf(weather.hour-6.21)<.001 and is_equal_approx(weather.weather.fog_density,fog),"time and fog restored")
	expect(game.plane.visible and game.plane.transform==plane and game.player.visible and original.distance_to(game.player.position)<.02,"actors preserved")
	var count=Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	# Replaying previous chapters should not rewrite the completed finale.
	story.data.home=0
	game.gale.data.ending=0
	game.echo.data.last=1
	await tap(KEY_J)
	ui.buttons.lantern_notes.pressed.emit()
	await tap(KEY_2)
	expect(art.last_hour>=0 and art.memories.choices==[1,1,0,0] and last.data.runs==1,"journal replay keeps original version")
	await tap(KEY_SPACE)
	expect(art.in_festival and art.festival.time<.2 and not art.song.playing,"space jumps to fireworks")
	await tap(KEY_SPACE)
	expect(art.in_festival and not art.song.playing and art.festival.active,"repeated skip is harmless")
	await tap(KEY_ESCAPE)
	await settle(4)
	expect(not art.in_festival and not game.paused and game.player.active and game.player.orbit_camera.current,"exit fireworks on Escape")
	# Legacy saves without a recap use their completed choices. A standalone IV
	# uses neutral memories for the chapters the player has not visited.
	last.data.erase("memories")
	ui._title()
	await tap(KEY_4)
	await tap(KEY_2)
	expect(art.memories.choices==[0,0,1,0] and art.memories.notes[3].contains("金灯"),"older save without snapshot")
	await tap(KEY_E)
	expect(not game.paused and game.player.active,"exit recap on E")
	story.data.clear()
	story.data.merge({"home":-1,"sky":0,"heard":0})
	rescue.data.erase("ending")
	game.echo.data.last=-1
	last.data.choice=-1
	last.data.ending=0
	game.plane.reduced_motion=true
	ui._title()
	await tap(KEY_4)
	await tap(KEY_2)
	expect(art.memories.choices==[-1,-1,-1,-1] and not art.memories.notes[1].contains("你把灯") and not art.memories.notes[3].contains("你") and art.memories.notes[7].contains("跑道"),"direct final chapter does not invent earlier choices")
	for i in [0,1,3,5,7]:
		_jump(i*6.75+2.)
		var frame=art.camera.transform
		_jump(i*6.75+4.)
		expect(frame.is_equal_approx(art.camera.transform) and frame.is_finite(),"reduced camera motion "+str(i))
	page.press_space.pressed.emit()
	expect(art.festival.active and page.banner.visible and not page.press_space.visible,"mouse skip")
	page.curtain.pressed.emit()
	await settle(4)
	expect(not game.paused and game.player.orbit_camera.current and game.plane.visible,"mouse exit")
	expect(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)==count,"repeated films reuse nodes")
	await game.sound.drain()
	print("MEMORIES ",checks.size()," failures ",failures)
	quit(failures.size())
