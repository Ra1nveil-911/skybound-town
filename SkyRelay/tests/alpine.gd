extends "res://tests/boarding.gd"

const TARN := Vector3(-49,30.8,-146)
const HIKE := [Vector2(-44,-122),Vector2(-47,-126.5),Vector2(-46.6,-132),Vector2(-46,-136.9),Vector2(-49,-146),Vector2(-55,-148)]
var cam := Camera3D.new()


func photo(label:String, eye:Vector3, subject:Vector3, fov:float=52, hour:float=10.35) -> void:
	if not "--capture" in OS.get_cmdline_user_args():return
	game.weather.hour=hour
	game.weather.advance(0)
	cam.global_position=eye
	cam.look_at(subject)
	cam.fov=fov
	cam.make_current()
	for i in 5:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(qa_dir+"/"+label+".png")


func ground(p:Vector2):
	var top:=Vector3(p.x,120,p.y)
	var ray:=PhysicsRayQueryParameters3D.create(top,top-Vector3.UP*140.0,1)
	var result=game.get_world_3d().direct_space_state.intersect_ray(ray)
	return result.position.y if result else -999.


func walk_to(pt:Vector2) -> bool:
	var p=game.player
	Input.action_press("walk_forward")
	Input.action_press("village_run")
	for t in 300:
		var offset=pt-Vector2(p.position.x,p.position.z)
		if offset.length()<.19:break
		p.rotation.y=atan2(-offset.x,-offset.y)
		await physics_frame
	Input.action_release("village_run")
	Input.action_release("walk_forward")
	for t in 14:await physics_frame
	print("TRAIL ",pt," -> ",p.position)
	return Vector2(p.position.x,p.position.z).distance_to(pt)<.74 and p.is_on_floor() and not p.swimming


func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/blank.cfg"
	game.hud.save_path=qa_dir+"/options.cfg"
	root.add_child(game)
	await physics_frame
	game.journal.save_file=qa_dir+"/summit.cfg"
	game.hud._begin()
	game.add_child(cam)
	game.weather.cycle=false
	game.hud.hide()
	await photo("ridge",Vector3(-76,60,-115),TARN+Vector3.UP*1.6,47)
	await photo("bells",Vector3(-27,51,-127),Vector3(-59,34,-147),41)
	await photo("shore",Vector3(-46,33.05,-134.2),Vector3(-53,32.5,-146),61)
	await photo("glacier",Vector3(-40,40,-128),TARN+Vector3(-1,1,-2),51)
	await photo("snowline",Vector3(-87,67,-98),Vector3(-34,38,-145),46)
	await photo("tarn-evening",Vector3(-56.5,33.1,-142.7),Vector3(-35,34,-146),64,17.45)
	await photo("coast",Vector3(109,23,146),Vector3(112,-2,118))
	await photo("harbour",Vector3(79,6.4,166),Vector3(65,-1,145),57)
	await photo("pond",Vector3(11.7,4.7,15.6),Vector3(21,.35,4.8),56)
	await photo("cascade",Vector3(43,13.1,-78),Vector3(55,13.6,-106),56)
	await photo("creek",Vector3(52,3,16),Vector3(56,.72,4),58)
	await photo("hills",Vector3(-127,28,104),Vector3(-158,14,50),50)
	await photo("heath",Vector3(-134,16,66),Vector3(-164,19,48),56)
	await photo("fountain",Vector3(2,2.4,4.1),Vector3(0,1.2,0),56)
	if game.paused:game.hud._begin()
	game.hud.show()
	game.player._update_view()
	var flat=true
	for i in 7:
		for j in 5:
			var h=ground(Vector2(-55+i*2,-150+j*2))
			if abs(h-TARN.y)>.04:flat=false
	print("Lake center ",ground(Vector2(-49,-146))," fork ",ground(HIKE[0]))
	check(flat,"solid level ice below all 35 samples")
	if not flat:
		await game.sound.drain()
		quit(1)
		return
	game.player.reset_to(Vector3(-44,ground(HIKE[0])+.29,-122),0)
	for i in 35:await physics_frame
	for pt in HIKE.slice(1):
		check(await walk_to(pt),"approach "+str(pt))
	for i in range(HIKE.size()-2,-1,-1):
		check(await walk_to(HIKE[i]),"return "+str(i))
	var path=JSON.parse_string(FileAccess.get_file_as_string("res://assets/alpine_route.json"))
	for a in path[0].slice(1,3)+path[1].slice(1):
		check(await walk_to(Vector2(a[0],a[1])),"bank "+str(a))
	check(game.rooms.entry==6 and game.hud.atlas.known.has(9),"door on shoreline and map stop")
	check(game.hud.atlas.known.has(8),"ice map stop")
	check((game.island.abbey_pose*Vector3(0,.09,1.09)).distance_to(game.rooms.ENTRY[6])<.001,"door matches Blender")
	check(ground(Vector2(-9,49))<4 and game.rooms.scan(Vector3(-9.46,1.8,43.77))==-1,"old chapel removed")
	game.rooms.scan(game.player.position)
	await press("door")
	check(game.rooms.inside==6,"enter chapel on foot")
	await press("door")
	check(game.rooms.inside==-1 and game.player.position.distance_to(game.rooms.ENTRY[6])<1.0,"step out at lake")
	var back=path[0].slice(0,2)+path[1].slice(0,-1)
	back.reverse()
	for a in back:
		check(await walk_to(Vector2(a[0],a[1])),"return to switchback "+str(a))
	await game.sound.drain()
	quit(errors.size())
