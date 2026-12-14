extends "res://tests/boarding.gd"

var lens:=Camera3D.new()
var frames:=0

func look(eye:Vector3, focus:Vector3, angle:float, hour:float):
	game.weather.hour=hour
	game.weather.advance(0.)
	lens.global_position=eye
	lens.look_at(focus)
	lens.fov=angle
	lens.make_current()
	game.island.detail.update_view(eye)


func shot(label,eye,look_at,fov,hour):
	look(eye,look_at,fov,hour)
	for i in 7:await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	check(image.save_png(qa_dir+"/"+label+".png")==OK,label)


func scene(n,p,q,u,v,f,g,h,k):
	for i in n:
		var t=smoothstep(0.,1.,i/float(n-1))
		look(p.lerp(q,t),u.lerp(v,t),lerpf(f,g,t),lerpf(h,k,t))
		if "--frames" in OS.get_cmdline_user_args():
			if frames==0:
				for warmup in 8:await process_frame
			await RenderingServer.frame_post_draw
			var shot_image=root.get_texture().get_image()
			if frames==0:print("FRAME SIZE ",shot_image.get_size())
			if shot_image.save_png(qa_dir+"/tarn-%04d.png"%frames)!=OK:
				push_error("Capture failed at frame %d"%frames)
				quit(1)
				return
			frames+=1
		await process_frame


func test():
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/scene.cfg"
	game.hud.save_path=qa_dir+"/settings.cfg"
	root.add_child(game)
	await physics_frame
	game.add_child(lens)
	game.hud._begin()
	game.hud.hide()
	game.player.hide()
	game.player.active=false
	game.weather.cycle=false
	var high:=Vector3(-33.6,49.2,-118.6)
	var rim:=Vector3(-43.45,40.5,-138.5)
	var centre:=Vector3(-54.52,36.93,-145.4)
	var front:=Vector3(-63.91,38.1,-148.55)
	var shore:=Vector3(-41.35,32.75,-140.63)
	if "--film" in OS.get_cmdline_user_args() or "--frames" in OS.get_cmdline_user_args():
		await scene(144,high,rim,centre,Vector3(-58.2,37.42,-145.27),48.,62.,9.76,10.44)
		await scene(141,Vector3(-42.34,32.67,-137.62),Vector3(-52.89,33.12,-142.69),Vector3(-62.08,36.86,-147.89),Vector3(-64.34,38.37,-149.65),53.,68.,13.1,13.2)
		await scene(174,Vector3(-45.54,33.18,-146.03),Vector3(-40.43,33.53,-139.74),Vector3(-65.16,38.86,-148.28),Vector3(-64.04,33.36,-147.3),57.,64.,17.38,18.97)
	else:
		await shot("moonmirror",high,centre,48,10.16)
		await shot("lakeshore",rim,Vector3(-58.2,37.42,-145.27),62,10.62)
		await shot("morning",shore,front,54,9.45)
		await shot("vespers",shore,front,54,18.77)
		await shot("mirror",Vector3(-40.43,33.53,-139.74),Vector3(-64.04,33.36,-147.3),64,18.96)
		await shot("shine",Vector3(-42.75,32.59,-139.79),Vector3(-63.65,32.7,-148.07),73,9.85)
		await shot("landing",Vector3(-62.28,33.98,-137.73),Vector3(-65.48,36.66,-150.42),75,9.28)
		await shot("bells",Vector3(-44.36,34.47,-136.75),Vector3(-62.2,37.64,-148.07),55,17.13)
		await shot("west",Vector3(-52.89,33.12,-142.69),Vector3(-64.34,38.37,-149.65),68,9.81)
		await shot("garden",Vector3(-13.9,6.21,36.77),Vector3(-4,3.31,44),51,10.21)
		await shot("bookshop",Vector3(1.1,3.67,30.1),Vector3(4.9,3.73,41),41,10.3)
		await shot("brook",Vector3(52,3,16),Vector3(56,.72,4),58,10.34)
		await shot("coast",Vector3(82,11.5,169),Vector3(63,-.4,144),49,11.1)
		await shot("pond",Vector3(11.7,4.7,15.6),Vector3(21,.35,4.8),56,9.53)
		await shot("snow",Vector3(-46.58,33.1,-139.1),Vector3(-62.11,37.89,-147.04),61,13.47)
	await game.sound.drain()
	quit(errors.size())
