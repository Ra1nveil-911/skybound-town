extends "res://tests/summit_flight.gd"

var book


func _to_post() -> void:
	await press("board")
	for i in 15:
		await physics_frame
	await _walk(Vector2(91.45,-146.5))
	await _walk(Vector2(87,-145.25))
	check(game.prompt.text.contains("试飞簿"),"offer at summit mailbox")


func _pick(index: int, practice: bool) -> void:
	await press("examine")
	check(game.hud.mode == game.hud.PanelState.AIR_LOG and game.paused,"open air log on foot")
	for i in 3:
		if book.selected==index:
			break
		await press("strafe_right")
	check(book._body.position.y+book._body.size.y <= book._advice.position.y and
		book._advice.position.y+book._advice.size.y <= book._postscript.position.y and
		book._postscript.position.y+book._postscript.size.y <= game.hud.buttons.air_log_main.position.y,
		"page text clears adjacent rows "+str(index))
	await press("door" if practice else "examine")
	check(book.tracking and book.lesson==index and book.practice==practice and not game.paused,"accept lesson "+str(index))
	check(not game.navigation_goal(game.player.position).is_empty(),"map points to departure")


func _depart_summit() -> void:
	await _walk(Vector2(91.45,-146.5))
	await _walk(Vector2(91.45,-151))
	await _launch()
	check(book.phase == book.Phase.FLIGHT and book.elapsed<.1,"timer starts at lift-off")


func _auto_return() -> bool:
	await press("summit_approach")
	var parked := await _arrive(p.SUMMIT_PARK)
	for i in 4:
		await physics_frame
	print("LOG ", book.stamps, " ", book.best," ",game.entry.text)
	return parked


func _circuit() -> void:
	for i in 1400:
		if p.last_impact>0 or not p.airborne or book.passed==2:
			break
		var goal: Array = game.navigation_goal(p.position)
		if goal.is_empty():
			break
		var offset: Vector3 = goal[1]-p.position
		var error: float = angle_difference(p.rotation.y,atan2(-offset.x,-offset.z))-.16*p.steering
		for action in ["strafe_left","strafe_right"]:
			if (error>.025 and action=="strafe_left") or (error<-.025 and action=="strafe_right"):
				Input.action_press(action)
			else:
				Input.action_release(action)
		await physics_frame
	Input.action_release("strafe_left")
	Input.action_release("strafe_right")
	check(book.passed==2 and p.last_impact==0,"cross jetty and windmill by hand, in order")


func _soft_landing() -> void:
	await press("summit_approach")
	for i in 2400:
		if not p.airborne or (p.waypoint==3 and p.position.z < -84.):
			break
		await physics_frame
	print("TAKEOVER ", p.position)
	await press("summit_approach")
	for i in 180:
		if not p.airborne or p.position.z < -104.:
			break
		await physics_frame
	Input.action_press("walk_back")
	for i in 330:
		if not p.airborne:
			break
		await physics_frame
	Input.action_release("walk_back")
	print("TOUCH ",p.position," sink ",p.touchdown_rate, " manual ", book.manual)
	check(book.phase == book.Phase.ROLLOUT and book.best[2]==0,"manual approach qualifies, wait for stop")
	Input.action_press("jump")
	for i in 75:
		await physics_frame
	Input.action_release("jump")
	check(not book.tracking and game.can_leave() and book.best[2]>0,"soft landing only awarded when stopped")


func _finish_suite() -> void:
	print("AIR LOG ",errors)
	await game.sound.drain()
	quit(errors.size())


func test():
	game = load("res://village.tscn").instantiate()
	game.journal.save_file = qa_dir+"/air-log-blank.cfg"
	game.hud.save_path = qa_dir+"/air-log-options.cfg"
	root.add_child(game)
	await physics_frame
	game.journal.save_file = qa_dir+"/air-log-records.cfg"
	game.hud._begin()
	game.weather.dynamic = false
	game.weather.advance(0)
	p = game.plane
	book = game.hud.air_log
	check(book!=null,"log installed")
	if not book:
		await _finish_suite()
		return
	check(book.prompt(game.player.position).is_empty() and not book.examine(),"no remote checkout")
	await _launch()
	if not await _auto_return():
		await _finish_suite()
		return
	await _to_post()
	game.echo.active_clock = true
	check(book.prompt(game.player.position).is_empty() and not book.examine(),"timed mail takes priority")
	game.echo.active_clock = false
	game.story.data.follow = true
	check(book.prompt(game.player.position).is_empty(),"explicitly tracked unopened letter has priority")
	game.story.data.follow = false
	await _pick(0,false)
	await press("examine")
	check(game.hud.buttons.air_log_cancel.visible,"can cancel before takeoff")
	game.hud.buttons.air_log_cancel.pressed.emit()
	await physics_frame
	check(not book.tracking and not game.paused and book.target(game.player.position).is_empty(),"cancellation releases navigation")
	await _pick(0,false)
	game.lantern.start()
	await physics_frame
	await physics_frame
	check(not book.tracking and book.prompt(game.player.position).is_empty(),"main story takes priority")
	game.lantern.untrack()
	await _pick(0,false)
	await _depart_summit()
	book.advance(book.LIMITS[0]+1.)
	check(not book.tracking and book.stamps==0 and p.airborne and not game.paused,"timeout leaves player in command")
	if not await _auto_return():
		await _finish_suite()
		return
	await _to_post()
	await _pick(1,true)
	await _depart_summit()
	if not await _auto_return():
		await _finish_suite()
		return
	check(book.stamps==2 and book.best[1]==0 and not book.tracking,"assisted practice earns a stamp but no time")
	await _to_post()
	await _pick(0,false)
	await _depart_summit()
	await press("pause_village")
	var start:float = book.elapsed
	for i in 24:
		await physics_frame
	check(book.elapsed==start,"pause freezes trial time")
	await press("pause_village")
	for i in 690:
		if book.passed==1:
			break
		await physics_frame
	check(book.passed==1 and book.steady>=3.0,"three continuous seconds level southbound")
	if not await _auto_return():
		await _finish_suite()
		return
	check(book.best[0]>0,"timed tea run recorded")
	await _to_post()
	await _pick(1,false)
	await _depart_summit()
	await _circuit()
	if not await _auto_return():
		await _finish_suite()
		return
	check(book.best[1]>0,"timed landmark run recorded")
	var records:Array = book.best.duplicate()
	for n in [0,2]:
		await _to_post()
		await _pick(n,true)
		await _depart_summit()
		if not await _auto_return():
			await _finish_suite()
			return
		check(book.stamps & (1<<n) and book.best==records,"assisted practice preserves best times "+str(n))
	await _to_post()
	await _pick(2,false)
	await _depart_summit()
	if not await _auto_return():
		await _finish_suite()
		return
	check(book.best[2]==0 and not book.tracking,"autopilot cannot earn manual landing")
	await _to_post()
	await _pick(2,false)
	await _depart_summit()
	await _soft_landing()
	var saved := ConfigFile.new()
	check(saved.load(game.journal.save_file)==OK,"save readable")
	var paper:Dictionary = saved.get_value("story","lantern",{})
	check(book.stamps==7 and paper.get("air_log",{}).get("stamps",0)==7 and paper.get("air_log",{}).get("best",[])==book.best,"all three stamps and personal bests saved")
	check(paper.get("step",0)==game.lantern.Step.LETTER and not paper.get("follow",true),"main story progress preserved")
	var restored = load("res://air_log.gd").new()
	restored.game=game
	restored._read_book()
	check(restored.stamps==7 and restored.best==book.best and not restored.tracking,"restore medals without resuming a timer")
	restored.free()
	await press("board")
	for i in 14:
		await physics_frame
	for point in [Vector2(77,-148.3),Vector2(85,-149),Vector2(87,-145.25)]:
		await _walk(point)
	await press("examine")
	check(game.paused and book._postscript.text==book.ENDING,"reread last-page letter after unlocking medal")
	check(book._postscript.get_combined_minimum_size().y<=59,"letter remains above actions")
	for tab in book._tabs:
		check(tab.get_combined_minimum_size().x<=226,"earned stamp fits page tab")
	await press("pause_village")
	await _pick(1,false)
	await press("pause_village")
	game.hud._rescue()
	for i in 3:
		await physics_frame
	check(not game.paused and not book.tracking and not p.at_summit() and book.stamps==7,"rescue ends trial without wiping medals")
	await _finish_suite()
