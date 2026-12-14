extends "res://tests/last_post.gd"

# One save, gameplay controls only. The route follows the player's atlas.
func go(goal:Vector3, label:String) -> bool:
	return await reach(goal,goal,label)

func next_button(id:String) -> bool:
	var b=ui.buttons[id]
	expect(b.is_visible_in_tree() and not b.disabled,"available "+id)
	if not failures.is_empty():return false
	var pos=b.get_global_rect().get_center()
	var hover=InputEventMouseMotion.new()
	hover.position=pos
	root.push_input(hover,true)
	await process_frame
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.position=pos
		event.global_position=pos
		event.pressed=pressed
		event.button_index=MOUSE_BUTTON_LEFT
		event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event,true)
		await process_frame
	return true

func coach_home():
	for k in [KEY_M,KEY_1,KEY_E]:await tap(k)
	await settle()
	expect(game.can_board() and game.player.is_on_floor(),"return by coach")

func storm():
	if not await next_button("next_gale"):return
	expect(panel.message.text.contains(story.PLACES[1]),"lake lantern on the radio")
	await tap(KEY_E)
	await settle()
	expect(rescue.step==rescue.Step.CLOCK and rescue.tracking,"accept radio from first chapter")
	if not verify("first handoff"):return
	if not await go(game.rooms.ENTRY[1],"lake to town hall"):return
	await door(1,false)
	expect(panel.page=="dispatch","dispatch from town hall")
	await tap(KEY_2)
	await tap(KEY_Q)
	await settle()
	if not await go(game.rooms.ENTRY[2],"clock to florist"):return
	await door(2,false)
	expect(rescue.kit==1,"wax supplies")
	await tap(KEY_Q)
	await settle()
	if not await go(boat.BOARD[0],"florist to lake berth"):return
	if not verify("stores"):return
	await lake()
	if not verify("case"):return
	await tap(KEY_1)
	await settle()
	if not await go(boat.BOARD[1],"south port ramp"):return
	await rescue_trip([0,1])
	if not verify("rescue"):return
	await tap(KEY_1)
	await settle()
	await fly_storm()
	if not verify("air"):return
	if not await go(game.rooms.ENTRY[5],"aircraft to hangar"):return
	await door(5,false)
	await lamp(0,true)

func mountain():
	if not await next_button("next_echo"):return
	expect(ui.echo_panel.page=="record" and ui.echo_panel.body.text.contains(story.PLACES[1]),"radio to mountain mail")
	await tap(KEY_E)
	await settle()
	if game.rooms.inside>=0:await tap(KEY_Q)
	await settle()
	if not await go(game.rooms.ENTRY[7],"hangar to bookshop"):return
	await door(7,false)
	expect(quest.step==quest.Step.SURVEY and ui.echo_panel.page=="book","old chart")
	await tap(KEY_2)
	await tap(KEY_Q)
	await settle()
	if not verify("books"):return
	await coach_home()
	if not await go(ui.atlas.points[4],"forest scope trail"):return
	await scope(0,true)
	if not verify("west telescope"):return
	await tap(KEY_2)
	await settle()
	if not await go(ui.atlas.points[5],"ridge trail"):return
	await scope(1,false)
	if not verify("north telescope"):return
	await tap(KEY_E)
	await tap(KEY_1)
	await settle(12)
	await flight(false,[0,1])
	if not verify("third flight"):return
	expect(quest.data.route==1,"return to first chapter's lake lamp")
	if not await go(story.lamps[1].position,"return to the first lantern"):return
	await tap(KEY_E)
	expect(ui.echo_panel.page=="recipient","choose who hears the reply")
	if not verify("recipient"):return
	await tap(KEY_2)
	expect(quest.step==quest.Step.COMPLETE and quest.data.last==1,"public bells")
	await tap(KEY_2)
	expect(page.page=="record" and page.body.text.contains("钟声"),"bells remembered in final chapter")
	await tap(KEY_E)
	await settle()

func homeward():
	await coach_home()
	await tap(KEY_E)
	expect(page.page=="invitation","return to willow mailbox")
	await tap(KEY_2)
	await settle()
	if status("homeward"):await drawer()
	if status("drawer"):await basket()
	if status("basket"):await organ()
	if status("wind"):await receiver()
	if status("light"):await cave()
	if status("cave"):await voyage()
	if status("voyage"):await airport()
	if not status("airfield"):return
	await tap(KEY_E)
	expect(page.page=="reply","final reply")
	await tap(KEY_2)
	await settle()
	expect(last.step==last.Step.COMPLETE and last.art.camera.current,"last shot")
	await settle(60*54)
	expect(last.art.in_festival and last.art.festival.active,"four memories lead into the fireworks")
	await settle(60*60)
	expect(not last.art.in_festival and not last.art.festival.active,"finish complete sixty-second display")
	expect(game.journal.travel.landings==0 and game.journal.travel.splashes==0,"all four chapters without parachuting")
	await settle()
	expect(game.player.active and not game.paused,"return from credits")

func _run():
	continuous=true
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/campaign-empty.cfg"
	game.hud.save_path=output+"/campaign-options.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/campaign.cfg"
	bind_game()
	quest=game.echo
	await settle()
	await tap(KEY_ENTER)
	await play()
	if verify("chapter one"):await storm()
	if verify("chapter two"):await mountain()
	if verify("chapter three"):await homeward()
	if verify("chapter four"):
		await restart()
		bind_game()
		quest=game.echo
		expect(story.stage==story.Stage.COMPLETE and story.data.home==1,"saved first choice")
		expect(rescue.step==rescue.Step.COMPLETE and rescue.data.ending==0,"saved storm choice")
		expect(quest.step==quest.Step.COMPLETE and quest.data.last==1,"saved mountain choice")
		expect(last.step==last.Step.COMPLETE and last.ledger.previous==1,"saved fourth choice")
		expect(game.player.active and not game.paused,"postgame movement")
	await game.sound.drain()
	print("CAMPAIGN ",checks.size()," ",failures)
	quit(failures.size())
