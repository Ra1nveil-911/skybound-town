extends "res://tests/letter_test.gd"

# Test the entire chapter with the same collision and input as a normal playthrough.
func walk(label: String, path: Array) -> bool:
	var p=game.player
	key(KEY_SHIFT,true)
	key(KEY_W,true)
	for v in path:
		var dest=Vector2(v[0],v[1])
		var nearest=INF
		var stalled=0
		# The upper traverse is 57 m, longer than nine seconds of running.
		var span:=dest.distance_to(Vector2(p.position.x,p.position.z))
		var budget:=maxi(540,ceili((span/4.0+2.0)*Engine.physics_ticks_per_second))
		for tick in budget:
			var d=dest-Vector2(p.position.x,p.position.z)
			if d.length()<.18:break
			if d.length()<nearest-.012:
				nearest=d.length()
				stalled=0
			else:
				stalled+=1
				if stalled>65:break
			p.rotation.y=atan2(-d.x,-d.y)
			await physics_frame
		if dest.distance_to(Vector2(p.position.x,p.position.z))>.32 or p.swimming:
			print("Blocked ",label," at ",p.position," going to ",dest)
			for j in p.get_slide_collision_count():
				var hit=p.get_slide_collision(j)
				var b=hit.get_collider()
				print("Obstacle ",b.name," ",b.shape_owner_get_owner(b.shape_find_owner(hit.get_collider_shape_index())).name)
			key(KEY_W,false)
			key(KEY_SHIFT,false)
			expect(false,label)
			return false
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	await settle(12)
	print(label," ",p.position," ",game.prompt.text)
	expect(p.is_on_floor() and p.active and not p.swimming,label)
	return true


func visit(npc):
	expect(game.resident_near==npc,"resident %d within reach"%npc)
	if game.resident_near!=npc:return false
	for j in 3:await tap(KEY_E)
	return true


func backwards(path):
	var result=path.duplicate()
	result.reverse()
	return result


func play():
	var apron=[[-17.45,8.12],[-16.9,10.95],[-13.4,13.15],[-10.1,14.4],[-7.5,14.65],[-3.55,13]]
	var bakery=[[-4.9,12.3],[-7.29,12.02]]
	var plaza=[[-3.5,10],[-2.7,7],[-.9,3.3]]
	var florist=[[1.5,2.9],[3.7,1.9],[4.7,2.9],[5.75,3.35],[6.83,3.58]]
	var lake=[[-.4,10.6],[4.2,13.1],[8.2,14.2],[12.3,14.35],[14.8,14.62],[16.7,15.8],[18.6,16.06]]
	var bells=[[-2.75,1.8],[-3.07,1.04]]
	var inn=[[-2.75,1.8],[-2.9,-1.7],[-1.75,-3.5],[-.25,-4.1],[1.25,-4.15],[2.6,-3.55],[3.95,-3.35],[4.65,-4.85],[5.9,-5.3],[7.75,-5.2],[9.25,-5.15],[9.25,-6.25],[9.25,-9.88],[10.2,-10.14]]
	var wharf=[[16.7,15.8],[17.2,16.84]]
	var lamp=story.lamps[0].position
	var terminal=[[-16.9,10.95],[-18,11.6],[-20.8,11.89],[lamp.x,lamp.z-1.55]]
	expect(story.highlighted=="mail","letter on arrival")
	for i in 2:await tap(KEY_E)
	if not await walk("airfield to bakery",apron+bakery):return
	if not await visit(1):return
	if not await walk("bakery to florist",backwards(bakery)+[apron[-1]]+plaza+florist):return
	if not await visit(2):return
	if not await walk("florist to bridge",backwards(florist)+backwards(plaza)+lake):return
	if not await visit(4):return
	if not await walk("bridge to bells",backwards(lake)+plaza+bells):return
	expect(story.highlighted=="music","bells within reach")
	for code in [KEY_E,KEY_2,KEY_3,KEY_1,KEY_E]:await tap(code)
	expect(story.stage==story.Stage.SKY,"complete melody")
	if not await walk("bells to airplane",backwards(bells)+backwards(plaza)+backwards(apron)):return
	expect(game.can_board(),"board from path")
	await play_air(false)
	if story.stage!=story.Stage.INN:return
	if not await walk("disembark to inn",apron+plaza+inn):return
	if not await visit(3):return
	await tap(KEY_1)
	if not await walk("inn to apron lights",backwards(inn)+backwards(plaza)+backwards(apron).slice(0,4)+terminal):return
	expect(story.highlighted=="finish","airport lights within reach")
	expect(not game.can_board() and game.prompt.text.contains("挂起回信灯"),"airport delivery prompt clear of boarding")
	if not await walk("apron lights back to inn",backwards(terminal)+apron.slice(2)+plaza+inn):return
	if not await visit(3):return
	await tap(KEY_2)
	if not await walk("inn to lake lights",backwards(inn)+backwards(plaza)+lake.slice(0,5)+wharf):return
	expect(story.highlighted=="finish","lake lights within reach")
	await tap(KEY_E)
	expect(story.stage==story.Stage.COMPLETE and story.data.home==1,"one journey from mailbox to reply")


func _run():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=output+"/walk-empty.cfg"
	game.hud.save_path=output+"/walk-blank.cfg"
	root.add_child(game)
	game.journal.save_file=output+"/walk-letter.cfg"
	ui=game.hud
	story=game.story
	await settle()
	await tap(KEY_ENTER)
	await play()
	expect(story.stage==story.Stage.COMPLETE,"journey complete")
	print("Letter walk checks ",checks.size()," failures ",failures)
	await game.sound.drain()
	quit(failures.size())
