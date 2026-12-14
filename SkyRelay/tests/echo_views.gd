extends "res://tests/echo_test.gd"

func story_play():
	quest=game.echo
	await snap("trilogy")
	await tap(KEY_3)
	await snap("invitation")
	await tap(KEY_E)
	await settle()
	await tap(KEY_M)
	await snap("atlas")
	await tap(KEY_M)
	quest.data.step=quest.Step.SURVEY
	quest._save()
	await tap(KEY_M)
	await snap("mountain-map")
	await tap(KEY_M)
	await position_at(ui.atlas.points[4])
	await scope(0,true)
	await tap(KEY_2)
	await position_at(ui.atlas.points[5])
	await scope(1,false)
	await tap(KEY_E)
	await snap("prepare")
	await tap(KEY_2)
	await settle()
	await tap(KEY_F)
	var p=game.plane
	p.position=Vector3(23,66,-82)
	p.airborne=true
	p.guidance=p.Guidance.MANUAL
	p.speed=16
	p.flying_time=15
	p.look_at(quest.destination(1))
	p.rotation.x=0
	p._update_camera(0,true)
	quest.took_off()
	quest.data.posted=1
	quest.seconds=34
	await settle(4)
	await snap("airmail")
	expect(quest.can_send() and ui.detail.get_combined_minimum_size().x<=ui.detail.size.x,"flight display")
	await tap(KEY_E)
	await settle(14)
	await snap("receipt")
	game.prepare_departure()
	quest.data.step=quest.Step.HEAR
	game.player.reset_to(game.START,game.START_HEADING)
	await settle()
	await tap(KEY_E)
	await snap("recipient")
	await tap(KEY_2)
	await settle(40)
	await snap("broadcast")
	var p1=quest.finale[0].position
	await settle(77)
	expect(quest.finale[0].position.distance_to(p1)>.1 and quest.chime==3,"moving letters and three chimes")
	await snap("letters")
	await tap(KEY_E)
	story.data.merge({"read":true,"heard":7,"tune":true,"sky":3,"returned":true,"sister":true,"home":1,"posted":true},true)
	story.persist()
	ui.open_letter("finish")
	await snap("onward")
	ui.buttons.next_gale.pressed.emit()
	await snap("radio")
	rescue.data.merge({"step":rescue.Step.SIGNAL,"sea":23.3,"air":19.5,"retries":0,"coda":6},true)
	rescue.choose(1)
	await snap("signal")
	quest.data.step=quest.Step.IDLE
	ui.buttons.next_echo.pressed.emit()
	await snap("link")
	await tap(KEY_E)
	quest.data.step=quest.Step.HEAR
	quest.data.route=1
	quest.finish(0)
	await settle(30)
	await snap("siblings")
	await tap(KEY_E)
	await tap(KEY_ESCAPE)
	ui.buttons.title.pressed.emit()
	await snap("three-done")
	expect(ui.chapter_marks.slice(0,3).all(func(x):return x.text=="已完成") and ui.chapter_marks[3].text=="未开始","completion labels")
