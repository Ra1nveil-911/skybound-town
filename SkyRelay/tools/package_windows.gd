extends SceneTree

# The runtime reads GLBs, WAVs and PNGs directly, so retain the original file formats.
const GAME_FILES := [
	"glide.gd","drop.gd","canopy.gd","assets/canopy.glb","windrose.gd","assets/windrose.glb",
	"memories.gd","festival.gd",
	"boot.gd","boot.tscn","assets/homeward.jpg","air_log.gd","tideglass.gd","passport.gd",
	"daily_scene.gd","counter.gd","assets/errands.glb",
	"instruments.gd","flight_recorder.gd","timetable.gd","assets/skylark_instruments.glb",
	"assets/valley.glb","assets/chapel.glb","assets/abbey.json","assets/abbey_glint.png",
	"assets/alpine.glb","assets/soundings.png","assets/alpine_route.json","assets/alpine_chart.png","assets/alpine_trails.png",
	"assets/harvest.glb","assets/harvest.json","assets/harvest_paths.png",
	"balloon.gd","beacon.gd","assets/beacon.glb","assets/beacon_port.glb","airpark.gd","assets/airpark.glb",
	"pine_lodge.gd","assets/pine_lodge.glb",
	"summit.gd","assets/summit.glb","assets/summit.json","grotto.gd","assets/grotto.glb",
	"lantern.gd","lantern_art.gd","lantern_panel.gd","lantern_log.gd","assets/nightmail.glb",
	"project.godot", "village.tscn", "lanes_collision.tscn", "village.gd",
	"island.gd", "scenery_detail.gd", "assets/distance.glb", "adventurer.gd", "player.gd", "flight.gd", "airframe.gd", "residents.gd", "performer.gd", "grove.gd",
	"journal.gd", "weather.gd", "soundscape.gd", "chart.gd", "hud.gd", "emblem.gd",
	"assets/courier.glb", "assets/lanes.glb", "assets/gale_island.glb", "assets/skylark_post.glb",
	"assets/cast_0.glb", "assets/cast_1.glb", "assets/cast_2.glb", "assets/cast_3.glb", "assets/cast_4.glb",
	"assets/cast_5.glb", "assets/orchard.glb", "assets/grove.json", "assets/gale_trails.png","assets/gale_routes.json","assets/street.json","assets/harbor.glb", "assets/chart.png", "assets/limestone.png",
	"assets/routes.json", "letter.gd", "letter_panel.gd", "assets/letters.glb",
	"gale.gd","gale_panel.gd","rooms.gd","assets/rooms.json","assets/rooms.glb","boats.gd","assets/boatyard.glb","assets/dockwalk.glb",
	"echo.gd","echo_panel.gd","atlas.gd","assets/echo_post.glb"
]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		printerr("Specify a windows_release_x86_64.exe path and an output directory")
		quit(2)
		return
	var template := args[0]
	var output := args[1]
	if not FileAccess.file_exists(template):
		printerr("Missing template ", template)
		quit(2)
		return
	var error := DirAccess.make_dir_recursive_absolute(output)
	if error != OK:
		quit(error)
		return
	var files := GAME_FILES.duplicate()
	for folder in ["shaders", "assets/audio"]:
		for name in DirAccess.get_files_at("res://" + folder):
			if name.get_extension() in ["wav", "gdshader"]:
				files.append(folder + "/" + name)
	files.sort()
	var pack := PCKPacker.new()
	error = pack.pck_start(output.path_join("SkyboundTown.pck"))
	if error != OK:
		quit(error)
		return
	for path in files:
		error = pack.add_file("res://" + path, "res://" + path)
		if error != OK:
			printerr("Cannot package ",path," ",error_string(error))
			quit(error)
			return
	# The release executable expects the project's global class index even when no
	# class_name declarations are in use. Keep the unimported project runnable too.
	var cache := "res://.godot/global_script_class_cache.cfg"
	if not FileAccess.file_exists(cache):
		cache = "user://skybound_export_classes.cfg"
		var index := ConfigFile.new()
		var entries: Array[Dictionary] = []
		index.set_value("", "list", entries)
		error = index.save(cache)
	if error == OK:
		error = pack.add_file("res://.godot/global_script_class_cache.cfg", cache)
	if error != OK:
		printerr(error_string(error))
		quit(error)
		return
	error = pack.flush()
	if error == OK:
		error = DirAccess.copy_absolute(template,output.path_join("SkyboundTown.exe"))
	if error != OK:
		printerr(error_string(error))
		quit(error)
		return
	var license := FileAccess.open(output.path_join("Godot-Licenses.txt"), FileAccess.WRITE)
	license.store_line(Engine.get_license_text())
	for lib in Engine.get_copyright_info():
		license.store_line("\n" + str(lib.name))
		for part in lib.parts:
			for owner in part.copyright:
				license.store_line("Copyright " + str(owner))
			license.store_line(str(part.license))
	var licenses := Engine.get_license_info()
	for key in licenses:
		license.store_line("\n" + key + "\n" + str(licenses[key]))
	license.close()
	error = DirAccess.copy_absolute("res://试玩说明.txt", output.path_join("试玩说明.txt"))
	if error != OK:
		printerr("Cannot copy the player guide ",error_string(error))
		quit(error)
		return
	print("Packaged ",files.size()+1," files for Windows x64 in ",output)
	quit()
