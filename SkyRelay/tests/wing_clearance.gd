extends "res://tests/boarding.gd"

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/road.cfg"
	game.hud.save_path=qa_dir+"/road-settings.cfg"
	root.add_child(game)
	await physics_frame
	var life=game.residents.schedule
	var plane=game.plane
	
	# Compare the full walking corridor with the final eight metres of the wheel path.
	var road=life.network.get_point_path(life.ids[life.places.hangar],life.ids[life.places.square])
	var samples=[]
	for j in range(1,road.size()):
		for k in 32:
			var pt=road[j-1].lerp(road[j],k/32.)
			if pt.x< -15.:samples.append(Vector3(pt.x,0.,pt.y))
	var lead=-plane.frame.rest.WheelL.z
	var distance=plane.STRAIGHT+plane.junction.length+plane.turnaround.length-lead
	var worst=INF
	var pose=[]
	for j in range(200):
		plane.position=plane._taxi_pose(distance-j*.04,false,lead)
		for shape in plane.shapes:
			var inv=shape.global_transform.affine_inverse()
			var full=shape.shape.size*.5
			for at in samples:
				for y in [.35,.85,1.32]:
					var pt=inv*(at+Vector3.UP*y)
					var clearance=pt.distance_to(pt.clamp(-full,full))-.26
					if clearance<worst:
						worst=clearance
						pose=[at,plane.position,shape.shape.size]
	print("NEAREST ",worst," ",pose)
	check(worst>.1,"occupied paths clear of turning airplane")
	await game.sound.drain()
	quit(errors.size())
