extends SceneTree

var output=OS.get_environment("SKYBOUND_TEST_DIR")
var issues:=0
func _initialize():
	check_launch.call_deferred()

func snap(label:String):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var screen=root.get_texture().get_image()
	if screen.save_png(output.path_join("launch-"+label+".png"))!=OK:issues+=1

func check_launch():
	var start:=Time.get_ticks_msec()
	var path=ProjectSettings.get_setting("application/run/main_scene")
	print("Launch path ",path)
	if change_scene_to_file(path)!=OK:
		quit(1)
		return
	var first:=false
	var preview:=false
	for i in 250:
		await process_frame
		if current_scene and current_scene.name=="FirstLight" and not first and current_scene.progress>.15:
			await snap("island")
			first=true
		if current_scene and current_scene.name=="FirstLight" and not preview and current_scene.progress>.84:
			var village=root.get_node_or_null("WillowSquare")
			if village:
				preview=true
				if village.paused and not village.player.active and not village.hud.visible:
					print("PASS input blocked behind loading art")
				else:issues+=1
				await snap("airways")
		if current_scene and current_scene.name=="WillowSquare":break
	if not current_scene or current_scene.name!="WillowSquare":
		print("FAIL startup")
		quit(1)
		return
	var g=current_scene
	for j in 10:await process_frame
	print("Launch to title ",Time.get_ticks_msec()-start," ms; scenes remaining ",g.island.prepared.keys())
	if first and preview and g.hud.visible and g.hud.title_camera.current and g.island.prepared.is_empty() and g.hud.buttons.start.has_focus() and g.get_node_or_null("ScoutingView")==null:print("PASS player launch")
	else:issues+=1
	await snap("title")
	var key=InputEventKey.new()
	key.physical_keycode=KEY_ENTER
	key.keycode=KEY_ENTER
	key.pressed=true
	Input.parse_input_event(key)
	await process_frame
	key=key.duplicate()
	key.pressed=false
	Input.parse_input_event(key)
	for i in 22:await physics_frame
	if not g.paused and g.player.is_on_floor() and g.player.active:print("PASS play after startup")
	else:issues+=1
	await snap("play")
	await g.sound.drain()
	quit(issues)
