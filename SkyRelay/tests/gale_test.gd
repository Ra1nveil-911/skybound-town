extends "res://tests/letter_walk.gd"
var rescue
var boat
var panel

func verify(label:String):
	if not failures.is_empty():print("Issue ",label," ",failures," ",game.player.position," ",rescue.step," ",game.prompt.text)
	return failures.is_empty()

func shot(tag):
	await snap("gale-"+tag)

func door(i:int,enter=true):
	if enter:
		await position_at(game.rooms.ENTRY[i]+Vector3.UP*.09)
	await tap(KEY_Q)
	await settle()
	expect(game.rooms.inside==i,"enter "+str(i))
	key(KEY_W,true)
	await settle(58)
	key(KEY_W,false)
	await settle(5)
	expect(game.rooms.near_table,"at counter "+str(i))
	await shot("desk"+str(i))
	await tap(KEY_E)


func sail(goal:Vector3,tolerance:float,label:String,stop_in_current:=false):
	var sea=boat.selected==1
	var near=INF
	var obstacle=0
	var started=false
	for i in (2350 if sea else 1480):
		var d=goal-boat.helm.position
		var dist=Vector2(d.x,d.z).length()
		near=minf(near,dist)
		if game.paused or dist<tolerance and absf(boat.speed)<.16:break
		var angle=angle_difference(boat.helm.rotation.y,atan2(-d.x,-d.z))-.154*boat.turn
		if stop_in_current and rescue.turbulence:break
		var brake=dist<tolerance*.81+boat.speed*boat.speed/(26 if sea else 9.5) or absf(angle)>1.08
		key(KEY_A,angle>.046)
		key(KEY_D,angle<-.046)
		key(KEY_SPACE,brake)
		key(KEY_W,not brake)
		if boat.limit:obstacle+=1
		if obstacle>90:break
		await physics_frame
		if not started and sea and boat.helm.position.z>173:
			started=true
			await shot(label+"-sail")
	for code in [KEY_A,KEY_D,KEY_W,KEY_SPACE]:key(code,false)
	await settle(5)
	var end=boat.helm.position.distance_to(goal)
	print("Helm ",label," at ",boat.helm.position," speed ",boat.speed," closest ",near," final ",end," goal ",goal," time ",rescue.remaining)
	expect((rescue.turbulence if stop_in_current else end<tolerance+.44) and not game.paused,"sail "+label)


func lake():
	await tap(KEY_F)
	expect(boat.selected==0,"board at lake")
	await shot("boat")
	await sail(Vector3(20.42,.42,9.65),.47,"lake-turn")
	await sail(Vector3(20.72,.42,4.28),1.44,"lake-salvage")
	await shot("case")
	await tap(KEY_E)
	expect(rescue.carried,"salvage while stopped")
	await sail(Vector3(20.48,.42,9.52),.39,"lake-return")
	await sail(boat.DOCK[0],1.41,"lake-berth")
	await tap(KEY_F)
	expect(rescue.step==rescue.Step.HARBOR and panel.page=="harbor","hand in box")
	await shot("harbor")


func rescue_trip(order:Array):
	expect(rescue.DRIFT[0].distance_to(boat.DOCK[1])>145 and rescue.DRIFT[1].distance_to(boat.DOCK[1])>185,"offshore search distances")
	expect(rescue.DRIFT[1].length()+32.<boat.OFFSHORE_LIMIT,"turning space beyond east flare")
	await tap(KEY_F)
	expect(boat.selected==1,"launch at port")
	if boat.selected!=1:return
	await settle(5)
	await shot("rescue")
	key(KEY_W,true)
	await settle(84)
	key(KEY_W,false)
	expect(rescue.running and rescue.remaining>60,"sea countdown")
	expect(rescue.duration==rescue.SEA_SECONDS+(18 if rescue.kit==0 else 0),"offshore time allowance")
	await tap(KEY_ESCAPE)
	var frozen=rescue.remaining
	await settle(10)
	expect(rescue.remaining==frozen,"pause timer")
	await tap(KEY_ESCAPE)
	await tap(KEY_J)
	expect(ui.buttons.letter_notes.disabled,"cannot skip timed rescue via journal")
	await tap(KEY_J)
	await tap(KEY_R)
	expect(game.paused and panel.page=="retry" and rescue.saved==0,"reset cannot complete rescue")
	await tap(KEY_E)
	expect(not game.paused and not rescue.running and boat.dockable(),"restart at dock")
	if not verify("port"):return
	for i in order:
		await sail(rescue.DRIFT[i],3.4,"rescue"+str(i))
		await shot("pickup"+str(i))
		await tap(KEY_E)
		expect(rescue.saved&(1<<i),"rescue "+str(i))
		if not verify("rescue"):return
	expect(rescue.data.first==order[0],"save order")
	await sail(Vector3(70,-3,166.5),1.17,"approach")
	await sail(boat.DOCK[1],3.6,"moor")
	await tap(KEY_F)
	expect(not boat.active and rescue.step==rescue.Step.SKY,"safe delivery")
	await shot("sky")


func fly_storm():
	var p=game.plane
	await tap(KEY_F)
	expect(game.flying,"board after delivery")
	key(KEY_SHIFT,true)
	for n in 680:
		if p.airborne and p.speed>=17.4:break
		await physics_frame
	key(KEY_SHIFT,false)
	expect(p.airborne and rescue.running,"liftoff starts timer")
	for n in 3:
		var snapped=false
		var nearest=INF
		for tick in 1300:
			if rescue.gate!=n or not rescue.running or game.paused:break
			var d=rescue.GATES[n]-p.position
			nearest=minf(nearest,d.length())
			var angle=angle_difference(p.rotation.y,atan2(-d.x,-d.z))-.15*p.steering
			key(KEY_A,angle>.025)
			key(KEY_D,angle<-.025)
			key(KEY_W,n>0 and p.position.y+maxf(0,p.climb)*.57<rescue.GATES[n].y-1)
			if not snapped and d.length()<57:
				snapped=true
				await shot("flight"+str(n))
			await physics_frame
		for code in [KEY_A,KEY_D,KEY_W]:key(code,false)
		print("Gate ",n," closest ",nearest," pos ",p.position," t ",rescue.remaining)
		expect(rescue.gate>n,"fly gate "+str(n))
		if not verify("gate"):return
	expect(rescue.step==rescue.Step.LAND and p.crosswind==0,"storm clears")
	await tap(KEY_R)
	for i in 3800:
		if game.paused or p.last_impact>0 or (not p.airborne and p.guidance==p.Guidance.TAXI):break
		await physics_frame
	expect(rescue.step==rescue.Step.SIGNAL and p.position.distance_to(p.PARK)<.15,"land at airport")
	await tap(KEY_F)
	await settle(10)
	expect(not game.flying and game.player.active,"leave airplane")


func lamp(ending:int,continue_story:=false):
	expect(panel.page=="signal" and game.paused,"lamp control")
	await shot("signal")
	await tap(KEY_E)
	expect(panel.catches==0,"reject wrong timing")
	for i in 3:
		for tick in 220:
			if absf(panel.needle.position.x-panel.sweet_spot*490)<31:break
			await process_frame
		await tap(KEY_E)
		expect(panel.catches==i+1,"tune "+str(i))
	await shot("choice")
	await tap(KEY_1+ending)
	expect(rescue.step==rescue.Step.COMPLETE and rescue.data.get("ending")==ending and not rescue.tracking,"complete ending "+str(ending))
	await shot("ending"+str(ending))
	if continue_story:return
	await tap(KEY_E)
	await tap(KEY_Q)
	expect(game.rooms.inside<0 and game.player.active,"return to village")


func story_play():
	await shot("title")
	ui.buttons.storm.pressed.emit()
	await shot("radio")
	await tap(KEY_ESCAPE)
	expect(ui.mode==ui.PanelState.TITLE,"cancel briefing")
	ui.buttons.storm.pressed.emit()
	await tap(KEY_E)
	expect(rescue.tracking and rescue.step==rescue.Step.CLOCK and not game.paused,"new quest direct")
	await door(1)
	expect(panel.page=="dispatch","clock radio")
	await shot("dispatch")
	await tap(KEY_2)
	await tap(KEY_Q)
	expect(rescue.side==1 and rescue.step==rescue.Step.KIT,"choose flower")
	await door(2)
	expect(rescue.kit==1 and rescue.step==rescue.Step.CASE,"get wax")
	await tap(KEY_Q)
	await position_at(boat.BOARD[0]+Vector3.UP*.08)
	if not verify("intro"):return
	await lake()
	if not verify("lake"):return
	await tap(KEY_1)
	expect(game.player.position.z>140,"to south")
	if not await walk("down to launch",[[65,146],[65,149],[65,156],[65,160]]):return
	await rescue_trip([0,1])
	if not verify("rescue"):return
	await tap(KEY_1)
	await settle()
	await fly_storm()
	if not verify("flight"):return
	await door(5)
	await lamp(1)
	if not verify("lamp"):return
	await restart()
	rescue=game.gale
	expect(rescue.step==rescue.Step.COMPLETE and game.weather.rescue_light==1 and rescue.data.best>0,"ending reload")
	expect(game.rooms.visited.has(1) and game.rooms.visited.has(2) and game.rooms.visited.has(5),"room history")
	expect(game.story.stage==game.story.Stage.SEALED,"legacy letter independent")
	await tap(KEY_J)
	ui.buttons.gale_notes.pressed.emit()
	await tap(KEY_1)
	expect(rescue.step==rescue.Step.CLOCK and rescue.data.best>0,"replay retains best")


func _run():
	capture="--capture" in OS.get_cmdline_user_args()
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/gale-new-empty.cfg"
	game.hud.save_path=output+"/gale-options-empty.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/gale-save.cfg"
	ui=game.hud
	panel=ui.gale_panel
	story=game.story
	rescue=game.gale
	boat=game.boats
	await settle()
	await story_play()
	print("GALE ",checks.size()," pass ",failures)
	await game.sound.drain()
	quit(failures.size())
