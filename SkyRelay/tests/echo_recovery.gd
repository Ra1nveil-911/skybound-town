extends "res://tests/echo_test.gd"

func active_run():
	quest.data.merge({"step":quest.Step.MAIL,"plates":3,"posted":0,"follow":true,"express":true},true)
	quest._save()
	if not game.flying:game.change_vehicle()
	game.plane.position=quest.destination(0)+Vector3(0,0,5)
	game.plane.airborne=true
	game.plane.guidance=game.plane.Guidance.MANUAL
	game.plane.speed=16
	game.plane.flying_time=10
	game.plane.rotation.y=0
	quest.took_off()


func story_play():
	quest=game.echo
	await tap(KEY_3)
	await tap(KEY_E)
	await settle()
	await tap(KEY_M)
	expect(ui.atlas.road_to(ui.atlas.points[3]).size()>3,"airport to library map route")
	expect(ui.atlas.road_to(ui.atlas.points[5]).size()>6,"airport to summit map route")
	await tap(KEY_M)
	active_run()
	await tap(KEY_E)
	expect(quest.posted==1 and quest.active_clock,"first receipt")
	quest.seconds=.02
	await settle()
	expect(game.paused and ui.echo_panel.page=="retry","express time exceeded")
	await snap("retry-post")
	await tap(KEY_2)
	expect(quest.posted==0 and quest.plates==3 and quest.express and not game.plane.airborne,"retry flight only")
	active_run()
	await tap(KEY_E)
	quest.seconds=.02
	await settle()
	await tap(KEY_1)
	expect(quest.posted==1 and not quest.express and game.plane.airborne and not game.paused,"keep receipt on overtime")
	game.plane.position=quest.destination(1)
	await tap(KEY_E)
	expect(quest.posted==3 and not quest.data.has("best"),"no invalid speed medal")
	active_run()
	await tap(KEY_E)
	await restart()
	quest=game.echo
	expect(quest.posted==1 and not quest.express and not quest.active_clock and quest.plates==3,"resume ordinary mail after interruption")
	game.echo.data.step=quest.Step.HEAR
	game.echo.data.route=-1
	await settle()
	await tap(KEY_E)
	var hour=game.weather.hour
	await tap(KEY_2)
	await settle(11)
	expect(game.echo.cinema.current and game.weather.hour>18.0,"evening finale")
	await snap("public-finale")
	await tap(KEY_E)
	expect(absf(game.weather.hour-hour)<.1 and not game.echo.cinema.current and game.player.active,"restore weather and camera")
	await position_at(game.residents.PEOPLE[0][2]+Vector3(0,.13,1.1))
	await tap(KEY_E)
	expect(game.speech[0].contains("金线"),"airport reaction")
	await tap(KEY_ESCAPE)
	for i in ui.atlas.points.size():
		ui.atlas.known[i]=true
		await tap(KEY_M)
		if i<10:await tap(KEY_1+i if i<9 else KEY_0)
		else:
			ui.atlas.buttons[i].pressed.emit()
			await settle(2)
		expect(ui.atlas.selected==i,"select stop "+str(i))
		await tap(KEY_E)
		await settle(32)
		var p:Vector3=game.player.position
		print("Arrival ",i," at ",p)
		expect(game.player.is_on_floor() and not game.player.swimming and p.distance_to(ui.atlas.points[i])<1.5,"safe stop "+str(i))
