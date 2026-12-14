extends "res://tests/boarding.gd"

var p
var rig
var samples := []
var route := []
var angles := []
var markers := {}
var capture := false
var preview := false
var cam := Camera3D.new()
var worst_main := 0.0
var min_tail := INF
var min_prop := INF
var apron_gap := 0.0
var worst_runway_gap := 0.0
var ground_samples := 0

func note(label):
	print("TRACE ",label," ",p.position," pitch ",rig.attitude," guidance ",p.guidance," stage ",p.waypoint," sink ",p.climb," gear ",rig.compression)
	markers[label]=maxi(1,samples.size()) if label in ["Rotation","Touchdown","Damping","Approach","Park"] else samples.size()+1

func tick():
	await physics_frame
	var left=rig.transform * rig.pieces.WheelL.position
	var right=rig.transform * rig.pieces.WheelR.position
	var tail=rig.transform * rig.pieces.TailWheel.position
	if not p.airborne:
		worst_main=maxf(worst_main,maxf(absf(left.y+.016-rig.MAIN_RADIUS),absf(right.y+.016-rig.MAIN_RADIUS)))
		min_tail=minf(min_tail,tail.y+.016-rig.TAIL_RADIUS)
		min_prop=minf(min_prop,(rig.transform * rig.pieces.Propeller.position).y-1.39)
		if p.position.distance_to(p.PARK)<.05 or (absf(p.position.x+41)<2 and p.guidance!=p.Guidance.PARKING):
			for wheel in [left,right]:
				var centre=p.to_global(wheel)
				var ground=p._ground_at(centre,.1)
				var gap=absf(centre.y-ground-rig.MAIN_RADIUS)
				if p.position.distance_to(p.PARK)<.05:apron_gap=maxf(apron_gap,gap)
				else:
					worst_runway_gap=maxf(worst_runway_gap,gap)
					ground_samples+=1
	if preview:
		var data=[p.position.y,rig.position.x,rig.position.y,rig.position.z,rig.attitude,rig.roll,rig.aileron,rig.flap,rig.elevator,rig.rudder,rig.compression,rig.rotation_rates.x,rig.rotation_rates.y,rig.rotation_rates.z,rig.tail_yaw,rig.engine_rate,rig.load_sway,rig.pieces.Engine.position.y-rig.rest.Engine.y,p.speed]
		samples.append(data)
		route.append([p.position.x,p.position.y,p.position.z,p.rotation.y,int(p.piloted),int(rig.tail_running),int(p.airborne)])
		angles.append([rig.pieces.WheelL.rotation.x,rig.pieces.WheelR.rotation.x,rig.pieces.TailWheel.rotation.x,-rig.pieces.Propeller.rotation.z])

func snap(label:String,eye:=Vector3.ZERO):
	if not capture:return
	if not eye.is_zero_approx():
		cam.global_position=p.to_global(eye)
		cam.look_at(p.to_global(Vector3(0,1.41,0)))
		cam.make_current()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(qa_dir+"/"+label+".png")
	p.chase.make_current()

func test():
	capture="--capture" in OS.get_cmdline_user_args()
	preview="--record" in OS.get_cmdline_user_args()
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/blank-rig.cfg"
	game.hud.save_path=qa_dir+"/rig-settings.cfg"
	root.add_child(game)
	game.journal.save_file=qa_dir+"/rig-progress.cfg"
	game.hud._begin()
	game.weather.cycle=false
	p=game.plane
	rig=p.frame
	game.add_child(cam)
	cam.fov=43
	await physics_frame
	check(rig.pieces.size()==rig.PARTS.size() and p.rotor==rig.pieces.Propeller,"Blender hinge nodes")
	var wing=rig.mount.find_child("WingL",true,false)
	var mat=wing.get_active_material(0)
	var tint=wing.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	check(mat.vertex_color_use_as_albedo and tint!=null and tint.size()>100 and tint[0]!=Color.WHITE,"enamel colour reaches wing material")
	check(not rig.pieces.CockpitPilot.visible,"empty cockpit before boarding")
	check(rig.tail_running and absf((rig.transform*rig.pieces.TailWheel.position).y+.016-rig.TAIL_RADIUS)<.001,"three point rest")
	await press("board")
	check(rig.pieces.CockpitPilot.visible and not game.player.visible,"seated pilot replaces standing pose")
	note("Ignition")
	for i in 60:await tick()
	await snap("ignition",Vector3(-5.8,3.1,-7.1))
	Input.action_press("village_run")
	note("Start roll")
	var tail_lift=false
	var differential=false
	for i in 620:
		await tick()
		if absf(rig.rotation_rates.x-rig.rotation_rates.y)>1:differential=true
		if not p.airborne and p.speed>10 and not rig.tail_running:tail_lift=true
		if p.airborne:break
	check(p.airborne and tail_lift and differential,"tail rises, differential wheels in taxi")
	check(rig.flap>.05 and rig.engine_rate>20 and rig.rotation_rates.x>25,"rotation under power")
	note("Rotation")
	await snap("rotate",Vector3(-8.3,1.1,3.7))
	for i in 49:await tick()
	Input.action_release("village_run")
	Input.action_press("strafe_left")
	Input.action_press("walk_forward")
	note("Climbing turn")
	for i in 49:await tick()
	check(rig.pieces.AileronL.rotation.x<-.07 and is_equal_approx(-rig.pieces.AileronL.rotation.x,rig.pieces.AileronR.rotation.x) and rig.rudder<-.1 and rig.elevator<-.12,"opposed ailerons, rudder and elevator")
	check(p.shapes[1].basis.is_equal_approx(rig.basis) and absf(rig.roll)>.1,"banked wing collision follows art")
	await snap("bank")
	await snap("wing",Vector3(-4.6,4.6,7.5))
	Input.action_release("strafe_left")
	Input.action_release("walk_forward")
	Input.action_press("strafe_right")
	Input.action_press("walk_back")
	note("Reverse bank")
	for i in 58:await tick()
	check(rig.aileron<-.06 and rig.rudder>.1 and rig.elevator>.07,"reverse controls")
	Input.action_release("strafe_right")
	Input.action_release("walk_back")
	for i in 110:await tick()
	check(rig.rotation_rates.length()<.01 and rig.flap<.01 and rig.compression<.001,"free wheels coast down, flaps retract")
	p.paused=true
	var before=rig.pieces.Propeller.transform
	for i in 20:await physics_frame
	check(rig.pieces.Propeller.transform==before,"pause freezes parts")
	p.paused=false
	p.toggle_return()
	note("Return")
	var previous=-1
	var old_height=100
	var touch=-1
	var travel=0.0
	var down_flaps=false
	var returning_to_stand=false
	var lifts=0
	for i in 3900:
		await tick()
		if p.waypoint!=previous or (p.airborne and p.position.y<6 and i%9==0):
			print("APP ",i," ",p.position," ",p.waypoint," ",p.guidance," vz ",p.climb)
			if previous==3 and p.waypoint==0:lifts+=1
			previous=p.waypoint
		if p.airborne and p.altitude<12 and old_height>=12:
			note("Approach")
			await snap("approach")
		old_height=p.altitude
		if p.airborne and p.altitude<5 and rig.flap>.26:down_flaps=true
		if not p.airborne and touch<0:
			touch=i
			note("Touchdown")
		if touch>=0:
			if p.guidance==p.Guidance.PARKING and not returning_to_stand:
				returning_to_stand=true
				note("Taxi back")
			travel=maxf(travel,rig.compression)
			if i==touch+4:await snap("landing",Vector3(8.1,1.14,-3.9))
			if i==touch+16:note("Damping")
		if p.last_impact>0 or lifts>=2 or (not p.airborne and p.guidance==p.Guidance.TAXI):break
	note("Park")
	check(p.last_impact==0 and p.position.distance_to(p.PARK)<.25 and touch>0,"rollout and parking")
	check(down_flaps and travel>.038 and travel<.106,"approach flaps and touchdown compression")
	check(worst_main<.001 and min_tail>=-.001 and min_prop>.12,"wheel contact and propeller clearance")
	check(ground_samples>100 and apron_gap<.009 and worst_runway_gap<.009,"real apron and runway contact")
	print("MEASURED wheel to surface: apron ",apron_gap," runway ",worst_runway_gap," samples ",ground_samples)
	print("CONTACT error ",worst_main," tail min ",min_tail," prop min ",min_prop," travel ",travel)
	if game.can_leave():
		await press("board")
		for i in 150:await tick()
		check(not rig.pieces.CockpitPilot.visible and game.player.visible,"walking pilot restored")
		check(rig.engine_rate==0.0 and rig.rotation_rates.length()<.001 and absf(rig.compression-rig.STATIC_TRAVEL)<.001,"shutdown at rest")
	if preview:
		var f=FileAccess.open(qa_dir+"/flight.json",FileAccess.WRITE)
		f.store_string(JSON.stringify({"fps":60,"markers":markers,"samples":samples,"route":route,"angles":angles}))
		f.close()
	print("AIRFRAME ",errors)
	await game.sound.drain()
	quit(errors.size())
