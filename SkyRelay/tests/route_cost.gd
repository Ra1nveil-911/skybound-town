extends "res://tests/flight_film.gd"

# Run in a visible window with --normal --boot. Keep the raw traces out of the game PCK.
var label_now:="arrival"
var tracks:=[]
var start_at:=0
var previous:=0
var last_ticks:=0

var drawn_at_start:=0
var max_stale:=0
var stale:=0
var prior_drawn:=0

func shot(label):
	label_now=label
	if label=="ignition":
		var sun:DirectionalLight3D=game.get_node("Sun")
		print("VIDEO window ",root.size," AA ",root.msaa_3d," scale ",root.scaling_3d_scale,
			" shadows ",sun.shadow_enabled," mode ",sun.directional_shadow_mode,
			" range ",sun.directional_shadow_max_distance)
		drawn_at_start=Engine.get_frames_drawn()
		prior_drawn=drawn_at_start
		last_ticks=Engine.get_physics_frames()
		start_at=Time.get_ticks_usec()
	super.shot(label)

func record():
	super.record()
	if not measured or start_at==0:return
	var now:=Time.get_ticks_usec()
	var drawn:=Engine.get_frames_drawn()
	stale=stale+1 if drawn==prior_drawn else 0
	max_stale=maxi(max_stale,stale)
	prior_drawn=drawn
	if previous>0:
		var at:Vector3=p.position
		var pose:Vector3=p.chase.global_position
		var ms:=.001*(now-previous)
		var nr:=Engine.get_physics_frames()
		tracks.append([
			label_now,snappedf(.000001*(now-start_at),.001),ms,nr-last_ticks,
			snappedf(at.x,.1),snappedf(at.y,.1),snappedf(at.z,.1),
			snappedf(p.rotation.y,.01),
			snappedf(pose.x,.1),snappedf(pose.y,.1),snappedf(pose.z,.1),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			snappedf(1000.*Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS),.01),
			snappedf(1000.*Performance.get_monitor(Performance.TIME_PROCESS),.01),
			int(Performance.get_monitor(Performance.MEMORY_STATIC))
		])
		last_ticks=nr
	previous=now

func finish():
	var renders:=prior_drawn-drawn_at_start
	print("DISPLAY ",renders," frames / ",tracks.size()," stalls ",max_stale)
	check(tracks.size()>100 and renders>=.995*tracks.size() and max_stale<4,"route rendered")
	var trace=FileAccess.open(qa_dir.path_join("route.csv"),FileAccess.WRITE)
	trace.store_line("phase,seconds,ms,ticks,x,y,z,yaw,camX,camY,camZ,primitives,calls,physics,process,memory")
	for row in tracks:trace.store_csv_line(PackedStringArray(row))
	trace.close()
	tracks.sort_custom(func(a,b):return a[2]>b[2])
	print("WORST ",tracks.slice(0,4))
	await super.finish()
