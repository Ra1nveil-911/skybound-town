extends "res://tests/boarding.gd"

func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/blank-cast.cfg"
	game.hud.save_path=qa_dir+"/blank-cast-prefs.cfg"
	root.add_child(game)
	game.journal.save_file=qa_dir+"/cast-progress.cfg"
	game.hud._begin()
	await physics_frame
	var actors=game.residents.actors
	var grove=game.island.grove
	var detail=game.island.detail
	check(actors.size()==5 and game.player.adventurer.animator.has_animation("Run"),"five residents and mobile courier")
	for i in actors.size():
		var person=actors[i]
		var rest=person.global_position
		var rig=person.find_children("*","Skeleton3D",true,false).front()
		var feet=rig.find_bone("Feet")
		var head=rig.find_bone("Look")
		var contact=rig.get_bone_global_pose(feet)
		var pose=rig.get_bone_global_pose(head)
		person.advance(.1,25,false)
		person.advance(.2,2.0,false)
		check(person.active_clip==&"Greet","one approach greeting "+str(i))
		for n in 151:person.advance(1./60,2.0,false)
		check(person.active_clip==&"Idle","greeting settles "+str(i))
		person.say("邮筒旁有个小脚印，是你回来了吗？")
		for n in 27:person.advance(1./60,2.0,true)
		check(person.active_clip==&"Talk" and not pose.is_equal_approx(rig.get_bone_global_pose(head)),"moving talk pose "+str(i))
		check(person.global_position==rest and rig.get_bone_global_pose(feet).is_equal_approx(contact),"planted feet "+str(i))
		person.advance(.12,3,false)
		check(person.active_clip==&"Idle" and person.seconds==0,"interrupted line clears "+str(i))
	game.player.reset_to(game.residents.PEOPLE[3][2]+Vector3(0,.1,1.2),0)
	for i in 16:await physics_frame
	await press("examine")
	check(game.speaker==3 and actors[3].active_clip==&"Talk","front desk starts dialogue")
	game._set_paused(true)
	var instant=actors[3].player.current_animation_position
	for i in 12:await physics_frame
	check(instant==actors[3].player.current_animation_position,"pause freezes conversation")
	game._set_paused(false)
	await press("examine")
	check(game.page==1 and actors[3].seconds>1,"second page restarts speech")
	await press("examine")
	check(game.speaker==-1 and game.player.active,"movement restored")
	game.player.reset_to(game.rooms.ENTRY[7],0)
	game.rooms.toggle()
	check(game.rooms.inside==7 and game.rooms.display.visible and game.rooms.display.player.has_animation("Idle"),"animated library exhibit")
	game.rooms.leave()
	check(not game.rooms.display.visible,"exhibit stays in library")
	check(grove.instances.size()==141 and grove.levels.size()==3 and grove.levels[0].size()==3,"shared tree families")
	check(game.island.town.find_child("Willow | pool shade*",true,false)==null and game.island.coast.find_child("Maple_*",true,false)==null,"old broadleaf meshes removed")
	var clear=true
	for t in grove.instances:
		if absf(t.position.x+41)<7.9 and absf(t.position.z)<80:clear=false
	check(clear,"runway clearance")
	var tree=grove.instances.front()
	var spot=tree.position
	grove._refresh(spot)
	var near_mesh=tree.mesh
	grove._refresh(spot+Vector3.UP*115)
	check(tree.mesh!=near_mesh,"tree distant mesh")
	grove._refresh(spot)
	check(tree.mesh==near_mesh,"tree close mesh restored")
	var bakery=game.island.town.get_node("Ochre bakery")
	detail.update_view(bakery.global_position)
	var full=bakery.mesh
	detail.update_view(Vector3.UP*140)
	print("Scenery pairs ",detail.entries.size())
	check(bakery.mesh!=full,"building switches with viewpoint")
	check(bakery.mesh.surface_get_material(0)==full.surface_get_material(0) and full.surface_get_material(0).albedo_texture!=null,"shared albedo")
	detail.update_view(bakery.global_position)
	check(bakery.mesh==full,"original building geometry restored")
	var unique:={}
	for entry in detail.entries:
		unique[entry[0].get_instance_id()]=true
	check(unique.size()==detail.entries.size(),"a unique set of paired models")
	for label in ["CloudLark","CapeLight"]:
		var matches=detail.entries.filter(func(entry):return entry[0].name==label)
		check(matches.size()==1,"one paired "+label)
		if matches.size()!=1:continue
		var pair=matches[0]
		var m=pair[0]
		var point=m.global_transform*pair[3].get_center()
		detail.update_view(point)
		check(m.mesh==pair[1] and m.mesh.surface_get_material(0).albedo_texture!=null,"close painted "+label)
		detail.update_view(point+Vector3.UP*150.)
		check(m.mesh==pair[2] and m.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"far "+label)
		detail.update_view(point)
		check(m.mesh==pair[1] and m.cast_shadow==pair[5],"close detail restored "+label)
	await game.sound.drain()
	print("CAST ",errors)
	quit(errors.size())
