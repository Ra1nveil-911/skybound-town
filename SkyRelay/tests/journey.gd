extends SceneTree

var game
var held := {}
var failures := []
var checks := []
var output := OS.get_environment("SKYBOUND_TEST_DIR") if OS.has_environment("SKYBOUND_TEST_DIR") else OS.get_user_data_dir().path_join("qa")

func _initialize():
	DirAccess.make_dir_recursive_absolute(output)
	call_deferred("_run")

func key(code, down):
	if held.get(code,false) == down:
		return
	var event=InputEventKey.new()
	event.pressed=down
	event.physical_keycode=code
	event.keycode=code
	held[code]=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code):
	key(code,true)
	await physics_frame
	key(code,false)
	await physics_frame

func expect(ok, label):
	print("PASS " if ok else "FAIL ",label)
	if ok:checks.append(label)
	else:failures.append(label)

func _run():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/journey-blank.cfg"
	game.hud.save_path=output+"/journey-blank-options.cfg"
	root.add_child(game)
	for i in 8:await physics_frame
	game.journal.save_file=output+"/sortie.cfg"
	await tap(KEY_ENTER)
	for i in 15:await physics_frame
	expect(not game.paused and game.player.active,"start with Enter")
	await tap(KEY_F)
	expect(game.flying,"F at initial spawn")
	var plane=game.plane
	key(KEY_SHIFT,true)
	for i in 720:
		if plane.airborne and plane.speed>18:break
		await physics_frame
	key(KEY_SHIFT,false)
	expect(plane.airborne and game.journal.flights==1,"taxi and lift off")
	await tap(KEY_C)
	expect(plane.orbit_view==1,"change view")
	var goal=game.journal.STAMPS[0][1]
	var closest=INF
	for i in 1140:
		var offset=goal-plane.position
		closest=minf(closest,offset.length())
		if game.journal.stamps.has(0) or plane.last_impact>0:break
		var error=angle_difference(plane.rotation.y,atan2(-offset.x,-offset.z))-.14*plane.steering
		key(KEY_A,error>.028)
		key(KEY_D,error<-.028)
		key(KEY_W,plane.position.y+maxf(plane.climb,0)*.57 < 41.0)
		await physics_frame
	for k in [KEY_A,KEY_D,KEY_W]:key(k,false)
	print("Position ",plane.position," nearest ",closest)
	expect(game.journal.stamps.has(0) and plane.airborne,"collect lighthouse stamp in flight")
	await tap(KEY_R)
	expect(plane.guidance==plane.Guidance.RETURNING,"return on R")
	for i in 3900:
		if plane.last_impact>0 or (not plane.airborne and plane.guidance==plane.Guidance.TAXI):break
		await physics_frame
	expect(game.journal.landings==1 and plane.position.distance_to(plane.PARK)<.2 and plane.last_impact<=0,"land and park without recovery")
	await tap(KEY_F)
	for i in 12:await physics_frame
	expect(game.player.active and game.player.is_on_floor() and not game.flying,"F disembark")
	key(KEY_W,true)
	var initial=game.player.position
	for i in 35:await physics_frame
	key(KEY_W,false)
	expect(initial.distance_to(game.player.position)>.44,"walk after flying")
	var file=FileAccess.open(output.path_join("journey.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":checks,"failed":failures,"stamp":game.journal.stamps,"flights":game.journal.flights,"landings":game.journal.landings}, "  "))
	file.close()
	await game.sound.drain()
	quit(failures.size())
