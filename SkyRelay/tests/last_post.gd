extends "res://tests/echo_test.gd"
var last
var page
var reverse:=false
var continuous:=false

func reach(point:Vector3,goal:Vector3,label:String) -> bool:
	if not continuous:
		await position_at(point)
		return true
	ui.atlas.location=game.player.position
	var path:Array=[]
	for p in ui.atlas.road_to(goal):path.append([p.x,p.y])
	print(label, " via ",path)
	if path.is_empty():
		expect(false,"no route to "+label)
		return false
	return await walk(label,path)

func status(label):
	print(label," ",last.step," ",ui.mode," ",page.page," ",game.player.position," ",game.prompt.text)
	return failures.is_empty()

func _run():
	reverse="--reverse" in OS.get_cmdline_user_args()
	continuous="--continuous" in OS.get_cmdline_user_args()
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/last-empty.cfg"
	game.hud.save_path=output+"/last-settings.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/last.cfg"
	bind_game()
	await settle()
	await tap(KEY_4)
	expect(page.page=="record" and game.paused and not last.tracking,"chapter IV opens with no prerequisite")
	await tap(KEY_ESCAPE)
	expect(ui.title_camera.current and last.step==0,"inspection does not change save")
	await tap(KEY_4)
	await tap(KEY_E)
	await settle(12)
	expect(last.tracking and not game.gale.tracking and not game.echo.tracking,"chapter IV independent")
	print("Initial mailbox ",game.story.mailbox.global_position," ",game.player.position," ",game.prompt.text)
	await tap(KEY_E)
	expect(page.page=="invitation","open registered envelope")
	await tap(KEY_2)
	await settle(12)
	if reverse:await basket()
	if status("first clue"):await drawer()
	if not reverse and status("drawer"):await basket()
	if status("basket"):await organ()
	if status("wind"):await receiver()
	if status("light"):await cave()
	if status("rocks"):await voyage()
	if status("voyage"):await airport()
	if status("reply"):
		await tap(KEY_E)
		expect(page.page=="reply","reply at the red post box")
		await tap(KEY_1 if reverse else KEY_2)
		await settle()
		expect(last.step==last.Step.COMPLETE and page.page=="finish" and last.art.camera.current,"ending film")
		await tap(KEY_E)
		expect(not game.paused and game.player.active and last.art.last_hour<0,"return to free exploration")
		await restart()
		bind_game()
		expect(last.ledger.previous==(0 if reverse else 1) and last.ledger.data.runs==1 and last.art.parade[0].visible,"ending lights persist")
		await tap(KEY_J)
		ui.buttons.lantern_notes.pressed.emit()
		await tap(KEY_1)
		expect(last.step==last.Step.LETTER and last.data.traces==0 and last.ledger.previous>=0,"replay resets only current run")
	await game.sound.drain()
	print("LAST POST ",checks.size()," failures ",failures)
	quit(failures.size())

func bind_game():
	ui=game.hud
	story=game.story
	last=game.lantern
	page=ui.lantern_panel
	rescue=game.gale
	boat=game.boats
	panel=ui.gale_panel

func drawer():
	if not await reach(Vector3(-95,12.56,-61.95),last.SPOTS[1],"via forest road"):return
	if not await walk("cabin doorway",[[-101.07,-61.95]]):return
	await tap(KEY_E)
	expect(page.page=="cabin","drawer latch")
	await tap(KEY_1)
	expect(page.slips.size()==0,"discard incorrect opening")
	for k in [KEY_2,KEY_3,KEY_1]:await tap(k)
	expect(page.page=="trace" and last.data.traces&2,"dawn noon night")
	await tap(KEY_E)
	await tap(KEY_J)
	ui.buttons.lantern_notes.pressed.emit()
	await tap(KEY_ESCAPE)
	await tap(KEY_J)
	expect(not game.paused and last.tracking,"journal return")

func basket():
	if not await reach(Vector3(36,.4,17),last.SPOTS[0],"via lake to balloon"):return
	if not await walk("east lane",[[36,11.2]]):return
	await tap(KEY_F)
	var b=game.balloon
	expect(b.active,"basket latch")
	await tap(KEY_E)
	expect(last.data.views==0,"low reading refused")
	key(KEY_W,true)
	for i in 680:
		if b.height>32:break
		await physics_frame
	key(KEY_W,false)
	await settle(118)
	for j in ([1,0] if reverse else [0,1]):
		for i in 205:
			var diff=last.bearing_error(j)
			if absf(diff)<.04:break
			key(KEY_A,diff>0)
			key(KEY_D,diff<0)
			await physics_frame
		key(KEY_A,false)
		key(KEY_D,false)
		await tap(KEY_E)
		expect(last.data.views & (1<<j),"observe beacon "+str(j))
	expect(last.data.traces&1 and page.page=="trace","collect wind slip")
	await tap(KEY_E)
	await tap(KEY_R)
	for i in 720:
		await physics_frame
		if b.height==0:break
	await tap(KEY_F)
	expect(not b.active,"automatic descent")

func organ():
	if not await reach(Vector3(13,2.6,64.7),last.SPOTS[2],"via field to mill"):return
	if not await walk("mill door",[[13,67.72]]):return
	await tap(KEY_E)
	expect(page.page=="mill","reed organ")
	for i in 3:
		for j in 360:
			if absf(page.needle()-page.sweet())<.064:break
			await process_frame
		await tap(KEY_E)
	expect(page.page=="trace" and last.step==last.Step.BEACON,"time three chords")
	await tap(KEY_E)

func receiver():
	if reverse:game.gale.data.ending=1
	if continuous and not await reach(Vector3.ZERO,game.rooms.ENTRY[11],"via farms to lighthouse"):return
	await door(11,not continuous)
	expect(page.page=="tuner","use lighthouse desk")
	await tap(KEY_E)
	expect(page.page=="tuner","reject old frequency")
	for i in 3:
		for j in [3,5,2][i]:await tap(KEY_1+i)
	expect(page.dials==[3,5,2],"decode three clues")
	await tap(KEY_E)
	expect(last.step==last.Step.CAVE and page.page=="tide","read signal")
	await tap(KEY_E)
	await tap(KEY_Q)
	await settle()

func cave():
	var g=game.island.grotto
	var order=last.ledger.order()
	expect(order[0]==(2 if reverse else 0),"alternate sea score")
	if not await reach(g.STANDS[1]+Vector3.UP*.11,g.STANDS[1],"downcliff from lighthouse"):return
	await tap(KEY_E)
	expect(last.data.notes==0,"no progress with wrong chime")
	for k in order:
		if not await reach(g.STANDS[k]+Vector3.UP*.11,g.STANDS[k],"to chime "+str(k)):return
		await tap(KEY_E)
		print("chime ",k,game.player.position,last.data.notes)
		expect(last.ledger.sound_mask() & (1<<k),"tune cave "+str(k))
	expect(last.step==last.Step.BUOYS and page.page=="logbook","cave relay complete")
	await tap(KEY_E)
	if not continuous:
		await restart()
		bind_game()
		expect(last.step==last.Step.BUOYS and last.tracking and last.ledger.sound_mask()==7,"reload on chapter IV")

func voyage():
	if not await reach(boat.BOARD[1]+Vector3.UP*.13,boat.BOARD[1],"walk from sea cave to berth"):return
	await tap(KEY_F)
	expect(boat.selected==1,"sail south port")
	if not boat.active:return
	await sail(Vector3(70,-3,171),1.45,"channel")
	for idx in ([2,1,0] if reverse else [0,1,2]):
		await sail(last.SEA[idx],4.16,"bell "+str(idx))
		if not failures.is_empty():return
		await tap(KEY_E)
		expect(page.page=="ocean" and last.data.buoys & (1<<idx),"receive recording "+str(idx))
		await tap(KEY_E)
	await sail(Vector3(70,-3,167),1.3,"return channel")
	await sail(boat.DOCK[1],3.67,"final berth")
	await tap(KEY_F)
	expect(not boat.active and last.step==last.Step.ASCENT and page.page=="ashore","hand in recordings")
	await tap(KEY_E)

func fly_to(summit):
	var p=game.plane
	await tap(KEY_F)
	expect(game.flying,"aboard plane")
	if not game.flying:return
	key(KEY_SHIFT,true)
	for i in 840:
		await physics_frame
		if p.airborne:break
	key(KEY_SHIFT,false)
	await tap(KEY_G if summit else KEY_R)
	expect(p.airborne and p.to_summit==summit,"departure towards "+str(summit))
	for i in 3800:
		await physics_frame
		if p.last_impact>0 or (not p.airborne and p.guidance==p.Guidance.TAXI):break
	expect(game.can_leave() and p.position.distance_to(p.SUMMIT_PARK if summit else p.PARK)<.1,"park at destination")
	await tap(KEY_F)
	await settle(18)
	expect(not game.flying and game.player.active,"disembark")

func airport():
	if continuous:
		if not await reach(Vector3.ZERO,game.START,"port to willow"):return
	else:
		await tap(KEY_M)
		ui.atlas.select(0)
		await tap(KEY_E)
		await settle()
	await fly_to(true)
	expect(last.step==last.Step.POST,"summit touchdown recorded")
	if not status("summit"):return
	if not await walk("summit post",[[91.45,-146.5],[87,-145.25]]):return
	await tap(KEY_E)
	expect(page.page=="signal","open summit radio")
	await tap(KEY_2 if reverse else KEY_1)
	expect(page.page=="takehome" and last.step==last.Step.RETURN,"radio reply")
	await tap(KEY_E)
	if not await walk("summit stand",[[91.45,-146.5],[91.45,-151]]):return
	await fly_to(false)
	expect(last.step==last.Step.REPLY,"homecoming")
	await walk("mailbox on foot",[[-17.5,8.15]])
