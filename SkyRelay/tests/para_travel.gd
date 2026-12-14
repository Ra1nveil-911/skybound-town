extends "res://tests/boarding.gd"

var d
var atlas
var capture:=false
func settle(n:=6):
	for f in n:await physics_frame

func tap(key):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=key
		e.physical_keycode=key
		e.pressed=down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await physics_frame

func still(label):
	if not capture:return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(qa_dir+"/"+str(label)+".png")

func wait_land(n:int=1000):
	for j in n:
		if not d.active:break
		await physics_frame
	await settle(5)

func test():
	capture="--capture" in OS.get_cmdline_user_args()
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/newgame.cfg"
	game.hud.save_path=qa_dir+"/blankprefs.cfg"
	root.add_child(game)
	game.journal.save_file=qa_dir+"/trip.cfg"
	d=game.drop
	atlas=game.hud.atlas
	await tap(KEY_ENTER)
	await settle(12)
	check(game.player.active and game.player.is_on_floor(),"boots to the starting pad")
	await tap(KEY_M)
	await tap(KEY_L)
	await tap(KEY_X)
	check(game.paused and not d.active and atlas.selected==14,"unknown islet is hidden")
	await still("unmarked")
	await tap(KEY_4)
	await still("map")
	Input.action_press("village_run")
	await tap(KEY_X)
	await settle(16)
	check(d.active and d.motion.guided,"holding sprint across takeoff does not cancel automatic guidance")
	Input.action_release("village_run")
	check(d.active and d.camera.current and not game.player.active,"map starts a jump to a new stop")
	if not d.active:
		print("BLOCKED ",atlas.selected," ",game.player.is_on_floor()," ",game.hud.mode," ",atlas.jump_button.disabled)
		await game.sound.drain()
		quit(2)
		return
	await tap(KEY_ESCAPE)
	var pos=game.player.position
	await settle(10)
	check(game.paused and pos==game.player.position and game.hud.buttons.journal.disabled,"pause holds skydiver")
	await tap(KEY_ESCAPE)
	await tap(KEY_SPACE)
	await settle(100)
	check(d.wing.visible and d.motion.fill==1. and d.camera.current and not game.player.active,"manual canopy opens after resume")
	await still("opening")
	await tap(KEY_M)
	check(game.paused and not atlas.can_go() and atlas.jump_button.disabled,"map cannot replace active jump")
	await tap(KEY_M)
	await tap(KEY_C)
	check(d.far_view and d.camera.current,"switch to wide view")
	await wait_land()
	check(not d.active and game.player.active and game.player.is_on_floor(),"ground movement restored")
	check(game.player.position.distance_to(d.PADS[3])<1.,"initial descent reaches the bookstore")
	check(not d.wing.attached and game.player.adventurer.animator.active,"original skeleton restored")
	await tap(KEY_M)
	await tap(KEY_1)
	await tap(KEY_X)
	await settle(120)
	Input.action_press("village_run")
	await settle(2)
	check(not d.motion.guided,"fresh sprint after release takes control")
	Input.action_press("strafe_right")
	await settle(21)
	Input.action_release("strafe_right")
	Input.action_release("village_run")
	check(d.active and d.motion.steer>.2 and not d.motion.guided,"steering cancels the guide")
	await tap(KEY_ESCAPE)
	game.hud.buttons.rescue.pressed.emit()
	await settle(10)
	check(game.can_board() and not d.active and not d.wing.visible and game.player.active,"safe reset in flight")
	var before=game.journal.letter.duplicate(true)
	for i in 14:
		atlas.open(game.hud.PanelState.PLAY)
		game.hud.set_mode(game.hud.PanelState.ATLAS)
		await tap(KEY_1+i if i<9 else KEY_0 if i==9 else KEY_A+i-10)
		await tap(KEY_X)
		check(d.active and d.pad_index==i,"launch "+str(i))
		if not d.active:break
		if capture and i in [0,1,5,7,8,11,13]:
			await settle(142)
			await still("silk"+str(i))
		await wait_land()
		var offset=game.player.position.distance_to(d.PADS[i])
		print("ARRIVED ",i," at ",game.player.position," difference ",offset," t ",d.motion.elapsed)
		check(not d.active and game.player.is_on_floor() and not game.player.swimming and offset<1.1,"accurate safe feet at "+str(i))
		if d.active or game.player.swimming or not game.player.is_on_floor():
			game.hud._rescue()
			await settle(15)
	check(game.journal.flights==0 and game.journal.landings==0 and game.journal.letter==before,"map tickets do not count as flights or quests")
	game.hud._rescue()
	await settle(12)
	await tap(KEY_F)
	await tap(KEY_X)
	check(game.flying and not d.active and d.arm_time==0.,"no ejection on taxiway")
	Input.action_press("village_run")
	for k in 1200:
		if game.plane.airborne:break
		await physics_frame
	Input.action_release("village_run")
	await tap(KEY_X)
	check(game.plane.airborne and not d.active and not d.arm_time,"low exit refused")
	Input.action_press("walk_forward")
	for k in 900:
		if game.plane.altitude>50.:break
		await physics_frame
	Input.action_release("walk_forward")
	await tap(KEY_X)
	check(game.flying and d.arm_time>0 and not d.active,"confirm genuine departure")
	await tap(KEY_X)
	check(not game.flying and game.plane.ferrying and d.active and game.player.visible,"diver and remote pilot separated")
	await settle(15)
	await tap(KEY_SPACE)
	await settle(90)
	check(d.motion.fill==1 and d.wing.visible,"full wing over terrain")
	await still("free")
	await wait_land(1850)
	check(not d.active and game.player.active,"land from the airplane")
	for k in 5500:
		if not game.plane.ferrying:break
		await physics_frame
	check(not game.plane.ferrying and not game.plane.piloted and game.plane.position.distance_to(game.plane.PARK)<.25,"plane parks independently")
	check(game.journal.landings==0 and game.journal.flights==1,"empty plane never earns mission credit")
	game.player.reset_to(game.balloon.STEP+Vector3.UP*.06,0.)
	await settle(12)
	await tap(KEY_F)
	Input.action_press("walk_forward")
	await settle(620)
	Input.action_release("walk_forward")
	await tap(KEY_X)
	await tap(KEY_X)
	check(d.active and game.balloon.unmanned and not game.balloon.active,"jump from balloon")
	await wait_land(1800)
	await settle(780)
	print("BASKET ",game.balloon.height," ",game.balloon.speed," ",game.balloon.unmanned)
	check(not d.active and not game.balloon.unmanned and game.balloon.height==0.,"empty basket returns")
	game.player.reset_to(game.balloon.STEP+Vector3.UP*.06,0.)
	await settle(12)
	await tap(KEY_F)
	check(game.balloon.active,"basket reusable after skydive")
	game.balloon.reset_ride()
	await settle(5)
	d._begin(Vector3(19,47,240),Vector3(0,0,1),PI,-1)
	await wait_land()
	check(game.player.swimming and game.player.active and d.travel.splashes>0 and d.motion.fill==1.,"reserve opens and sea entry becomes swimming")
	game.hud._rescue()
	await settle(10)
	await tap(KEY_M)
	await tap(KEY_2)
	await tap(KEY_X)
	await settle(80)
	await tap(KEY_ESCAPE)
	game.hud.buttons.title.pressed.emit()
	await tap(KEY_1)
	await tap(KEY_E)
	await settle(12)
	check(not d.active and game.player.active and not d.wing.visible and game.can_board(),"chapter change clears every temporary flight state")
	print("PARA ",errors)
	await game.sound.drain()
	quit(errors.size())
