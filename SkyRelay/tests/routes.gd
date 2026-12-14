extends SceneTree

var qa_dir = OS.get_environment("SKYBOUND_TEST_DIR") if OS.has_environment("SKYBOUND_TEST_DIR") else OS.get_user_data_dir().path_join("qa")

var p
var faults=0
var data
func _initialize():
	DirAccess.make_dir_recursive_absolute(qa_dir)
	call_deferred("run")
func route(n):
	var a=[]
	for pt in data.paths[n]:a.append(Vector2(pt[0],-pt[1]))
	return a
func walk(label,points):
	Input.action_press("village_run")
	Input.action_press("walk_forward")
	for dst in points:
		var closest=INF
		var stalled=0
		for i in 1000:
			var d=dst-Vector2(p.position.x,p.position.z)
			if d.length()<.17:break
			if d.length()<closest-.012:
				closest=d.length()
				stalled=0
			else:
				stalled+=1
				if stalled>=75:break
			p.rotation.y=atan2(-d.x,-d.y)
			await physics_frame
		if dst.distance_to(Vector2(p.position.x,p.position.z))>.28 or p.swimming:
			print("FAIL ",label," ",dst," actual ",p.position," water ",p.swimming)
			for j in p.get_slide_collision_count():
				var hit=p.get_slide_collision(j)
				var b=hit.get_collider()
				print(" hit ",b.shape_owner_get_owner(b.shape_find_owner(hit.get_collider_shape_index())).name, " at ",hit.get_position()," normal ",hit.get_normal())
			faults+=1
			Input.action_release("walk_forward")
			return false
	Input.action_release("walk_forward")
	for i in 5:await physics_frame
	print("PASS ",label," ",p.position)
	return true
func run():
	var map=load("res://village.tscn").instantiate()
	map.journal.save_file=qa_dir+"/blank.cfg"
	map.hud.save_path=qa_dir+"/no-options.cfg"
	root.add_child(map)
	await physics_frame
	map._set_paused(false)
	p=map.player
	data=JSON.parse_string(FileAccess.get_file_as_string("res://tests/walks.json"))
	map.journal.save_file=qa_dir + "/routes.cfg"
	var main=route("South gate")
	var south=main[-1]
	var east=[Vector2(1.5,2.9),Vector2(3.7,1.9)]
	var west=[Vector2(-2.75,1.8),Vector2(-2.9,-1.7),Vector2(-1.75,-3.5)]
	var orchard=west+[Vector2(-.25,-4.1),Vector2(1.25,-4.15),Vector2(2.6,-3.55)]+route("Orchard walk")+route("Inn landing")
	var spans=[]
	for v in data.bridge:spans.append(Vector2(v[0],-v[1]))
	var dock=east+route("Quayside")+[Vector2(13.5,5),Vector2(14.8,5),Vector2(15.7,7.4),Vector2(16.65,9.6)]
	var flights=route("Airfield lane")
	var itineraries={"South gate":main,"Bakery":main.slice(0,3)+route("Bakers lane"),"Clock hall":main+west+route("Clock steps"),"Florist":main+east+route("Glasshouse lane"),"Inn stair":main+orchard,"Bridge and lake cottage":main.slice(0,4)+route("Lake approach")+spans+route("Shore walk"),"Dock and boat":main+dock,"Hangar":main.slice(0,3)+flights,"Flight apron":main.slice(0,3)+flights.slice(0,6)+[Vector2(-17.5,8.15)]}
	for label in itineraries:
		if "--outer" in OS.get_cmdline_user_args():continue
		p.reset_to(Vector3(-3,.09,19.65),0)
		for i in 8:await physics_frame
		var pts=itineraries[label]
		if await walk(label,pts):
			if label=="Flight apron" and not map.can_board():
				print("FAIL not in boarding range")
				faults+=1
			pts=pts.duplicate()
			pts.reverse()
			await walk(label+" return",pts)
	var gate=[Vector2(-3,28),Vector2(1,34),Vector2(5,37),Vector2(13,44),Vector2(22,46),Vector2(33,49),Vector2(44,49),Vector2(57,49),Vector2(64,69),Vector2(71,89)]
	var pines=[Vector2(-16,2), Vector2(-15,-10),Vector2(-17,-18),Vector2(-24,-26),Vector2(-25,-49),Vector2(-25,-77)]
	var country={
		"Pier crosswalk":[Vector2(65,117),Vector2(65,136.4),Vector2(75,136.45),Vector2(75,118.8)],
		"South to dock":gate+[Vector2(65,108),Vector2(65,117),Vector2(65,146)],
		"South to beacon":gate+[Vector2(80,95),Vector2(91,99),Vector2(105,95),Vector2(111,92.7),Vector2(111.6,94.2),Vector2(115,94.9),Vector2(115,92.55)],
		"Pine lookout":pines+[Vector2(-26,-97),Vector2(-41,-112),Vector2(-69,-106),Vector2(-92,-81),Vector2(-97,-47)],
		"Peak lookout":pines+[Vector2(-5,-87),Vector2(18,-100),Vector2(18,-112),Vector2(-39,-114),Vector2(-44,-122),Vector2(-36,-130),Vector2(6,-132),Vector2(11,-141),Vector2(-13,-147)],
		"East crossing":[Vector2(24.6,14),Vector2(24.9,17),Vector2(36,20),Vector2(46,20),Vector2(59,20),Vector2(72,18),Vector2(82,33),Vector2(83,58),Vector2(71,89)],
		"West gardens":[Vector2(-3,28),Vector2(1,34),Vector2(-7,38),Vector2(-13,42),Vector2(-19,55),Vector2(-18,72),Vector2(-10,92),Vector2(4,101),Vector2(33,107),Vector2(65,108)]}
	for label in country:
		if "--outer" in OS.get_cmdline_user_args() and not ("lookout" in label or "East" in label):continue
		var start=Vector3(-3,.16,19.5)
		if "lookout" in label:start=Vector3(-16.2,.15,3)
		if "Pier" in label:start=Vector3(65,.51,117)
		if "East" in label:start=Vector3(24.6,.35,14.2)
		p.reset_to(start,0)
		for i in 10:await physics_frame
		var pts=[]
		for pt in country[label]:pts.append(Vector2(pt.x,pt.y))
		if "lookout" in label:
			var site=map.story.art.get_node("Telescope0" if label=="Pine lookout" else "Telescope1")
			var lens=site.to_global(Vector3(0,0,1.34))
			pts.append(Vector2(lens.x,lens.z))
		if await walk(label,pts):
			if "lookout" in label and map.story.highlighted!="scope":
				print("FAIL not within telescope range ",label)
				faults+=1
			pts.reverse()
			await walk(label+" return",pts)
	p.reset_to(Vector3(20,.6,5),0)
	for i in 140:await physics_frame
	print("Water swim ",p.swimming)
	if not p.swimming:faults+=1
	Input.action_release("village_run")
	print("TOTAL FAILURES ",faults)
	await map.sound.drain()
	map.queue_free()
	for i in 3:await process_frame
	quit(1 if faults else 0)
