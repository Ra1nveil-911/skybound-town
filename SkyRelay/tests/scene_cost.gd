extends SceneTree

var game
var dir=OS.get_environment("SKYBOUND_TEST_DIR")
var view:=Camera3D.new()
func _initialize():
	run.call_deferred()

func measure(label:String,origin:Vector3,look:Vector3,offset:Vector3):
	view.position=origin
	view.look_at(look)
	view.make_current()
	for i in 35:await process_frame
	var costs:=[]
	var total:=0.0
	var start=Time.get_ticks_usec()
	for tick in 180:
		var phase:float=sin(TAU*float(tick)/180.0)
		view.position=origin+phase*offset
		view.look_at(look+phase*offset*.4)
		await process_frame
		var end=Time.get_ticks_usec()
		costs.append((end-start)*.001)
		total+=costs[-1]
		start=end
	costs.sort()
	print("COST ",label," avg ",snapped(total/180.0,.01)," p50 ",costs[90]," p95 ",costs[170]," p99 ",costs[178]," peak ",costs[-1]," drawn ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

func run():
	var start=Time.get_ticks_msec()
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=dir+"/scene-blank.cfg"
	game.hud.save_path=dir+"/prefs-scene.cfg"
	root.add_child(game)
	game.journal.save_file=dir+"/scene-scratch.cfg"
	game.hud._begin()
	game.weather.cycle=false
	var options := OS.get_cmdline_user_args()
	if "--limited" in options:Engine.max_fps=60
	if "--no-shadows" in options:game.get_node("Sun").shadow_enabled=false
	if "--single" in options:game.get_node("Sun").directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	if "--no-aa" in options:root.msaa_3d=Viewport.MSAA_DISABLED
	if "--sync" in options:
		RenderingServer.frame_post_draw.connect(func():RenderingServer.force_sync())
	print("PROFILE ",options)
	game.player.active=false
	game.add_child(view)
	view.fov=61
	await physics_frame
	print("LOAD ",Time.get_ticks_msec()-start)
	await measure("apron",Vector3(-35,7,20),Vector3(-13,2.7,3.5),Vector3(3,0,1.5))
	await measure("square",Vector3(-7,2.4,6),Vector3(-1,1.1,0),Vector3(1.2,0,.5))
	game.player.reset_to(Vector3(-7.13,.18,11.97),0)
	game.resident_near=1
	game._talk()
	await measure("talk",Vector3(-5.97,1.6,12.73),Vector3(-7.13,1.4,10.75),Vector3(.18,0,.03))
	game._close_dialogue()
	game.player.active=false
	await measure("overlook",Vector3(-36,37,68),Vector3(8,3,-17),Vector3(43,-8,-16))
	await game.sound.drain()
	quit()
