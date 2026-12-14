extends "res://tests/gale_test.gd"

var quest

func scope(i:int,manual:bool) -> void:
	await tap(KEY_E)
	expect(ui.echo_panel.page=="scope" and game.story.camera.current and quest.which_scope==i,"open telescope "+str(i))
	if not verify("scope"):return
	await snap("lens"+str(i))
	await tap(KEY_E)
	expect(quest.plates & (1<<i)==0,"reject unfocused view")
	if manual:
		for t in 155:
			if ui.echo_panel.ready_light:break
			var v=ui.echo_panel.aim
			key(KEY_A,v.x>9)
			key(KEY_D,v.x< -9)
			key(KEY_W,v.y>9)
			key(KEY_S,v.y< -9)
			await physics_frame
		for n in [KEY_W,KEY_A,KEY_S,KEY_D]:key(n,false)
	else:await tap(KEY_H)
	await snap("focus"+str(i))
	await tap(KEY_E)
	expect(quest.plates & (1<<i)!=0 and ui.echo_panel.page=="plate","expose "+str(i))
	await snap("plate"+str(i))


func flight(timed:bool,order:Array) -> void:
	await tap(KEY_F)
	var plane=game.plane
	expect(game.flying,"board for mountain mail")
	await tap(KEY_E)
	expect(quest.posted==0,"ground release rejected")
	key(KEY_SHIFT,true)
	for i in 780:
		if plane.airborne and plane.speed>17:break
		await physics_frame
	key(KEY_SHIFT,false)
	expect(plane.airborne and quest.active_clock==timed,"airmail departure")
	await tap(KEY_ESCAPE)
	var before=quest.seconds
	await settle(30)
	expect(quest.seconds==before and game.paused,"pause clock")
	await tap(KEY_ESCAPE)
	for n in order:
		var closest=INF
		var target=quest.destination(n)
		for frame in 1400:
			if game.paused or plane.last_impact>0 or not plane.airborne:break
			var offset=target-plane.position
			var angle=angle_difference(plane.rotation.y,atan2(-offset.x,-offset.z))-.15*plane.steering
			key(KEY_A,angle>.025)
			key(KEY_D,angle<-.025)
			key(KEY_W,plane.position.y+maxf(0,plane.climb)*.57<quest.FLIGHT_HEIGHT-1)
			closest=minf(closest,offset.length())
			if quest.can_send() and quest.nearest(plane.position,true)==n:
				await snap("ready"+str(n))
				await tap(KEY_E)
				break
			await physics_frame
		for k in [KEY_W,KEY_A,KEY_D]:key(k,false)
		print("Flight ",n," ",plane.position," nearest ",closest," time ",quest.seconds)
		expect(quest.posted & (1<<n)!=0 and plane.last_impact==0,"mail received "+str(n))
		if not verify("post"):return
		await snap("post"+str(n))
	expect(quest.step==quest.Step.LAND and not quest.active_clock,"record both mountain stations")
	await tap(KEY_R)
	for i in 4000:
		if plane.last_impact>0 or (not plane.airborne and plane.guidance==plane.Guidance.TAXI):break
		await physics_frame
	expect(plane.last_impact==0 and quest.step==quest.Step.HEAR and plane.position.distance_to(plane.PARK)<.2,"mountain route returns without crash")
	await tap(KEY_F)
	await settle(12)


func story_play():
	quest=game.echo
	await snap("menu")
	await tap(KEY_3)
	expect(ui.echo_panel.page=="record" and ui.mode==ui.PanelState.ECHO,"direct chapter three")
	await snap("invitation")
	await tap(KEY_ESCAPE)
	expect(ui.mode==ui.PanelState.TITLE,"cancel invitation")
	ui.buttons.echo.pressed.emit()
	await tap(KEY_E)
	expect(quest.tracking and not game.story.tracked() and not game.gale.tracking,"third standalone")
	await tap(KEY_M)
	await snap("atlas")
	await tap(KEY_6)
	await tap(KEY_E)
	expect(ui.mode==ui.PanelState.ATLAS and ui.atlas.travel.disabled,"unknown fast travel refused")
	await tap(KEY_M)
	var apron=[[-17.45,8.12],[-16.9,10.95],[-13.4,13.15],[-10.1,14.4],[-7.5,14.65],[-3.55,13]]
	var library=[[-3,20],[-3,28],[1,34],[5,37],[game.rooms.ENTRY[7].x,game.rooms.ENTRY[7].z]]
	if not await walk("airfield to library",apron+library):return
	await door(7,false)
	expect(quest.step==quest.Step.SURVEY and ui.echo_panel.page=="book","library map found")
	await snap("book")
	await tap(KEY_E)
	expect(ui.mode==ui.PanelState.ATLAS and ui.atlas.travel.disabled,"no travel from room")
	await snap("inside-map")
	await tap(KEY_M)
	await tap(KEY_Q)
	await settle()
	if not verify("library"):return
	await tap(KEY_M)
	await tap(KEY_1)
	await tap(KEY_E)
	await settle()
	expect(game.can_board() and game.player.is_on_floor(),"post coach to airfield")
	var common=[[-16.2,3],[-16,2],[-15,-10],[-17,-18],[-24,-26],[-25,-49],[-25,-77]]
	var west=[[-26,-97],[-41,-112],[-69,-106],[-92,-81],[-97,-47]]
	var north=[[-5,-87],[18,-100],[18,-112],[-39,-114],[-44,-122],[-36,-130],[6,-132],[11,-141],[-13,-147]]
	if not await walk("through west woods",common+west):return
	print("West ",game.player.position," ",quest.station(0).position)
	await scope(0,true)
	if not verify("west"):return
	await tap(KEY_2)
	await settle()
	if not await walk("ridge linked trail",backwards(west)+[[-25,-77]]+north):return
	print("Peak ",game.player.position," ",quest.station(1).position)
	await scope(1,false)
	if not verify("peak"):return
	await tap(KEY_E)
	await snap("prepare")
	await tap(KEY_2)
	await settle(10)
	expect(quest.express and quest.step==quest.Step.MAIL and game.can_board(),"ready for express")
	await flight(true,[0,1])
	if not verify("express"):return
	await tap(KEY_M)
	await tap(KEY_1)
	await tap(KEY_E)
	await settle(8)
	await tap(KEY_E)
	await snap("choice")
	expect(ui.echo_panel.page=="recipient","standalone final letter")
	if not verify("recipient"):return
	await tap(KEY_2)
	expect(quest.step==quest.Step.COMPLETE and quest.data.last==1 and quest.data.best>0,"public ending")
	await snap("ending")
	await tap(KEY_E)
	await restart()
	quest=game.echo
	expect(quest.data.last==1 and quest.step==quest.Step.COMPLETE and quest.data.best>0,"mountain record survives load")
	expect(game.journal.waypoints.has(5) and game.journal.waypoints.has(4),"mountain stops saved")
	await tap(KEY_M)
	await tap(KEY_4)
	await tap(KEY_E)
	await settle()
	await door(7,false)
	expect(quest.seal.visible and ui.echo_panel.page=="souvenir","library memento")
	await snap("souvenir")
