extends SceneTree

const Journal = preload("res://journal.gd")
var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(value: bool, label: String) -> void:
	print("PASS " if value else "FAIL ", label)
	failed = failed or not value


func run() -> void:
	var sandbox := DirAccess.create_temp("skybound")
	if sandbox == null:
		quit(2)
		return
	var folder := sandbox.get_current_dir()
	var legacy := folder.path_join("skybound.cfg")
	var previous := ConfigFile.new()
	previous.set_value("journal", "flights", 3)
	previous.set_value("journal", "stamps", {1: true})
	previous.set_value("story", "tomorrow", {"stage": 2})
	check(previous.save(legacy) == OK, "create original journal in temporary folder")
	var original_hash := FileAccess.get_sha256(legacy)
	var current := Journal.new()
	current.save_file = folder.path_join(current.save_file.get_file())
	root.add_child(current)
	current.restore()
	check(current.flights == 3 and current.stamps.has(1) and current.letter.get("stage") == 2, "import original journey")
	current.gale = {"gift": true}
	current.rooms = {14: true}
	current.flights += 1
	current.save_progress()
	current.free()
	check(FileAccess.get_sha256(legacy) == original_hash, "leave original journal intact")

	# An older release rebuilds its config without the new chapter fields.
	previous.set_value("journal", "flights", 9)
	check(previous.save(legacy) == OK, "play and save in the older release")
	var resumed := Journal.new()
	resumed.save_file = folder.path_join(resumed.save_file.get_file())
	root.add_child(resumed)
	resumed.restore()
	check(resumed.flights == 4 and resumed.letter.get("stage") == 2, "prefer existing new journal")
	check(resumed.gale.get("gift") == true and resumed.rooms.has(14), "keep tavern gift and visits")
	resumed.free()

	var empty := Journal.new()
	empty.save_file = folder.path_join("different-slot.cfg")
	root.add_child(empty)
	empty.restore()
	check(empty.flights == 0 and empty.letter.is_empty(), "do not populate an unrelated slot")
	empty.free()

	var profile := DirAccess.create_temp("gale")
	var gale := profile.get_current_dir().path_join("skybound-gale.cfg")
	previous.set_value("story","gale",{"finishes":2,"coda":6})
	previous.set_value("journal","interiors",{13:true})
	previous.save(gale)
	var old_hash := FileAccess.get_sha256(gale)
	var trilogy := Journal.new()
	trilogy.save_file = profile.get_current_dir().path_join(trilogy.save_file.get_file())
	root.add_child(trilogy)
	trilogy.restore()
	check(trilogy.gale.get("coda")==6 and trilogy.rooms.has(13), "import South Port progress")
	trilogy.echo = {"plates":2}
	trilogy.waypoints = {4:true}
	trilogy.save_progress()
	trilogy.echo = {}
	trilogy.waypoints = {}
	trilogy.restore()
	check(FileAccess.get_sha256(gale)==old_hash and trilogy.echo.get("plates")==2 and trilogy.waypoints.has(4), "isolate all three editions")
	trilogy.free()
	var house:=DirAccess.create_temp("moonmirror")
	var older:=house.get_current_dir().path_join("skybound-trilogy.cfg")
	previous.set_value("story","echo",{"plates":3})
	previous.set_value("journal","waypoints",{4:true,5:true})
	previous.save(older)
	var fingerprint:=FileAccess.get_sha256(older)
	var current_life:=Journal.new()
	current_life.save_file=house.get_current_dir().path_join(current_life.SAVE_NAME)
	root.add_child(current_life)
	current_life.restore()
	check(current_life.echo.get("plates")==3 and current_life.waypoints.has(5),"import trilogy and keep mountain stops")
	current_life.daily.parcel=0
	current_life.save_progress()
	current_life.daily.parcel=-1
	current_life.restore()
	check(current_life.daily.parcel==0 and FileAccess.get_sha256(older)==fingerprint,"carry score to church without rewriting trilogy")
	current_life.free()
	var parcel:=DirAccess.create_temp("homeward")
	var old=parcel.get_current_dir().path_join("skybound-moonmirror.cfg")
	previous.set_value("story","echo",{"step":7,"last":1})
	previous.set_value("journal","daily",{"coins":47,"turn":2})
	previous.save(old)
	var original=FileAccess.get_sha256(old)
	var fourth=Journal.new()
	fourth.save_file=parcel.get_current_dir().path_join(fourth.SAVE_NAME)
	root.add_child(fourth)
	fourth.restore()
	check(fourth.echo.last==1 and fourth.daily.coins==47 and fourth.lantern.is_empty(),"import Starwind history")
	fourth.lantern={"step":6,"buoys":5,"letters":17}
	fourth.save_progress()
	fourth.lantern={}
	fourth.restore()
	check(fourth.lantern.buoys==5 and fourth.lantern.letters==17 and FileAccess.get_sha256(old)==original,"independent finale save")
	fourth.lantern.step=8
	fourth.lantern.last_sea=40.1234567891123
	fourth.save_progress()
	var config=ConfigFile.new()
	check(config.load(fourth.save_file)==OK and config.get_value("story","lantern").step==8,"write voyage time")
	check(config.load(fourth.save_file+".bak")==OK and config.get_value("story","lantern").step==6,"prior version remains readable")
	DirAccess.rename_absolute(fourth.save_file,fourth.save_file+".next")
	fourth.lantern={}
	fourth.restore()
	check(fourth.lantern.get("step")==8,"crash during rotation retains the staged save")
	fourth.lantern.step=9
	fourth.save_progress()
	fourth.lantern.step=10
	fourth.save_progress()
	var empty_main=FileAccess.open(fourth.save_file,FileAccess.WRITE)
	empty_main.close()
	fourth.lantern={}
	fourth.restore()
	check(fourth.lantern.get("step")==9 and FileAccess.get_sha256(old)==original,"truncated primary recovers from backup")
	fourth.save_progress()
	check(config.load(fourth.save_file)==OK and config.get_value("story","lantern").step==9,"next save repairs damaged slot")
	fourth.free()
	quit(1 if failed else 0)
