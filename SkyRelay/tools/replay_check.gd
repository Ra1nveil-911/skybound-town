extends SceneTree
var markers=[]
var stages=[]
func _initialize():
	go.call_deferred()
func go():
	var game=load("res://village.tscn").instantiate()
	var output=OS.get_environment("SKYBOUND_TEST_DIR")
	var replay=OS.get_environment("SKYBOUND_FILM_SAVE")
	if replay.is_empty():replay=output.path_join("campaign.cfg")
	if not FileAccess.file_exists(replay):
		printerr("Complete the campaign test or set SKYBOUND_FILM_SAVE")
		game.free()
		quit(2)
		return
	game.journal.save_file=replay
	game.hud.save_path=output+"/blank-ui.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/blank.cfg"
	game.hud.chapter(3)
	for n in 7:await process_frame
	var art=game.lantern.art
	game.hud.lantern_panel.frame_locked=true
	game.hud.lantern_panel.act(1)
	var now=-1
	var night=-1
	var frames=0
	while art.last_hour>=0 and frames<8000:
		if now!=art.view:
			now=art.view
			markers.append([now,frames])
		if art.in_festival and art.festival.shot!=night:
			night=art.festival.shot
			stages.append([night,frames])
		await process_frame
		frames+=1
	print("Continuous recap and fireworks ",markers," ",stages," frames ",frames)
	var ok=frames==6840 and markers.size()==9 and stages.size()==8 and markers[8]==[8,3240] and not game.paused and not art.festival.active and game.player.active
	print("PASS" if ok else "FAIL"," 114 s, 54 s chapter boundary and automatic return")
	await game.sound.drain()
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if ok else 1)
